// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import DiagramEngines
import DiagramPreparation
import DiagramProjection
import DiagramRuntime
import Diagrams
import Foundation

/// `diagram-engine`: a thin command line over the same runtime path as the
/// API and the views.
///
///     diagram-engine capabilities
///     diagram-engine render flow.mmd --format svg --output flow.svg
///     diagram-engine render - --language mermaid < flow.mmd > flow.pdf
///     diagram-engine project keyed-measures/bar/grouped-column --engine vega-lite --theme midnight
///     diagram-engine document keyed-measures/bar/grouped-column > sales.json
///     diagram-engine project sales.json --output sales.pdf
///     diagram-engine select --data sales.json --context context.json --additive yes
///
/// Exit status: 0 drawn (or selected), 1 invalid input, 2 usage, 3 backend
/// unavailable, 4 backend failure.
@main
struct DiagramEngineCLI {
    static let usage = """
        usage: diagram-engine capabilities
               diagram-engine render <file|-> [--language <id>] [--appearance light|dark]
                                     [--look normal|notebook]
                                     [--format pdf|svg|png] [--embed-source] [--output <file>]
               diagram-engine source <drawing.svg|-> [--output <file>]
               diagram-engine project <model/family/profile> --engine <id> [--data <file>]
                                     [--context <file>] [--parameters <file>] [--theme <name>]
                             [--profile diagram-rounded-v1|diagram-v1] [--look normal|notebook]
                                     [--additive yes|no] [--allow-rounding <path,...>]
                                     [--source-only] [--format pdf|svg|png] [--output <file>]
               diagram-engine project <document.json|-> [--engine <id>]
                                     [--source-only] [--format pdf|svg|png] [--embed-source] [--output <file>]
               diagram-engine document <model/family/profile> [--theme <name>] [--profile <name>]
                                     [--look normal|notebook] [--output <file>]
               diagram-engine select --data <file> [--context <file>] [--additive yes|no]
                                     [--profile <model/family/profile>,...] [--allow-rounding <path,...>]
        """

    @MainActor
    static func main() async {
        var arguments = Array(CommandLine.arguments.dropFirst())
        guard !arguments.isEmpty else { fail(usage, status: 2) }
        let command = arguments.removeFirst()
        do {
            switch command {
            case "capabilities": capabilities()
            case "render": try await render(Options(arguments))
            case "project": try await project(Options(arguments))
            case "document": try document(Options(arguments))
            case "source": try source(Options(arguments))
            case "select": try select(Options(arguments))
            case "-h", "--help", "help": print(usage)
            default: fail(usage, status: 2)
            }
        } catch let error as DiagramRenderError {
            let status: Int32 = switch error.failure {
            case .invalidInput: 1
            case .unavailable: 3
            case .backendFailure: 4
            }
            fail(error.description, status: status)
        } catch let error as ExactPayloadError {
            fail(error.description, status: 1)
        } catch let error as DiagramDocumentError {
            fail(error.findings.map { "\($0.path): \($0.message)\n  fix: \($0.suggestion)" }.joined(separator: "\n"), status: 1)
        } catch ProjectionError.semanticViolations(let found) {
            fail(found.map { "\($0.path): \($0.message)\n  fix: \($0.suggestion)" }.joined(separator: "\n"), status: 1)
        } catch ProjectionError.optionsNotDrawn(let found) {
            fail(found.map { "\($0.path): \($0.message)\n  fix: \($0.suggestion)" }.joined(separator: "\n"), status: 1)
        } catch ProjectionError.invalidPayload(let violations) {
            fail(violations.map(\.description).joined(separator: "\n"), status: 1)
        } catch ProjectionError.additionNotAccepted(let addition, let specimen) {
            fail("\(specimen) takes no \(addition)", status: 1)
        } catch ProjectionError.additionNotDrawn(let addition, let engine, let engines) {
            fail("\(engine) can't draw \(addition)" + (engines.isEmpty ? "" : "\n  fix: use --engine \(engines.joined(separator: " or "))"), status: 1)
        } catch let error as NoRendererError {
            fail("\(error)\n  fix: --engine <id> --source-only writes the source of one of them", status: 3)
        } catch let error as UsageError {
            fail("\(error.message)\n\(usage)", status: 2)
        } catch {
            fail(String(describing: error), status: 1)
        }
    }

