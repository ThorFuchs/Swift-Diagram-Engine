// SPDX-License-Identifier: Apache-2.0
import DiagramProfiles
#if canImport(NaturalLanguage)
import Foundation
import NaturalLanguage
#endif

/// Finds the diagram types that suit a request in plain words.
///
/// There is no index and no embedding: the catalogue goes into the prompt as
/// it is, coarse first and then in detail.
///
/// 1. The model reads a summary of every type and picks a longlist.
/// 2. It reads the full cards of those and recommends up to three.
///
/// The summary of all types takes about 24,000 tokens. Where that is too long, each
/// type keeps only the first question it answers. A model with a smaller
/// context first picks what the person wants to show, such as a share or a flow,
/// and reads the types for that in as many parts as it needs.
/// What a model names is looked up in the catalogue, so advice never contains
/// a type that doesn't exist.
public struct DiagramAdvisor: Sendable {
    /// Where the advisor is.
    public enum Step: Hashable, Sendable {
        /// Choosing what the request is about, for a model with a small context.
        case topics(Int)
        /// Choosing among this many types.
        case longlist(Int)
        /// Reading the cards of these types.
        case comparing([DiagramType])
    }

    /// The longest longlist.
    static let longlist = 10
    /// Fewer would leave nothing to compare: a small model likes to stop after one.
    static let shortest = 3
    /// A model that reads the whole catalogue at once has room for more cards, and
    /// takes the smallest number it is given for the one that is wanted.
    static let shortestOfAll = 6
    /// A request can be about a second thing, such as a share and its change, and a
    /// small model's first choice is not always the best one.
    static let topicCount = 2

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
        var fewest = Self.shortestOfAll
        // Of a catalogue that has outgrown the context, a shorter summary of every type is better than two topics.
        let whole = [false, true].first { Self.chooseTypes(request, digest.overview(of: types, brief: $0)).tokens <= budget }
        let brief = whole ?? false
        if whole == nil {
            fewest = Self.shortest
            let topics = digest.topics
            await report(.topics(topics.count))
            let named = try await choose(from: topics, count: Self.topicCount...Self.topicCount, budget: budget, model: model,
                                         prompt: { Self.chooseTopics(request, digest.overview(of: $0), ids: $0.map(\.id)) })
            let byID = Dictionary(topics.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            types = Self.unique(Self.unique(named).compactMap { byID[$0.lowercased()] }.flatMap(\.types))
            guard !types.isEmpty else { throw AdvisorError.nothingFound }
        }

        await report(.longlist(types.count))
        let named = try await choose(from: types, count: fewest...Self.longlist, budget: budget, model: model,
                                     prompt: { Self.chooseTypes(request, digest.overview(of: $0, brief: brief), ids: $0.map(digest.id), fewest: fewest) })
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
    private func choose<Item: Sendable>(from items: [Item], count: ClosedRange<Int>, budget: Int, model: some AdvisorModel,
                                        prompt: ([Item]) -> AdvisorPrompt) async throws -> [String] {
        var picks: [[String]] = []
        for part in try Self.parts(of: items, fits: { prompt($0).tokens <= budget }) {
            try Task.checkCancellation()
            let most = min(count.upperBound, part.count)
            let picked = try await model.choose(prompt(part), count: min(count.lowerBound, most)...most)
            picks.append(Array(Self.unique(picked).prefix(most)))
        }
        return (0..<count.upperBound).flatMap { rank in picks.compactMap { rank < $0.count ? $0[rank] : nil } }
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
    static func chooseTopics(_ request: String, _ overview: String, ids: [String] = []) -> AdvisorPrompt {
        AdvisorPrompt(instructions: """
            You help people choose a diagram. You get a list of what diagrams can show as JSON, each with the \
            question it answers and some diagrams that do, and what a person wants to show. Pick the one that matches \
            the person's question best, then the next best. Go by what the person's data is as well: regions or places, \
            dates, parts of a whole, parts within parts, links between things, steps, or plain values. Answer only with \
            ids from the list.
            """, text: text(request, "What diagrams can show, id and question", overview), ids: ids)
    }

    static func chooseTypes(_ request: String, _ overview: String, ids: [String] = [], fewest: Int = shortestOfAll) -> AdvisorPrompt {
        AdvisorPrompt(instructions: """
            You help people choose a diagram. You get a catalogue of diagram types as JSON, grouped by the kind of \
            data, and what a person wants to show. Pick the types worth a closer look, the best first. Go by the \
            question the person wants answered and by the data they have, not by the words alone. Pick \
            \(fewest == shortest ? "at least three" : "\(fewest) to \(longlist)"), \
            with different approaches; a later step compares them. Answer only with ids from the catalogue, exactly as written there.
            """, text: text(request, "Catalogue of diagram types, id and content, with other names in brackets", overview), ids: ids)
    }

    static func compare(_ request: String, _ cards: [String]) -> AdvisorPrompt {
        AdvisorPrompt(instructions: """
            You help people choose a diagram. You get what a person wants to show and the cards of some diagram \
            types. Recommend one to three of them, the best first, and only those that suit the request well: one good \
            type is better than a second that you would advise against. A card's notFor says when another type serves \
            better, and hides what the reader won't see. Use the id exactly as on the card. Give the reason in one or \
            two short sentences about this request, say which of the person's data goes where, and name one thing to \
            look out for. If something is missing that could change your choice, ask one short question, otherwise \
            leave it empty. Write in plain everyday words about the data and the diagram, without addressing the person \
            as "you". \(answerLanguage(request))
            """, text: text(request, "Cards", "[\(cards.joined(separator: ",\n"))]"))
    }

    /// Names the language where it can, because a small model otherwise answers in that of the cards.
    private static func answerLanguage(_ request: String) -> String {
        #if canImport(NaturalLanguage)
        if let code = NLLanguageRecognizer.dominantLanguage(for: request)?.rawValue,
           let name = Locale(identifier: "en").localizedString(forIdentifier: code) {
            return "The person writes in \(name). Write every text of your answer in \(name)."
        }
        #endif
        return "Write in the language of the person's request."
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
