// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import DiagramEngines
import DiagramPreparation
import DiagramProjection
import DiagramRuntime
import Diagrams
import Foundation
import JSON

/// `dgc`, also called `diagram-engine`: a thin command line over the same runtime path as the API and the views.
///
///     dgc render flow.mmd --output flow.svg
///     dgc render - --language mermaid < flow.mmd > flow.pdf
///     dgc check sales.json
///     dgc types "stacked column"
///     dgc document keyed-measures/bar/grouped-column > sales.json
///     dgc project sales.json --output sales.pdf
///     dgc project keyed-measures/bar/grouped-column --engine vega-lite --theme midnight --output chart.svg
///     dgc select --data sales.json --context context.json --additive yes
///
/// Commands.swift lists the commands and options, `ExitStatus` what a run ends with.
@main
struct DiagramEngineCLI {
    @MainActor
    static func main() async {
        exit(await run(Array(CommandLine.arguments.dropFirst()), streams: .process).rawValue)
    }

    /// Runs one call and says everything that there is to say about it.
    @MainActor
    static func run(_ arguments: [String], streams: Streams) async -> ExitStatus {
        // A wrong call is reported in the format it asks for.
        let beforeOperands = arguments.prefix { $0 != "--" }
        let isJSON = beforeOperands.contains("--diagnostics=json")
            || zip(beforeOperands, beforeOperands.dropFirst()).contains { $0 == "--diagnostics" && $1 == "json" }
        let reporter = Reporter(isJSON: isJSON, write: streams.writeError)
        do {
            if let text = try information(arguments) {
                try streams.print(text)
            } else {
                try await Run(call: contract.parse(arguments), streams: streams, reporter: reporter).run()
            }
            return .success
        } catch {
            let failure = Failure(any: error)
            for problem in failure.problems { reporter.report(problem) }
            return failure.status
        }
    }

    /// The answer to a call for help or the version; nil for every other one.
    private static func information(_ arguments: [String]) throws -> String? {
        guard let first = arguments.first else { throw UsageError("no command") }
        switch first {
        case "help", "--help", "-h":
            guard let name = arguments.dropFirst().first else { return contract.help }
            guard arguments.count == 2 else { throw UsageError("help takes one command") }
            guard let command = contract.command(name) else { throw UsageError("unknown command: \(name)") }
            return contract.help(for: command)
        case "--version":
            switch Array(arguments.dropFirst()) {
            case []: return "\(contract.name) \(contract.version)\n"
            case ["--json"]: return "{\"name\":\"\(contract.name)\",\"version\":\"\(contract.version)\"}\n"
            default: throw UsageError("--version takes only --json")
            }
        default:
            guard let command = contract.command(first),
                  arguments.dropFirst().prefix(while: { $0 != "--" }).contains(where: { $0 == "--help" || $0 == "-h" }) else { return nil }
            return contract.help(for: command)
        }
    }
}

extension Streams {
    func print(_ text: String) throws {
        do { try write(Data(text.utf8)) } catch { throw Failure(.inputOutput, "standard output: \(Self.reason(error))") }
    }

    /// A file error as a short reason, such as "no such file or directory".
    static func reason(_ error: any Error) -> String {
        let error = error as NSError
        let posix = error.domain == NSPOSIXErrorDomain ? error : error.userInfo[NSUnderlyingErrorKey] as? NSError
        if let posix, posix.domain == NSPOSIXErrorDomain, let text = strerror(Int32(posix.code)) { return String(cString: text).lowercased() }
        return switch error.code {
        case NSFileNoSuchFileError, NSFileReadNoSuchFileError: "no such file or directory"
        case NSFileReadNoPermissionError, NSFileWriteNoPermissionError: "permission denied"
        default: error.localizedDescription
        }
    }
}

/// One call of a command.
@MainActor
struct Run {
    let call: Invocation
    let streams: Streams
    let reporter: Reporter

    /// The catalogue and its recipes, read by the first command that needs them.
    private static let bundled = Result { try Projector.bundled() }

    func run() async throws {
        let files = [call.operand, call.value("--data"), call.value("--context"), call.value("--parameters")]
        guard files.count(where: { $0 == "-" }) < 2 else { throw UsageError("only one input can come from standard input") }
        switch call.command {
        case "render": try await render()
        case "check": try await check()
        case "types": try types()
        case "document": try document()
        case "select": try select()
        case "project": try await project()
        case "source": try source()
        case "capabilities": try capabilities()
        case "completions": try streams.print(call.operand.flatMap(contract.completions) ?? "")
        default: throw UsageError("unknown command: \(call.command)")
        }
    }