    // MARK: - Commands

    @MainActor
    static func capabilities() {
        let runtime = DiagramRuntime.standard()
        print("platform: \(DiagramPlatform.current)")
        for capability in runtime.capabilities {
            let state: String = switch runtime.availability(of: capability.language) {
            case .available(let descriptor): "linked \(descriptor.engineVersion)"
            case .unavailable(let reason): "unavailable (\(reason))"
            }
            let outputs = capability.outputs.map(\.rawValue).joined(separator: "+")
            print("\(capability.language)\t\(outputs)\tdark=\(capability.supportsDarkAppearance)\t\(state)")
        }
    }

    @MainActor
    static func render(_ options: Options) async throws {
        guard let path = options.positional.first else { throw UsageError("render needs a file or -") }
        let runtime = DiagramRuntime.standard()
        let language: DiagramLanguage
        if let id = options["language"] {
            guard let named = DiagramLanguage(id: id) else { throw UsageError("invalid language \(id)") }
            language = named
        } else if path != "-", let found = runtime.registry.language(forFileName: path) {
            language = found
        } else {
            throw UsageError("give --language; no linked backend claims \(path)")
        }
        let source = try readText(path)
        var request = DiagramRequest(language: language, source: source, appearance: try options.appearance())
        if let look = try options.look() {
            var style = DiagramStyle()
            style.look = look
            request.style = style
            if look == .notebook, !ThemedSource.drawsNotebook(language) {
                FileHandle.standardError.write(Data("left out: \(language) has no notebook look\n".utf8))
            }
        }
        try write(try await runtime.render(request), of: request, options: options)
    }

    @MainActor
    static func project(_ options: Options) async throws {
        guard let text = options.positional.first else {
            throw UsageError("project needs a model/family/profile selector or a document")
        }
        _ = try options.look()
        let projector = try Projector.bundled()
        if text == "-" || text.hasSuffix(".json") {
            // A document says everything but the engine; a second source for one fact would be ambiguous.
            let extra = ["data", "context", "parameters", "theme", "profile", "look", "additive", "allow-rounding"].filter { options[$0] != nil }
            guard extra.isEmpty else {
                throw UsageError("a document already contains \(extra.map { "--\($0)" }.joined(separator: ", "))")
            }
            let text = try readText(text)
            let document = try DiagramDocument(parsing: text), drawn = DiagramRequest(language: .diagram, source: text)
            guard let engine = options["engine"] else {
                let projection = try await projector.project(document, for: RenderSupport(runtime: .standard()))
                FileHandle.standardError.write(Data("engine: \(projection.engine)\n".utf8))
                try await deliver(projection, of: drawn, options: options)
                return
            }
            let resolved = try projector.resolve(projector.prepare(document).document)
            for finding in resolved.unused {
                FileHandle.standardError.write(Data("unused: \(finding.path): \(finding.message)\n".utf8))
            }
            try await deliver(try await projector.project(resolved.input, engine: engine), of: drawn, options: options)
            return
        }
        guard let engine = options["engine"] else { throw UsageError("project needs --engine") }
        guard let selector = ProfileSelector(text) else {
            throw UsageError("project needs a model/family/profile selector or a document")
        }
        guard let specimen = projector.catalog.specimens(for: selector).first else {
            throw UsageError("no specimen for \(selector)")
        }
        // Files are read exactly (Swift-JSON); a number that would round is reported by field.
        // Without --data the specimen's whole example is used, and said so; with --data nothing
        // comes from the example, so a missing context is reported instead of filled in.
        let useExample = options["data"] == nil
        if useExample {
            FileHandle.standardError.write(Data("note: no --data; projecting the example of \(specimen.id)\n".utf8))
        }
        func payload(_ name: String, _ example: JSONValue?) throws -> String? {
            if let path = options[name] { return try readText(path) }
            guard useExample else { return nil }
            return try example.map { String(decoding: try JSONEncoder().encode($0), as: UTF8.self) }
        }
        var precision = try options.precision()
        // The example has been read already: its 14.2 is as good as it was written.
        if useExample { precision.acceptsRoundTrips = true }
        let input = try ExactProjectionInput(
            selector: selector, data: payload("data", specimen.example.data) ?? "null",
            context: payload("context", specimen.example.context), parameters: payload("parameters", specimen.example.parameters),
            theme: options.theme, precision: precision,
            qualifications: DataQualifications(additive: try options.additive()))
        try await deliver(try await projector.project(input, engine: engine), options: options)
    }

