import Foundation
import CoreGraphics

/// How far an example goes: a starting point, a realistic case, or the
/// polished one to show off.
public enum ExampleTier: String, CaseIterable, Identifiable, Hashable, Sendable, Codable {
    case simple, advanced, showcase

    public var id: Self { self }

    public var title: String {
        switch self {
        case .simple: "Simple"
        case .advanced: "Advanced"
        case .showcase: "Showcase"
        }
    }

    public var symbol: String {
        switch self {
        case .simple: "circle"
        case .advanced: "circle.lefthalf.filled"
        case .showcase: "sparkles"
        }
    }
}

/// One example: a source file of the gallery and how it is presented.
public struct GalleryExample: Identifiable, Hashable, Sendable {
    /// `engine/file`, stable across launches.
    public let id: String
    public let engine: GalleryEngine
    public let file: String
    public let title: String
    public let summary: String
    /// The section (the diagram type) it belongs to.
    public let section: String
    public let tier: ExampleTier?
    /// The syntax features it demonstrates.
    public let features: [String]
    /// Whether it reads well when the engine draws for dark mode.
    public let darkSafe: Bool
    public let hints: RenderHints
    public let source: String
}

/// A heading of an engine's examples: one diagram type.
public struct GallerySection: Identifiable, Hashable, Sendable {
    public var id: String { engine.rawValue + "/" + title }
    public let engine: GalleryEngine
    public let title: String
    public let symbol: String
    public let summary: String?
    public let examples: [GalleryExample]
}

/// Where an engine's examples came from: the engine repository and commit
/// that `Scripts/sync-examples.py` copied them from.
public struct CatalogueSource: Hashable, Sendable, Codable {
    public let repository: String
    public let ref: String
    public let commit: String
}

/// The bundled examples. Each engine's folder under `Resources/Examples`
/// is a copy of that engine repository's `Examples/Catalog`: a
/// `catalog.json` listing diagram types, each with a simple, an advanced
/// and a showcase example, then variations without a tier. Some carry the older
/// `sections.json`.
public struct Catalogue: Sendable {
    public let sections: [GalleryEngine: [GallerySection]]
    public let sources: [GalleryEngine: CatalogueSource]

    public func sections(of engine: GalleryEngine) -> [GallerySection] { sections[engine] ?? [] }

    public func examples(of engine: GalleryEngine) -> [GalleryExample] {
        sections(of: engine).flatMap(\.examples)
    }

    public var allExamples: [GalleryExample] {
        GalleryEngine.available.flatMap { examples(of: $0) }
    }

    public func example(id: String) -> GalleryExample? {
        allExamples.first { $0.id == id }
    }

    /// The bundled `Examples` folder.
    static var examplesFolder: URL? { Bundle.module.url(forResource: "Examples", withExtension: nil) }

    /// `catalog.json`, the engine repositories' manifest.
    struct CatalogManifest: Decodable {
        struct Kind: Decodable {
            let id: String
            let title: String
            let symbol: String
            let summary: String?
            let examples: [Entry]
        }
        struct Entry: Decodable {
            let file: String
            let tier: ExampleTier?
            let title: String
            let summary: String
            let features: [String]?
            let darkSafe: Bool?
            let size: [Double]?
        }
        let types: [Kind]
    }

    /// `sections.json`, the gallery's first manifest.
    struct SectionsManifest: Decodable {
        struct Section: Decodable {
            let title: String
            let symbol: String
            let examples: [Entry]
        }
        struct Entry: Decodable {
            let file: String
            let title: String
            let summary: String
            let size: [Double]?
        }
        let sections: [Section]
    }

    /// Reads the bundled catalogue. A missing or broken manifest leaves its
    /// engine without examples; the playground still works.
    public static func load() -> Catalogue {
        guard let root = examplesFolder else { return Catalogue(sections: [:], sources: [:]) }
        var result: [GalleryEngine: [GallerySection]] = [:]
        var sources: [GalleryEngine: CatalogueSource] = [:]
        for engine in GalleryEngine.available {
            let folder = root.appending(path: engine.rawValue, directoryHint: .isDirectory)
            if let data = try? Data(contentsOf: folder.appending(path: "SOURCE.json")),
               let source = try? JSONDecoder().decode(CatalogueSource.self, from: data) {
                sources[engine] = source
            }
            let sections = catalogSections(engine, folder) ?? legacySections(engine, folder) ?? []
            result[engine] = sections.filter { !$0.examples.isEmpty }
        }
        return Catalogue(sections: result, sources: sources)
    }

    private static func read(_ folder: URL, _ file: String) -> String? {
        (try? String(contentsOf: folder.appending(path: file), encoding: .utf8))?.trimmingCharacters(in: .newlines)
    }

    static func catalogSections(_ engine: GalleryEngine, _ folder: URL) -> [GallerySection]? {
        guard let data = try? Data(contentsOf: folder.appending(path: "catalog.json")),
              let manifest = try? JSONDecoder().decode(CatalogManifest.self, from: data) else { return nil }
        return manifest.types.map { kind in
            let examples = kind.examples.compactMap { entry -> GalleryExample? in
                guard let source = read(folder, entry.file) else { return nil }
                let size = entry.size.flatMap { $0.count == 2 ? CGSize(width: $0[0], height: $0[1]) : nil }
                return GalleryExample(id: engine.rawValue + "/" + entry.file, engine: engine, file: entry.file,
                                      title: entry.title, summary: entry.summary, section: kind.title,
                                      tier: entry.tier, features: entry.features ?? [], darkSafe: entry.darkSafe ?? false,
                                      hints: RenderHints(size: size), source: source)
            }
            let ordered = examples.sorted { ($0.tier.map(order) ?? 9) < ($1.tier.map(order) ?? 9) }
            return GallerySection(engine: engine, title: kind.title, symbol: kind.symbol, summary: kind.summary, examples: ordered)
        }
    }

    private static func order(_ tier: ExampleTier) -> Int { ExampleTier.allCases.firstIndex(of: tier) ?? 9 }

    static func legacySections(_ engine: GalleryEngine, _ folder: URL) -> [GallerySection]? {
        guard let data = try? Data(contentsOf: folder.appending(path: "sections.json")),
              let manifest = try? JSONDecoder().decode(SectionsManifest.self, from: data) else { return nil }
        return manifest.sections.map { section in
            let examples = section.examples.compactMap { entry -> GalleryExample? in
                guard let source = read(folder, entry.file) else { return nil }
                let size = entry.size.flatMap { $0.count == 2 ? CGSize(width: $0[0], height: $0[1]) : nil }
                return GalleryExample(id: engine.rawValue + "/" + entry.file, engine: engine, file: entry.file,
                                      title: entry.title, summary: entry.summary, section: section.title,
                                      tier: nil, features: [], darkSafe: true, hints: RenderHints(size: size), source: source)
            }
            return GallerySection(engine: engine, title: section.title, symbol: section.symbol, summary: nil, examples: examples)
        }
    }
}
