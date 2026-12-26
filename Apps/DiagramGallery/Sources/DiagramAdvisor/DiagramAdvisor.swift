// SPDX-License-Identifier: Apache-2.0
import DiagramProfiles

/// Finds the diagram types that suit a request in plain words.
///
/// There is no index and no embedding: the catalogue goes into the prompt as
/// it is, coarse first and then in detail.
///
/// 1. The model reads a summary of every type and picks a longlist.
/// 2. It reads the full cards of those and recommends up to three.
///
/// The summary of all types takes about 22,000 tokens. A model with a smaller
/// context first picks families, and reads their types in as many parts as it needs.
/// What a model names is looked up in the catalogue, so advice never contains
/// a type that doesn't exist.
public struct DiagramAdvisor: Sendable {
    /// Where the advisor is.
    public enum Step: Hashable, Sendable {
        /// Choosing among families, for a model with a small context.
        case families(Int)
        /// Choosing among this many types.
        case longlist(Int)
        /// Reading the cards of these types.
        case comparing([DiagramType])
    }

    /// The longest longlist.
    static let longlist = 10
    static let familyLimit = 6

    private let digest: CatalogueDigest

    public init(catalogue: DiagramCatalogue) {
        digest = CatalogueDigest(catalogue)
    }

    /// - Parameters:
    ///   - request: what the person wants to show, in any language the model knows.
    ///   - report: called at the start of each step.
    /// - Throws: ``AdvisorError``, `CancellationError`, or what the model throws.
    public func advise(on request: String, with model: some AdvisorModel,
                       report: @Sendable (Step) async -> Void = { _ in }) async throws -> Advice {
        // Of the context a quarter is left for the answer, its schema and reasoning.
        var budget = try await model.contextSize * 3 / 4
        while true {
            do {
                return try await advise(on: request, with: model, budget: budget, report: report)
            } catch AdvisorError.tooLong where budget > 1500 {
                // The estimate was too low for this text. Smaller parts need more calls, but fit.
                budget /= 2
            }
        }
    }

