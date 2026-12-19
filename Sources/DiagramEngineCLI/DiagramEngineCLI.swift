// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import DiagramEngines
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
///
/// Exit status: 0 drawn, 1 invalid input, 2 usage, 3 backend unavailable,
/// 4 backend failure.
@main
struct DiagramEngineCLI {
    static let usage = """
        usage: diagram-engine capabilities
               diagram-engine render <file|-> [--language <id>] [--appearance light|dark]
                                     [--format pdf|svg|png] [--output <file>]
               diagram-engine project <model/family/profile> --engine <id> [--data <file>]
                                     [--context <file>] [--parameters <file>] [--theme <name>]
                                     [--allow-rounding <path,...>] [--source-only] [--format pdf|svg|png] [--output <file>]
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
        let request = DiagramRequest(language: language, source: source, appearance: try options.appearance())
        try write(try await runtime.render(request), options: options)
    }

    @MainActor
    static func project(_ options: Options) async throws {
        guard let text = options.positional.first, let selector = ProfileSelector(text) else {
            throw UsageError("project needs a model/family/profile selector")
        }
        guard let engine = options["engine"] else { throw UsageError("project needs --engine") }
        let projector = try Projector.bundled()
        guard let specimen = projector.catalog.specimens(for: selector).first else {
            throw UsageError("no specimen for \(selector)")
        }
        // Files are read exactly (Swift-JSON); a number that would round is reported by field.
        func payload(_ name: String, _ example: JSONValue?) throws -> String? {
            if let path = options[name] { return try readText(path) }
            return try example.map { String(decoding: try JSONEncoder().encode($0), as: UTF8.self) }
        }
        let input = try ExactProjectionInput(
            selector: selector, data: payload("data", specimen.example.data) ?? "null",
            context: payload("context", specimen.example.context), parameters: payload("parameters", specimen.example.parameters),
            theme: options["theme"].map { ["theme": $0] } ?? [:],
            precision: PrecisionPolicy(roundingAllowed: Set(options["allow-rounding"]?.split(separator: ",").map(String.init) ?? [])))
        let projection = try await projector.project(input, engine: engine)
        if options.flags.contains("source-only") {
            try emit(Data(projection.request.source.utf8), to: options["output"])
            return
        }
        try write(try await DiagramRuntime.standard().render(projection.request), options: options)
    }

    // MARK: - Output

    static func write(_ artwork: DiagramArtwork, options: Options) throws {
        let format = options["format"] ?? options["output"].map { URL(fileURLWithPath: $0).pathExtension } ?? "pdf"
        let data: Data
        switch format {
        case "pdf": data = artwork.pdf
        case "svg":
            guard let svg = artwork.svg else { throw UsageError("this backend makes no SVG") }
            data = Data(svg.utf8)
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
    static let flagNames: Set<String> = ["source-only"]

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

    func appearance() throws -> DiagramAppearance {
        guard let text = values["appearance"] else { return .light }
        guard let appearance = DiagramAppearance(rawValue: text) else { throw UsageError("invalid appearance \(text)") }
        return appearance
    }
}
