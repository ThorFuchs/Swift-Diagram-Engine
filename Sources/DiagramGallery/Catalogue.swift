import Foundation

/// One example: a source file of the gallery and how it is presented.
public struct GalleryExample: Identifiable, Hashable, Sendable {
    /// `engine/file`, stable across launches.
    public let id: String
    public let engine: DiagramEngine
    public let file: String
    public let title: String
    public let summary: String
    public let section: String
    public let source: String
}

/// A heading of an engine's examples.
public struct GallerySection: Identifiable, Hashable, Sendable {
    public var id: String { engine.rawValue + "/" + title }
    public let engine: DiagramEngine
    public let title: String
    public let symbol: String
    public let examples: [GalleryExample]
}

/// The bundled examples: `Resources/Examples/<engine>/sections.json` lists
/// each engine's sections and the source files beside it.
public struct Catalogue: Sendable {
    public let sections: [DiagramEngine: [GallerySection]]

    public func sections(of engine: DiagramEngine) -> [GallerySection] { sections[engine] ?? [] }

    public func examples(of engine: DiagramEngine) -> [GalleryExample] {
        sections(of: engine).flatMap(\.examples)
    }

    public var allExamples: [GalleryExample] {
        DiagramEngine.available.flatMap { examples(of: $0) }
    }

    public func example(id: String) -> GalleryExample? {
        allExamples.first { $0.id == id }
    }

    /// The bundled `Examples` folder.
    static var examplesFolder: URL? { Bundle.module.url(forResource: "Examples", withExtension: nil) }

    private struct Manifest: Decodable {
        struct Section: Decodable {
            let title: String
            let symbol: String
            let examples: [Entry]
        }
        struct Entry: Decodable {
            let file: String
            let title: String
            let summary: String
        }
        let sections: [Section]
    }

    /// Reads the bundled catalogue. A missing or broken manifest leaves its
    /// engine without examples; the playground still works.
    public static func load() -> Catalogue {
        var result: [DiagramEngine: [GallerySection]] = [:]
        guard let root = examplesFolder else { return Catalogue(sections: [:]) }
        for engine in DiagramEngine.available {
            let folder = root.appending(path: engine.rawValue, directoryHint: .isDirectory)
            guard let data = try? Data(contentsOf: folder.appending(path: "sections.json")),
                  let manifest = try? JSONDecoder().decode(Manifest.self, from: data) else { continue }
            result[engine] = manifest.sections.map { section in
                let examples = section.examples.compactMap { entry -> GalleryExample? in
                    guard let source = try? String(contentsOf: folder.appending(path: entry.file), encoding: .utf8) else { return nil }
                    return GalleryExample(id: engine.rawValue + "/" + entry.file, engine: engine, file: entry.file,
                                          title: entry.title, summary: entry.summary, section: section.title,
                                          source: source.trimmingCharacters(in: .newlines))
                }
                return GallerySection(engine: engine, title: section.title, symbol: section.symbol, examples: examples)
            }.filter { !$0.examples.isEmpty }
        }
        return Catalogue(sections: result)
    }
}
