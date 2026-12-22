// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import DiagramEngines
import DiagramProjection
import DiagramRuntime
import Diagrams
import Foundation
#if canImport(PDFKit)
import PDFKit
#endif

// MARK: - Selection

/// `Docs/Site/gallery.json`.
struct Selection: Decodable {
    struct Entry: Decodable {
        var id: String
        /// A path in the documented checkout, or in the tooling with `"from": "tooling"`.
        var file: String
        var from: String?
        var language: String
        var theme: String?
        var appearance: DiagramAppearance?
        var size: [Double]?
    }
    var themes: [String]
    var drawings: [Entry]
}

// MARK: - Manifest

struct Manifest: Encodable {
    struct Backend: Encodable {
        var language, displayName, package, sourceFormat, themeReach: String
        var platforms, outputs, limitations, fileExtensions, fenceNames: [String]
        var dark: Bool
        /// The linked renderer's version, or nil with the reason in `unavailable`.
        var engineVersion: String?
        var unavailable: String?
    }
    struct Recipe: Encodable {
        var specimen, name, selector: String
        var engines: [String]
    }
    struct Theme: Encodable {
        var name, background: String
        var dark: Bool
    }
    struct Drawing: Encodable {
        var id, language, appearance: String
        var theme: String?
        var status = "drawn"
        var message: String?
        var engineVersion: String?
        var width, height: Double?
        var formats: [String] = []
    }
    /// What a runtime reports when the same request comes twice, and when its
    /// registry lacks the language.
    struct RuntimeCheck: Encodable {
        var renders, cacheHits: Int
        var missingRegistration: String
        var sourceKept: Bool
    }
    var platform: String
    var specimens: Int
    var backends: [Backend]
    var recipes: [Recipe]
    var themes: [Theme]
    var drawings: [Drawing]
    var runtime: RuntimeCheck
}

struct ToolError: Error, CustomStringConvertible {
    let description: String
}

func write(_ value: some Encodable, to url: URL) throws {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    try encoder.encode(value).write(to: url)
}

// MARK: - Draw

@MainActor
func backends(of runtime: DiagramRuntime) -> [Manifest.Backend] {
    runtime.capabilities.map { capability in
        var backend = Manifest.Backend(
            language: capability.language.id, displayName: capability.displayName, package: capability.package,
            sourceFormat: capability.sourceFormat.rawValue,
            themeReach: ThemedSource.reach(of: capability.language).rawValue,
            platforms: capability.platforms.map(\.rawValue), outputs: capability.outputs.map(\.rawValue),
            limitations: capability.limitations, fileExtensions: [], fenceNames: [],
            dark: capability.supportsDarkAppearance)
        switch runtime.availability(of: capability.language) {
        case .available(let descriptor):
            backend.engineVersion = descriptor.engineVersion
            backend.fileExtensions = descriptor.fileExtensions.sorted()
            backend.fenceNames = descriptor.fenceNames.sorted()
        case .unavailable(let reason):
            backend.unavailable = reason.description
        }
        return backend
    }
}

@MainActor
func draw(_ entry: Selection.Entry, file: URL, runtime: DiagramRuntime, projector: Projector,
          to output: URL) async throws -> Manifest.Drawing {
    guard let language = DiagramLanguage(id: entry.language) else {
        throw ToolError(description: "\(entry.id): invalid language \(entry.language)")
    }
    let source = try String(contentsOf: file, encoding: .utf8)
    let size = entry.size.flatMap { $0.count == 2 ? DiagramSize(width: $0[0], height: $0[1]) : nil }
    var request = DiagramRequest(language: language, source: source, appearance: entry.appearance ?? .light,
                                 chartSize: size)
    if let theme = entry.theme { request = try projector.themedRequest(request, theme: ["theme": theme]) }
    var drawing = Manifest.Drawing(id: entry.id, language: language.id, appearance: request.appearance.rawValue,
                                   theme: entry.theme)
    do {
        let artwork = try await runtime.render(request)
        drawing.engineVersion = artwork.engineVersion
        drawing.width = artwork.width
        drawing.height = artwork.height
        if !artwork.pdf.isEmpty {
            try artwork.pdf.write(to: output.appendingPathComponent("\(entry.id).pdf"))
            drawing.formats.append("pdf")
        }
        if let svg = artwork.svg {
            try Data(svg.utf8).write(to: output.appendingPathComponent("\(entry.id).svg"))
            drawing.formats.append("svg")
        }
    } catch let error as DiagramRenderError {
        if case .unavailable = error.failure { drawing.status = "unavailable" } else { drawing.status = "failed" }
        drawing.message = error.description
    }
    return drawing
}

/// The same request twice, then once against a registry without the language.
/// On a platform that links no renderer for it, both count as unavailable.
@MainActor
func checkRuntime(_ entry: Selection.Entry, file: URL) async throws -> Manifest.RuntimeCheck {
    let request = DiagramRequest(language: DiagramLanguage(id: entry.language)!,
                                 source: try String(contentsOf: file, encoding: .utf8))
    let runtime = DiagramRuntime.standard()
    for _ in 1...2 { _ = try? await runtime.render(request) }

    let registrations = DiagramRegistry.standardRegistrations.filter { $0.descriptor.language != request.language }
    let reduced = DiagramRuntime(registry: try DiagramRegistry(registrations),
                                 capabilities: DiagramRegistry.standardCapabilities)
    do {
        _ = try await reduced.render(request)
        throw ToolError(description: "a runtime without \(request.language) drew it")
    } catch let error as DiagramRenderError {
        return Manifest.RuntimeCheck(renders: runtime.statistics.renders, cacheHits: runtime.statistics.cacheHits,
                                     missingRegistration: error.description, sourceKept: error.request == request)
    }
}