    /// Writes the native source or the drawing, and says what is still open.
    @MainActor
    static func deliver(_ projection: Projection, of drawn: DiagramRequest? = nil, options: Options) async throws {
        for question in projection.openQuestions {
            FileHandle.standardError.write(Data("open: \(question.path): \(question.message)\n  \(question.suggestion)\n".utf8))
        }
        for finding in projection.leftOut {
            FileHandle.standardError.write(Data("left out: \(finding.path): \(finding.message)\n".utf8))
        }
        if let note = projection.othersNote {
            FileHandle.standardError.write(Data("note: \(note)\n".utf8))
        }
        if options.flags.contains("source-only") {
            try emit(Data(projection.request.source.utf8), to: options["output"])
            return
        }
        try write(try await DiagramRuntime.standard().render(projection.request), of: drawn ?? projection.request, options: options)
    }

    /// The source in an SVG that was drawn with `--embed-source`.
    static func source(_ options: Options) throws {
        guard let path = options.positional.first else { throw UsageError("source needs an SVG file or -") }
        guard let found = EmbeddedSource(svg: try readText(path)) else { fail("\(path) holds no source of a diagram", status: 1) }
        FileHandle.standardError.write(Data("language: \(found.language)\n".utf8))
        try emit(Data(found.source.utf8), to: options["output"])
    }

    /// The example of a diagram type as a document, to start from.
    @MainActor
    static func document(_ options: Options) throws {
        guard let text = options.positional.first, let selector = ProfileSelector(text) else {
            throw UsageError("document needs a model/family/profile selector")
        }
        guard let specimen = try Catalog.bundled().specimens(for: selector).first else {
            throw UsageError("no specimen for \(selector)")
        }
        _ = try options.look()
        let document = try DiagramDocument(example: specimen, style: options.theme)
        try emit(Data((try document.text() + "\n").utf8), to: options["output"])
    }

    /// Which catalogue profiles fit a dataset, what is missing and what this
    /// device draws. Starts no renderer.
    @MainActor
    static func select(_ options: Options) throws {
        guard let dataPath = options["data"] else { throw UsageError("select needs --data") }
        let selectors = try options["profile"].map { list in
            try list.split(separator: ",").map { text in
                guard let selector = ProfileSelector(String(text)) else { throw UsageError("invalid profile \(text)") }
                return selector
            }
        }
        let dataset = try Dataset(data: readText(dataPath), context: options["context"].map(readText),
                                  qualifications: DataQualifications(additive: try options.additive()),
                                  precision: try options.precision())
        let projector = try Projector.bundled()
        let selection = projector.select(dataset, among: selectors, support: RenderSupport(runtime: .standard()))
        for finding in selection.inputFindings {
            print("input\t\(finding.path): \(finding.message)")
        }
        for candidate in selection.candidates {
            let coverage = candidate.coverage == .checked ? "checked" : "schema only"
            print("\(candidate.selector)\t\(candidate.suitability.rawValue)\t\(coverage)")
            print("  \(candidate.purpose)")
            for finding in candidate.violations { print("  violation \(finding.path): \(finding.message)\n    fix: \(finding.suggestion)") }
            for finding in candidate.missing { print("  missing \(finding.path): \(finding.message)\n    ask: \(finding.suggestion)") }
            if candidate.routes.isEmpty { print("  no recipe") }
            for route in candidate.routes {
                let state: String = switch route.rendering {
                case .renderable(let version, let outputs): "draws \(outputs.map(\.rawValue).joined(separator: "+")) (\(version))"
                case .sourceOnly(let reason): "source only: \(reason)"
                }
                print("  route \(route.engine)\t\(state)")
            }
        }
    }