    // MARK: - Commands

    private func capabilities() throws {
        let runtime = DiagramRuntime.standard()
        let languages = runtime.capabilities.map { capability in
            var version: String?, reason: String?
            switch runtime.availability(of: capability.language) {
            case .available(let descriptor): version = descriptor.engineVersion
            case .unavailable(let found): reason = found.description
            }
            return LanguageReport(
                id: capability.language.description, name: capability.displayName, package: capability.package,
                outputs: capability.outputs.map(\.rawValue), sourceFormat: capability.sourceFormat.rawValue,
                supportsDarkAppearance: capability.supportsDarkAppearance, limitations: capability.limitations,
                isAvailable: version != nil, engineVersion: version, reason: reason)
        }
        if call.has("--json") { return try streams.print(contract.capabilities(platform: DiagramPlatform.current.rawValue, languages: languages)) }
        let lines = languages.map { language in
            let state = language.engineVersion.map { "linked \($0)" } ?? "unavailable (\(language.reason ?? ""))"
            return "\(language.id)\t\(language.outputs.joined(separator: "+"))\tdark=\(language.supportsDarkAppearance)\t\(state)"
        }
        try streams.print((["platform: \(DiagramPlatform.current)"] + lines).joined(separator: "\n") + "\n")
    }

    private func render() async throws {
        let format = try drawingFormat(), runtime = DiagramRuntime.standard()
        let (language, source) = try readSource(runtime)
        var request = DiagramRequest(language: language, source: source, appearance: call.value("--appearance") == "dark" ? .dark : .light)
        if let look = call.value("--look").flatMap(DiagramLook.init(rawValue:)) {
            var style = DiagramStyle()
            style.look = look
            request.style = style
            if look == .notebook, !ThemedSource.drawsNotebook(language) {
                reporter.report(.report("leftOut", "\(language) has no notebook look"), label: "left out")
            }
        }
        try write(await runtime.render(request), of: request, as: format)
    }

    private func check() async throws {
        let runtime = DiagramRuntime.standard()
        let (language, source) = try readSource(runtime)
        guard language == .diagram else {
            _ = try await runtime.render(DiagramRequest(language: language, source: source))
            return
        }
        let document = try parse(source), projector = try Self.bundled.get()
        let projection: Projection
        do {
            projection = try await projector.project(document, for: RenderSupport(runtime: runtime))
        } catch let error as NoRendererError where !error.routes.isEmpty {
            // The document can still be checked against the engines that would draw it elsewhere.
            let elsewhere = runtime.capabilities.map { ($0.language, LocalRendering.renderable(engineVersion: "", outputs: $0.outputs)) }
            projection = try await projector.project(document, for: RenderSupport(Dictionary(elsewhere, uniquingKeysWith: { first, _ in first })))
            try reportFindings(of: projection, unused: projector.resolve(projector.prepare(document).document).unused)
            reporter.report(.report("notDrawn", "checked without drawing, because nothing here draws \(document.projection.type)"), label: "note")
            return
        }
        try reportFindings(of: projection, unused: projector.resolve(projector.prepare(document).document).unused)
        _ = try await runtime.render(projection.request)
    }