@MainActor
func draw(selection path: String, source: String, tooling: String, output: String) async throws -> Bool {
    let selection = try JSONDecoder().decode(Selection.self, from: Data(contentsOf: URL(fileURLWithPath: path)))
    let output = URL(fileURLWithPath: output, isDirectory: true)
    try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
    func file(_ entry: Selection.Entry) -> URL {
        URL(fileURLWithPath: entry.from == "tooling" ? tooling : source, isDirectory: true)
            .appendingPathComponent(entry.file)
    }
    let runtime = DiagramRuntime.standard()
    let projector = try Projector.bundled()

    var drawings: [Manifest.Drawing] = []
    for entry in selection.drawings {
        let drawing = try await draw(entry, file: file(entry), runtime: runtime, projector: projector, to: output)
        print("\(entry.id): \(drawing.status) \(drawing.formats.joined(separator: "+")) "
              + (drawing.message ?? "\(drawing.width ?? 0) x \(drawing.height ?? 0) pt, \(drawing.engineVersion ?? "")"))
        drawings.append(drawing)
    }
    guard let first = selection.drawings.first else { throw ToolError(description: "the selection is empty") }

    let recipes = projector.catalog.specimens.compactMap { specimen -> Manifest.Recipe? in
        let engines = projector.recipes.engines(for: specimen.id)
        guard !engines.isEmpty else { return nil }
        return Manifest.Recipe(specimen: specimen.id, name: specimen.name, selector: specimen.selector.description,
                               engines: engines)
    }
    let themes = try selection.themes.map { name in
        let roles = try StyleRoles(theme: projector.resolver.resolve(context: ["theme": name]), bindings: projector.bindings)
        return Manifest.Theme(name: name, background: roles.background, dark: roles.isDark)
    }
    try write(Manifest(platform: DiagramPlatform.current.rawValue, specimens: projector.catalog.specimens.count,
                       backends: backends(of: runtime), recipes: recipes, themes: themes, drawings: drawings,
                       runtime: try await checkRuntime(first, file: file(first))),
              to: output.appendingPathComponent("manifest.json"))
    return !drawings.contains { $0.status == "failed" }
}

// MARK: - Verify

#if canImport(PDFKit)
struct PDFCheck: Encodable {
    var file: String
    var pages: Int
    var width, height: Double
    /// Share of pixels that differ from the page's corner, at one pixel per point.
    var ink: Double
    var text: String
}

func check(_ url: URL, name: String) throws -> PDFCheck {
    guard let document = PDFDocument(url: url), let page = document.page(at: 0), let drawing = page.pageRef else {
        throw ToolError(description: "\(name) is not a readable PDF")
    }
    let box = page.bounds(for: .mediaBox)
    let width = max(Int(box.width.rounded(.up)), 1), height = max(Int(box.height.rounded(.up)), 1)
    guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
        throw ToolError(description: "\(name): no bitmap of \(width) x \(height)")
    }
    context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    context.translateBy(x: -box.minX, y: -box.minY)
    context.drawPDFPage(drawing)
    let pixels = context.data!.bindMemory(to: UInt32.self, capacity: width * height)
    let corner = pixels[0]
    let inked = (0..<width * height).count { pixels[$0] != corner }
    return PDFCheck(file: name, pages: document.pageCount, width: box.width, height: box.height,
                    ink: Double(inked) / Double(width * height), text: page.string ?? "")
}

func verify(_ folder: String) throws {
    let root = URL(fileURLWithPath: folder, isDirectory: true)
    let files = (FileManager.default.enumerator(atPath: root.path)?.allObjects as? [String] ?? [])
        .filter { $0.hasSuffix(".pdf") }.sorted()
    let checks = try files.map { try check(root.appendingPathComponent($0), name: $0) }
    try write(checks, to: root.appendingPathComponent("pdf-checks.json"))
    print("\(checks.count) PDFs opened")
}
#endif

// MARK: - Command

@MainActor
func run() async throws -> Int32 {
    var arguments = Array(CommandLine.arguments.dropFirst())
    func option(_ name: String) throws -> String {
        guard let index = arguments.firstIndex(of: "--\(name)"), index + 1 < arguments.count else {
            throw ToolError(description: "--\(name) is missing")
        }
        defer { arguments.removeSubrange(index...(index + 1)) }
        return arguments[index + 1]
    }
    switch arguments.first {
    case "draw":
        return try await draw(selection: option("selection"), source: option("source"), tooling: option("tooling"),
                              output: option("out")) ? 0 : 1
    #if canImport(PDFKit)
    case "verify" where arguments.count == 2:
        try verify(arguments[1])
        return 0
    #endif
    default:
        print("usage: SiteGallery draw --selection FILE --source DIR --tooling DIR --out DIR | verify DIR (macOS)")
        return 2
    }
}

do {
    exit(try await run())
} catch {
    print("error: \(error)")
    exit(1)
}