    private func advise(on request: String, with model: some AdvisorModel, budget: Int,
                        report: @Sendable (Step) async -> Void) async throws -> Advice {
        var types = digest.catalogue.types
        if Self.chooseTypes(request, digest.overview(of: types)).tokens > budget {
            let families = digest.families
            await report(.families(families.count))
            let named = try await choose(from: families, limit: Self.familyLimit, budget: budget, model: model,
                                         prompt: { Self.chooseFamilies(request, digest.overview(of: $0)) })
            let byID = Dictionary(families.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            types = Self.unique(named).compactMap { byID[$0.lowercased()] }.flatMap(\.types)
            guard !types.isEmpty else { throw AdvisorError.nothingFound }
        }

        await report(.longlist(types.count))
        let named = try await choose(from: types, limit: Self.longlist, budget: budget, model: model,
                                     prompt: { Self.chooseTypes(request, digest.overview(of: $0)) })
        // A type that wasn't on offer is still one of the catalogue, so it may stay.
        let longlist = Array(Self.unique(named.compactMap(digest.type)).prefix(Self.longlist))
        guard !longlist.isEmpty else { throw AdvisorError.nothingFound }

        let compared = fitting(longlist, request: request, budget: budget)
        guard !compared.isEmpty else { throw AdvisorError.tooLong }
        await report(.comparing(compared))
        let answer = try await model.recommend(Self.compare(request, compared.map(digest.card)))
        try Task.checkCancellation()
        var seen: Set<DiagramType> = []
        let choices = answer.choices.compactMap { choice -> Advice.Choice? in
            guard let type = digest.type(choice.id), compared.contains(type), seen.insert(type).inserted else { return nil }
            return Advice.Choice(type: type, reason: choice.reason, data: choice.data, caution: choice.caution)
        }
        guard !choices.isEmpty else { throw AdvisorError.nothingFound }
        let question = answer.question.flatMap { $0.contains { !$0.isWhitespace } ? $0 : nil }
        return Advice(request: request, choices: Array(choices.prefix(3)),
                      others: longlist.filter { !seen.contains($0) }, question: question, model: model.name)
    }

    /// Asks once for each part that fits, and takes turns between the parts so
    /// that the best of each come first.
    private func choose<Item: Sendable>(from items: [Item], limit: Int, budget: Int, model: some AdvisorModel,
                                        prompt: ([Item]) -> AdvisorPrompt) async throws -> [String] {
        var picks: [[String]] = []
        for part in try Self.parts(of: items, fits: { prompt($0).tokens <= budget }) {
            try Task.checkCancellation()
            picks.append(try await Array(model.choose(prompt(part), limit: limit).prefix(limit)))
        }
        return (0..<limit).flatMap { rank in picks.compactMap { rank < $0.count ? $0[rank] : nil } }
    }

    /// The items in order, in as few halvings as fit.
    static func parts<Item>(of items: [Item], fits: ([Item]) -> Bool) throws -> [[Item]] {
        if items.isEmpty { return [] }
        if fits(items) { return [items] }
        // Not even one item beside the request.
        guard items.count > 1 else { throw AdvisorError.tooLong }
        let middle = items.count / 2
        return try parts(of: Array(items[..<middle]), fits: fits) + parts(of: Array(items[middle...]), fits: fits)
    }

    /// The first types of the longlist whose cards fit together.
    private func fitting(_ types: [DiagramType], request: String, budget: Int) -> [DiagramType] {
        var count = types.count
        while count > 0, Self.compare(request, types.prefix(count).map(digest.card)).tokens > budget { count -= 1 }
        return Array(types.prefix(count))
    }

    private static func unique<Item: Hashable>(_ items: [Item]) -> [Item] {
        var seen: Set<Item> = []
        return items.filter { seen.insert($0).inserted }
    }
}

// MARK: Prompts

extension DiagramAdvisor {
    static func chooseFamilies(_ request: String, _ overview: String) -> AdvisorPrompt {
        AdvisorPrompt(instructions: """
            You help people choose a diagram. You get a catalogue of diagram families as JSON, grouped by the kind \
            of data, and what a person wants to show. Pick the families that may hold a suitable diagram, the best \
            first. Answer only with ids from the catalogue, exactly as written there. Leave out what doesn't fit.
            """, text: text(request, "Catalogue of families, id and content", overview))
    }

    static func chooseTypes(_ request: String, _ overview: String) -> AdvisorPrompt {
        AdvisorPrompt(instructions: """
            You help people choose a diagram. You get a catalogue of diagram types as JSON, grouped by the kind of \
            data, and what a person wants to show. Pick the types worth a closer look, the best first. Go by the \
            question the person wants answered and by the data they have, not by the words alone. Include different \
            approaches if several could work. Answer only with ids from the catalogue, exactly as written there.
            """, text: text(request, "Catalogue of diagram types, id and content", overview))
    }

    static func compare(_ request: String, _ cards: [String]) -> AdvisorPrompt {
        AdvisorPrompt(instructions: """
            You help people choose a diagram. You get what a person wants to show and the cards of some diagram \
            types. Recommend one to three of them, the best first. A card's notFor says when another type serves \
            better, and hides what the reader won't see. Use the id exactly as on the card. Give the reason in one or \
            two short sentences about this request, say which of the person's data goes where, and name one thing to \
            look out for. If something is missing that could change your choice, ask one short question, otherwise \
            leave it empty. Write in the language of the person's request.
            """, text: text(request, "Cards", "[\(cards.joined(separator: ",\n"))]"))
    }

    /// The catalogue first and the request last, where a model heeds it best.
    private static func text(_ request: String, _ title: String, _ json: String) -> String {
        "\(title):\n\(json)\n\nWhat the person wants to show:\n\(request)"
    }
}

/// The diagram types that suit a request.
public struct Advice: Hashable, Sendable {
    public struct Choice: Hashable, Sendable, Identifiable {
        public var type: DiagramType
        public var reason: String
        public var data: String
        public var caution: String

        public var id: DiagramType { type }
    }

    public var request: String
    /// One to three, the best first.
    public var choices: [Choice]
    /// The rest of the longlist.
    public var others: [DiagramType]
    /// What the person could add for a better answer.
    public var question: String?
    /// The model that answered.
    public var model: String
}
