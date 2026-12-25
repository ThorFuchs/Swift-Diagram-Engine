import DiagramProfiles
import Foundation

/// What Swift-Diagram-Catalog says about each type beyond its name: the cards,
/// the preparations, and the words a search may find a type by.
struct CatalogueKnowledge: Sendable {
    let catalogue: DiagramCatalogue
    /// The card's questions, strengths and typical use, by type.
    private let words: [String: String]

    init(_ catalogue: DiagramCatalogue) {
        self.catalogue = catalogue
        words = Dictionary(uniqueKeysWithValues: catalogue.cards.map { type, card in
            (type.description, (card.answers + card.emphasizes + [card.example]).joined(separator: "\n"))
        })
    }

    /// Reads several hundred small files, so not on the main actor.
    @concurrent static func load() async throws -> CatalogueKnowledge {
        try CatalogueKnowledge(.bundled())
    }

    func card(_ type: DiagramTypes.Kind) -> DiagramCard? {
        DiagramType(type.id).flatMap { catalogue.cards[$0] }
    }

    func preparation(_ type: DiagramTypes.Kind) -> Preparation? {
        DiagramType(type.id).flatMap { catalogue.preparations[$0] }
    }

    /// What a search looks through on the type's card.
    func words(_ type: DiagramTypes.Kind) -> String { words[type.id] ?? "" }
}

/// Which types the catalogue page shows.
struct CatalogueFilter: Hashable, Sendable {
    /// What the diagram answers, such as `share`.
    var question: String?
    /// The shape of its data, such as `trees`.
    var model: String?
    /// The engine that draws it.
    var engine: GalleryEngine?

    var isEmpty: Bool { self == CatalogueFilter() }
}
