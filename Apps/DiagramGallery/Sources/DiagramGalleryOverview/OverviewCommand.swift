import Foundation
import DiagramGallery

/// `swift run diagram-gallery-overview` writes one overview image per engine.
@main
@MainActor struct OverviewCommand {
    static let usage = """
        usage: diagram-gallery-overview [--out DIR] [--drawings DIR] [ENGINE ...]

        Writes DIR/<engine>.jpg (default: overview) with every example of the engine.
        --drawings reuses the PDFs the tests kept with \(Overview.drawingsVariable)=DIR.
        Engines: \(GalleryEngine.available.map(\.rawValue).joined(separator: ", ")). Default: all.
        """

    static func main() async {
        var out = URL(filePath: "overview", directoryHint: .isDirectory)
        var drawings: URL?
        var engines: [GalleryEngine] = []
        var arguments = CommandLine.arguments.dropFirst()
        while let argument = arguments.popFirst() {
            switch argument {
            case "--out", "--drawings":
                guard let path = arguments.popFirst() else { stop("\(argument) needs a folder\n\n\(usage)") }
                let folder = URL(filePath: path, directoryHint: .isDirectory)
                if argument == "--out" { out = folder } else { drawings = folder }
            case "--help", "-h":
                print(usage)
                return
            default:
                guard let engine = GalleryEngine(rawValue: argument), engine.isAvailable else {
                    stop("no engine named \(argument)\n\n\(usage)")
                }
                engines.append(engine)
            }
        }

        let catalogue = Catalogue.load()
        var failures: [String] = []
        do {
            try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
            for engine in engines.isEmpty ? GalleryEngine.available : engines {
                let file = out.appending(path: engine.rawValue + ".jpg")
                let report = try await Overview.write(engine, from: catalogue, drawings: drawings, to: file)
                print("\(file.path(percentEncoded: false)): \(report.examples) examples")
                failures += report.failures
            }
        } catch {
            stop("\(error)")
        }
        // The sheets are complete, with a note in the field of each failure.
        if !failures.isEmpty { stop("\(failures.count) examples did not draw\n" + failures.joined(separator: "\n")) }
    }

    static func stop(_ message: String) -> Never {
        FileHandle.standardError.write(Data("error: \(message)\n".utf8))
        exit(1)
    }
}