    // MARK: - Output

    static func write(_ artwork: DiagramArtwork, of request: DiagramRequest, options: Options) throws {
        let format = options["format"] ?? options["output"].map { URL(fileURLWithPath: $0).pathExtension } ?? "pdf"
        let data: Data, embeds = options.flags.contains("embed-source")
        if embeds, format != "svg" { throw UsageError("--embed-source needs --format svg") }
        switch format {
        case "pdf": data = artwork.pdf
        case "svg":
            guard let svg = artwork.svg else { throw UsageError("this backend makes no SVG") }
            data = Data((embeds ? try EmbeddedSource(request).embedding(in: svg) : svg).utf8)
        case "png":
            #if canImport(CoreGraphics)
            data = try artwork.png()
            #else
            throw UsageError("PNG needs CoreGraphics")
            #endif
        default: throw UsageError("unknown format \(format)")
        }
        try emit(data, to: options["output"])
        FileHandle.standardError.write(Data("\(artwork.engineVersion) \(artwork.width)×\(artwork.height) pt\n".utf8))
    }

    static func emit(_ data: Data, to path: String?) throws {
        if let path, path != "-" {
            try data.write(to: URL(fileURLWithPath: path))
        } else {
            FileHandle.standardOutput.write(data)
        }
    }

    static func readText(_ path: String) throws -> String {
        let data = path == "-" ? FileHandle.standardInput.readDataToEndOfFile()
            : try Data(contentsOf: URL(fileURLWithPath: path))
        return String(decoding: data, as: UTF8.self)
    }

    static func fail(_ message: String, status: Int32) -> Never {
        FileHandle.standardError.write(Data((message + "\n").utf8))
        exit(status)
    }
}

struct UsageError: Error {
    let message: String
    init(_ message: String) { self.message = message }
}

/// `--name value` options, `--flag` flags and positional arguments.
struct Options {
    var values: [String: String] = [:]
    var flags: Set<String> = []
    var positional: [String] = []
    static let flagNames: Set<String> = ["source-only", "embed-source"]

    init(_ arguments: [String]) throws {
        var rest = arguments[...]
        while let argument = rest.popFirst() {
            if argument.hasPrefix("--") {
                let name = String(argument.dropFirst(2))
                if Self.flagNames.contains(name) {
                    flags.insert(name)
                } else {
                    guard let value = rest.popFirst() else { throw UsageError("--\(name) needs a value") }
                    values[name] = value
                }
            } else {
                positional.append(argument)
            }
        }
    }

    subscript(name: String) -> String? { values[name] }

    /// The theme context, the profile and the look, for a projection or a document.
    var theme: [String: String] {
        values.filter { ["theme", Projector.profileKey, Projector.lookKey].contains($0.key) }
    }

    func additive() throws -> Bool? {
        switch values["additive"] {
        case nil: nil
        case "yes", "true": true
        case "no", "false": false
        case let other?: throw UsageError("--additive takes yes or no, not \(other)")
        }
    }

    func precision() throws -> PrecisionPolicy {
        PrecisionPolicy(roundingAllowed: Set(values["allow-rounding"]?.split(separator: ",").map(String.init) ?? []))
    }

    func look() throws -> DiagramLook? {
        try values[Projector.lookKey].map { text in
            guard let look = DiagramLook(rawValue: text) else { throw UsageError("--look takes normal or notebook, not \(text)") }
            return look
        }
    }

    func appearance() throws -> DiagramAppearance {
        guard let text = values["appearance"] else { return .light }
        guard let appearance = DiagramAppearance(rawValue: text) else { throw UsageError("invalid appearance \(text)") }
        return appearance
    }
}
