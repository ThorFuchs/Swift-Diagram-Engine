// SPDX-License-Identifier: Apache-2.0

/// A language model as the advisor uses it: one prompt, one typed answer, no
/// memory of earlier ones.
public protocol AdvisorModel: Sendable {
    /// The name to show, such as "Private Cloud Compute".
    var name: String { get }
    /// How many tokens instructions, prompt, reasoning and answer may have together.
    var contextSize: Int { get async throws }

    /// Picks ids from the list in the prompt, the best first and as many as `count` allows.
    func choose(_ prompt: AdvisorPrompt, count: ClosedRange<Int>) async throws -> [String]
    /// Compares the cards in the prompt and recommends up to three.
    func recommend(_ prompt: AdvisorPrompt) async throws -> AdvisorAnswer
}

/// Everything a model is told in one call.
public struct AdvisorPrompt: Hashable, Sendable {
    public var instructions: String
    public var text: String
    /// The ids the text offers to choose from. A model that can be held to a list gives no other.
    public var ids: [String]

    public init(instructions: String, text: String, ids: [String] = []) {
        self.instructions = instructions
        self.text = text
        self.ids = ids
    }

    public var tokens: Int { Self.tokens(instructions) + Self.tokens(text) }

    /// A cautious estimate. Apple counts three to four characters of English per
    /// token, and a character of Chinese or Japanese as one. Private Cloud
    /// Compute has no way to count them.
    static func tokens(_ text: String) -> Int { (text.utf8.count + 2) / 3 }
}

/// A model's comparison, as it wrote it. ``DiagramAdvisor`` checks the ids.
public struct AdvisorAnswer: Hashable, Sendable {
    public struct Choice: Hashable, Sendable {
        public var id: String
        /// Why it suits the request.
        public var reason: String
        /// Which data goes where.
        public var data: String
        /// What it hides or what to look out for.
        public var caution: String

        public init(id: String, reason: String, data: String, caution: String) {
            self.id = id
            self.reason = reason
            self.data = data
            self.caution = caution
        }
    }

    /// The best first.
    public var choices: [Choice]
    /// Something the person could say to get a better answer.
    public var question: String?

    public init(choices: [Choice], question: String? = nil) {
        self.choices = choices
        self.question = question
    }
}

/// Why there is no advice.
public enum AdvisorError: Error, Hashable, Sendable {
    /// The prompt and its answer don't fit into the model's context.
    case tooLong
    /// The model or its safety check declined.
    case refused
    /// The model doesn't know the language of the request.
    case unsupportedLanguage
    /// The model can't be reached or may not be used now, for the reason given.
    case unavailable(String)
    /// The model named no diagram type of the catalogue.
    case nothingFound
}