    private func types() throws {
        let projector = try Self.bundled.get(), catalog = projector.catalog
        let words = (call.operand ?? "").lowercased().split(whereSeparator: \.isWhitespace)
        /// 0 for a match in the name, 1 for one with the other names, 2 with the purpose, nil for none.
        func rank(_ specimen: Specimen) -> Int? {
            let texts = [[specimen.selector.description, specimen.name], catalog.commonNames[specimen.selector] ?? [], [specimen.semantics.purpose]]
            return texts.indices.first { last in
                let text = texts[...last].joined().joined(separator: "\n").lowercased()
                return words.allSatisfy { text.contains($0) }
            }
        }
        let ranked = catalog.specimens.map { ($0, rank($0)) }
        let found = (0...2).flatMap { place -> [Specimen] in ranked.filter { $0.1 == place }.map(\.0) }
        guard !found.isEmpty else { throw Failure(.negative, "no diagram type matches \(call.operand ?? "")") }
        guard call.has("--json") else {
            return try emit(Data(found.map { "\($0.selector)\t\($0.name)\n" }.joined().utf8))
        }
        struct Entry: Encodable {
            let type: String, name: String, otherNames: [String], purpose: String, engines: [String]
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let entries = found.map { specimen in
            Entry(type: specimen.selector.description, name: specimen.name, otherNames: catalog.commonNames[specimen.selector] ?? [],
                  purpose: specimen.semantics.purpose, engines: projector.recipes.engines(for: specimen.id))
        }
        try emit(encoder.encode(entries) + Data("\n".utf8))
    }

    private func project() async throws {
        let format = call.has("--source-only") ? nil : try drawingFormat()
        let operand = call.operand ?? "", projector = try Self.bundled.get()
        if operand == "-" || operand.lowercased().hasSuffix(".json") {
            // A document says everything but the engine; a second source for one fact would be ambiguous.
            let extra = ["--data", "--context", "--parameters", "--theme", "--profile", "--look", "--additive", "--allow-rounding"].filter(call.has)
            guard extra.isEmpty else { throw UsageError("a document already contains \(extra.joined(separator: ", "))") }
            let text = try readText(operand), document = try parse(text), drawn = DiagramRequest(language: .diagram, source: text)
            guard let engine = call.value("--engine") else {
                let projection = try await projector.project(document, for: RenderSupport(runtime: .standard()))
                reporter.report(.report("engine", projection.engine), label: "engine")
                return try await deliver(projection, of: drawn, as: format)
            }
            let resolved = try projector.resolve(projector.prepare(document).document)
            let projection = try await projector.project(resolved.input, engine: checked(engine, for: document.projection.type, projector))
            return try await deliver(projection, of: drawn, unused: resolved.unused, as: format)
        }
        guard let engine = call.value("--engine") else { throw UsageError("project needs --engine") }
        let specimen = try specimen(operand, in: projector.catalog)
        _ = try checked(engine, for: specimen.selector, projector)
        // Files are read exactly (Swift-JSON); a number that would round is reported by field.
        // Without --data the specimen's whole example is used, and said so; with --data nothing
        // comes from the example, so a missing context is reported instead of filled in.
        let useExample = !call.has("--data")
        if useExample { reporter.report(.report("example", "no --data; projecting the example of \(specimen.id)"), label: "note") }
        func payload(_ option: String, _ example: JSONValue?) throws -> String? {
            if let path = call.value(option) { return try readJSON(path) }
            guard useExample else { return nil }
            return try example.map { String(decoding: try JSONEncoder().encode($0), as: UTF8.self) }
        }
        var precision = precision
        // The example has been read already: its 14.2 is as good as it was written.
        if useExample { precision.acceptsRoundTrips = true }
        let input = try ExactProjectionInput(
            selector: specimen.selector, data: payload("--data", specimen.example.data) ?? "null",
            context: payload("--context", specimen.example.context), parameters: payload("--parameters", specimen.example.parameters),
            theme: style(projector), precision: precision, qualifications: DataQualifications(additive: isAdditive))
        try await deliver(await projector.project(input, engine: engine), as: format)
    }

    /// The source in an SVG that was drawn with `--embed-source`.
    private func source() throws {
        let path = call.operand ?? "-"
        guard let found = EmbeddedSource(svg: try readText(path)) else { throw Failure(.negative, "\(path) holds no source of a diagram") }
        reporter.report(.report("language", found.language.description), label: "language")
        try emit(Data(found.source.utf8))
    }

    /// The example of a diagram type as a document, to start from.
    private func document() throws {
        let projector = try Self.bundled.get()
        let document = try DiagramDocument(example: specimen(call.operand ?? "", in: projector.catalog), style: style(projector))
        try emit(Data((try document.text() + "\n").utf8))
    }

    /// Which catalogue profiles fit a dataset, what is missing and what this
    /// device draws. Starts no renderer.
    private func select() throws {
        guard let dataPath = call.value("--data") else { throw UsageError("select needs --data") }
        let projector = try Self.bundled.get()
        let selectors = try call.value("--profile").map { list in
            try list.split(separator: ",").map { try specimen(String($0), in: projector.catalog).selector }
        }
        let dataset = try Dataset(data: readJSON(dataPath), context: call.value("--context").map(readJSON),
                                  qualifications: DataQualifications(additive: isAdditive), precision: precision)
        let selection = projector.select(dataset, among: selectors, support: RenderSupport(runtime: .standard()))
        var lines = selection.inputFindings.map { "input\t\($0.path): \($0.message)" }
        for candidate in selection.candidates {
            let coverage = candidate.coverage == .checked ? "checked" : "schema only"
            lines += ["\(candidate.selector)\t\(candidate.suitability.rawValue)\t\(coverage)", "  \(candidate.purpose)"]
            lines += candidate.violations.map { "  violation \($0.path): \($0.message)\n    fix: \($0.suggestion)" }
            lines += candidate.missing.map { "  missing \($0.path): \($0.message)\n    ask: \($0.suggestion)" }
            if candidate.routes.isEmpty { lines.append("  no recipe") }
            lines += candidate.routes.map { route in
                let state = switch route.rendering {
                case .renderable(let version, let outputs): "draws \(outputs.map(\.rawValue).joined(separator: "+")) (\(version))"
                case .sourceOnly(let reason): "source only: \(reason)"
                }
                return "  route \(route.engine)\t\(state)"
            }
        }
        try streams.print(lines.map { $0 + "\n" }.joined())
    }

    // MARK: - Options

    private var isAdditive: Bool? { call.value("--additive").map { $0 == "yes" } }

    private var precision: PrecisionPolicy {
        PrecisionPolicy(roundingAllowed: Set(call.value("--allow-rounding")?.split(separator: ",").map(String.init) ?? []))
    }

    /// The theme, the profile and the look, for a projection or a document.
    private func style(_ projector: Projector) throws -> [String: String] {
        var style: [String: String] = [:]
        if let theme = call.value("--theme") {
            let themes = projector.resolver.modifiers["theme"] ?? []
            guard themes.contains(theme) else { throw UsageError("--theme takes \(themes.joined(separator: ", ")), not \(theme)") }
            style["theme"] = theme
        }
        if let profile = call.value("--profile") {
            let profiles = DiagramProfile.allCases.map(\.rawValue)
            guard profiles.contains(profile) else { throw UsageError("--profile takes \(profiles.joined(separator: ", ")), not \(profile)") }
            style[Projector.profileKey] = profile
        }
        style[Projector.lookKey] = call.value("--look")
        return style
    }

    /// `engine`, if it exists and has a recipe for `type`.
    private func checked(_ engine: String, for type: ProfileSelector, _ projector: Projector) throws -> String {
        let known = projector.nestedEngines, engines = projector.engines(for: type)
        guard known.contains(engine) else { throw UsageError("--engine takes \(known.joined(separator: ", ")), not \(engine)") }
        guard engines.contains(engine) else {
            throw Failure(.unavailable, "\(engine) has no recipe for \(type)",
                          suggestion: engines.isEmpty ? nil : "use --engine \(engines.joined(separator: " or "))")
        }
        return engine
    }

    private func specimen(_ type: String, in catalog: Catalog) throws -> Specimen {
        guard let selector = ProfileSelector(type) else {
            throw Failure(.usage, "\(type) is no diagram type; they are written model/family/profile, see \(contract.name) types")
        }
        guard let specimen = catalog.specimens(for: selector).first else {
            throw Failure(.usage, "the catalogue has no diagram type \(type); see \(contract.name) types")
        }
        return specimen
    }

    private func drawingFormat() throws -> String {
        let format = call.value("--format") ?? call.value("--output").flatMap { path -> String? in
            path == "-" ? nil : URL(fileURLWithPath: path).pathExtension.lowercased()
        } ?? "pdf"
        guard ["pdf", "svg", "png"].contains(format) else {
            throw UsageError(format.isEmpty ? "--output has no extension, so --format is needed" : "unknown format \(format); use pdf, svg or png")
        }
        if call.has("--embed-source"), format != "svg" { throw UsageError("--embed-source needs --format svg") }
        if format != "svg", streams.outputIsTerminal, [nil, "-"].contains(call.value("--output")) {
            throw UsageError("a \(format.uppercased()) doesn't belong in a terminal; use --output")
        }
        return format
    }

    // MARK: - Input

    private func readSource(_ runtime: DiagramRuntime) throws -> (DiagramLanguage, String) {
        let path = call.operand ?? "-", language: DiagramLanguage
        if let id = call.value("--language") {
            guard let named = DiagramLanguage(id: id) else { throw UsageError("invalid language \(id)") }
            language = named
        } else if path == "-" {
            throw UsageError("standard input needs --language")
        } else if let found = runtime.registry.language(forFileName: path) {
            language = found
        } else if path.lowercased().hasSuffix(".json") {
            // Other JSON languages have an extension of their own, such as .vl.json.
            language = .diagram
        } else if runtime.registry.languages.isEmpty {
            throw Failure(.unavailable, "No renderer is available on \(DiagramPlatform.current).")
        } else {
            throw UsageError("give --language; no linked renderer claims \(path)")
        }
        return (language, try readText(path))
    }

    private func readText(_ path: String) throws -> String {
        let data: Data
        do {
            data = path == "-" ? try streams.readInput() : try Data(contentsOf: URL(fileURLWithPath: path))
        } catch {
            throw Failure(.inputOutput, "\(path): \(Streams.reason(error))")
        }
        guard let text = String(validating: data, as: UTF8.self) else { throw Failure(.negative, "\(path) is not UTF-8 text") }
        return text
    }

    /// The text of a JSON file, after a look at whether it is JSON, so that the message can name file and line.
    private func readJSON(_ path: String) throws -> String {
        let text = try readText(path)
        do {
            _ = try JSON.parse(text)
        } catch {
            var failure = Failure(any: error, in: text)
            for index in failure.problems.indices { failure.problems[index].path = path }
            throw failure
        }
        return text
    }

    private func parse(_ text: String) throws -> DiagramDocument {
        do { return try DiagramDocument(parsing: text) } catch { throw Failure(any: error, in: text) }
    }

    // MARK: - Output

    /// Says what is still open or was left out.
    private func reportFindings(of projection: Projection, unused: [SelectionFinding] = []) {
        for finding in unused { reporter.report(.report("unused", path: finding.path, finding.message), label: "unused") }
        for question in projection.openQuestions {
            reporter.report(.report("open", path: question.path, question.message, suggestion: question.suggestion), label: "open")
        }
        for finding in projection.leftOut { reporter.report(.report("leftOut", path: finding.path, finding.message), label: "left out") }
        if let note = projection.othersNote { reporter.report(.report("others", note), label: "note") }
    }

    /// Writes the native source, for a nil format, or the drawing.
    private func deliver(_ projection: Projection, of drawn: DiagramRequest? = nil, unused: [SelectionFinding] = [], as format: String?) async throws {
        reportFindings(of: projection, unused: unused)
        guard let format else { return try emit(Data(projection.request.source.utf8)) }
        try write(await DiagramRuntime.standard().render(projection.request), of: drawn ?? projection.request, as: format)
    }

    private func write(_ artwork: DiagramArtwork, of request: DiagramRequest, as format: String) throws {
        let data: Data
        switch format {
        case "svg":
            guard let svg = artwork.svg else { throw Failure(.unavailable, "\(artwork.engineVersion) makes no SVG", suggestion: "use --format pdf") }
            data = Data((call.has("--embed-source") ? try EmbeddedSource(request).embedding(in: svg) : svg).utf8)
        case "png":
            #if canImport(CoreGraphics)
            data = try artwork.png()
            #else
            throw Failure(.unavailable, "PNG needs CoreGraphics")
            #endif
        default: data = artwork.pdf
        }
        try emit(data)
        reporter.report(.report("drawn", "\(artwork.engineVersion) \(artwork.width)×\(artwork.height) pt"))
    }

    /// Writes to standard output or to a file, which then is whole or as before.
    private func emit(_ data: Data) throws {
        guard let path = call.value("--output"), path != "-" else {
            do { return try streams.write(data) } catch { throw Failure(.inputOutput, "standard output: \(Streams.reason(error))") }
        }
        // Something like /dev/null is written to, not replaced.
        let type = try? FileManager.default.attributesOfItem(atPath: path)[.type] as? FileAttributeType
        do {
            if let type, ![.typeRegular, .typeSymbolicLink].contains(type) {
                let handle = try FileHandle(forWritingTo: URL(fileURLWithPath: path))
                try handle.write(contentsOf: data)
                try handle.close()
            } else {
                try data.write(to: URL(fileURLWithPath: path).resolvingSymlinksInPath(), options: .atomic)
            }
        } catch {
            throw Failure(.inputOutput, "\(path): \(Streams.reason(error))")
        }
    }
}
