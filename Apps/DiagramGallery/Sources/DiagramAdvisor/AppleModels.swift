// SPDX-License-Identifier: Apache-2.0
#if canImport(FoundationModels) && (os(macOS) || os(iOS))
import Foundation
import FoundationModels
#if os(macOS)
import Security
#endif

/// Apple's two foundation models, and which of them this app may use now.
public enum AppleModel: String, CaseIterable, Identifiable, Hashable, Sendable {
    /// Apple's server model with a context of 32K tokens and reasoning. Needs a network connection, has a
    /// daily limit per person and an entitlement that Apple grants to a developer account.
    case privateCloudCompute
    /// The model on the device: 4K or 8K tokens, offline, without a limit.
    case onDevice

    #if os(iOS)
    /// An app on iPhone and iPad can't read its own entitlements. Without Apple's, a prompt to Private
    /// Cloud Compute ends the app, so only the model on the device is offered there.
    public static let allCases: [AppleModel] = [.onDevice]
    #endif

    public var id: Self { self }

    public var title: String {
        switch self {
        case .privateCloudCompute: "Private Cloud Compute"
        case .onDevice: Device.title
        }
    }

    public enum Status: Hashable, Sendable {
        case ready
        /// Ready, with little of today's limit left.
        case nearLimit
        /// Not now, for the reason in words.
        case unavailable(String)

        public var isReady: Bool {
            if case .unavailable = self { false } else { true }
        }
    }

    public var status: Status {
        switch self {
        case .privateCloudCompute: Self.cloudStatus
        case .onDevice: Self.deviceStatus
        }
    }

    /// The model for the advisor. Ask only while ``status`` is ready: without its
    /// entitlement, a prompt to Private Cloud Compute ends the app.
    public var advisorModel: (any AdvisorModel)? {
        guard status.isReady else { return nil }
        switch self {
        case .privateCloudCompute: return Self.cloud.map(CloudAdvisorModel.init)
        case .onDevice: return DeviceAdvisorModel()
        }
    }

    // MARK: Private Cloud Compute

    static let entitlement = "com.apple.developer.private-cloud-compute"

    /// Whether this app is signed with Apple's entitlement. The framework reports
    /// the model as available without it and then stops the app at the first prompt.
    static let isEntitled: Bool = {
        #if os(macOS)
        guard let task = SecTaskCreateFromSelf(nil) else { return false }
        return SecTaskCopyValueForEntitlement(task, entitlement as CFString, nil) as? Bool ?? false
        #else
        return false
        #endif
    }()

    /// One instance for the app, because each checks in with the server.
    static let cloud: PrivateCloudComputeLanguageModel? = isEntitled ? PrivateCloudComputeLanguageModel() : nil

    private static var cloudStatus: Status {
        guard let cloud else {
            return .unavailable("This build isn't signed with Apple's entitlement for Private Cloud Compute.")
        }
        switch cloud.availability {
        case .available: break
        case .unavailable(.deviceNotEligible): return .unavailable("\(Device.start) doesn't support Apple Intelligence.")
        case .unavailable(.systemNotReady): return .unavailable("Private Cloud Compute isn't ready yet. Try again later.")
        default: return .unavailable("Private Cloud Compute isn't available.")
        }
        if cloud.quotaUsage.isLimitReached { return .unavailable(limitMessage(cloud.quotaUsage.resetDate)) }
        if case .belowLimit(let info) = cloud.quotaUsage.status, info.isApproachingLimit { return .nearLimit }
        return .ready
    }

    private static func limitMessage(_ reset: Date?) -> String {
        guard let reset else { return "Today's limit for Private Cloud Compute is used up." }
        return "The limit for Private Cloud Compute is used up until \(reset.formatted(date: .abbreviated, time: .shortened))."
    }

    /// Opens Apple's offer for a higher limit; nil while there is none.
    @MainActor public static var raiseLimit: (() -> Void)? {
        guard let suggestion = cloud?.quotaUsage.limitIncreaseSuggestion else { return nil }
        return { suggestion.show() }
    }

    // MARK: On the device

    private static var deviceStatus: Status {
        switch SystemLanguageModel.default.availability {
        case .available: .ready
        case .unavailable(.deviceNotEligible): .unavailable("\(Device.start) doesn't support Apple Intelligence.")
        case .unavailable(.appleIntelligenceNotEnabled): .unavailable("Apple Intelligence is turned off in \(Device.settings).")
        case .unavailable(.modelNotReady): .unavailable("The model on \(Device.this) is still being prepared. Try again later.")
        default: .unavailable("The model on \(Device.this) isn't available.")
        }
    }
}

// MARK: Models

private struct CloudAdvisorModel: AdvisorModel {
    let model: PrivateCloudComputeLanguageModel

    var name: String { AppleModel.privateCloudCompute.title }
    /// Asks the server, so it fails without a network connection.
    var contextSize: Int {
        get async throws {
            do { return try await model.contextSize } catch { throw advisorError(error) }
        }
    }

    /// Little reasoning, because the catalogue fills most of the context.
    func choose(_ prompt: AdvisorPrompt, count: ClosedRange<Int>) async throws -> [String] {
        try await answer(prompt, as: PickedIDs.self, reasoning: .light).ids
    }

    func recommend(_ prompt: AdvisorPrompt) async throws -> AdvisorAnswer {
        try await answer(prompt, as: Recommendation.self, reasoning: .moderate).answer
    }

    private func answer<Content: Generable & Sendable>(_ prompt: AdvisorPrompt, as type: Content.Type,
                                                       reasoning: ContextOptions.ReasoningLevel) async throws -> Content {
        let session = LanguageModelSession(model: model, instructions: prompt.instructions)
        do {
            return try await session.respond(to: Prompt(prompt.text), generating: type,
                                             contextOptions: ContextOptions(includeSchemaInPrompt: true, reasoningLevel: reasoning)).content
        } catch {
            throw advisorError(error)
        }
    }
}

private struct DeviceAdvisorModel: AdvisorModel {
    var name: String { AppleModel.onDevice.title }
    var contextSize: Int { SystemLanguageModel.default.contextSize }

    /// Holds the model to the ids on offer and to a least number. Left free, it names one type and stops.
    func choose(_ prompt: AdvisorPrompt, count: ClosedRange<Int>) async throws -> [String] {
        let session = LanguageModelSession(model: SystemLanguageModel.default, instructions: prompt.instructions)
        do {
            let id = DynamicGenerationSchema(name: "ID", anyOf: prompt.ids)
            let list = DynamicGenerationSchema(arrayOf: id, minimumElements: count.lowerBound, maximumElements: count.upperBound)
            let schema = try GenerationSchema(root: DynamicGenerationSchema(name: "Selection", properties: [.init(name: "ids", schema: list)]),
                                              dependencies: [])
            // The ids are in the prompt already; the schema would repeat them.
            return try await session.respond(to: Prompt(prompt.text), schema: schema, includeSchemaInPrompt: false)
                .content.value([String].self, forProperty: "ids")
        } catch {
            throw advisorError(error)
        }
    }

    func recommend(_ prompt: AdvisorPrompt) async throws -> AdvisorAnswer {
        try await answer(prompt, as: Recommendation.self).answer
    }

    private func answer<Content: Generable & Sendable>(_ prompt: AdvisorPrompt, as type: Content.Type) async throws -> Content {
        let session = LanguageModelSession(model: SystemLanguageModel.default, instructions: prompt.instructions)
        do {
            return try await session.respond(to: Prompt(prompt.text), generating: type).content
        } catch {
            throw advisorError(error)
        }
    }
}

/// The advisor's words for an error of the framework.
private func advisorError(_ error: any Error) -> any Error {
    switch error {
    case is CancellationError:
        return error
    case let error as LanguageModelError:
        switch error {
        case .contextSizeExceeded: return AdvisorError.tooLong
        case .refusal, .guardrailViolation: return AdvisorError.refused
        case .unsupportedLanguageOrLocale: return AdvisorError.unsupportedLanguage
        default: return AdvisorError.unavailable(error.localizedDescription)
        }
    default:
        return AdvisorError.unavailable(error.localizedDescription)
    }
}

// MARK: Typed answers

@Generable private struct PickedIDs: Sendable {
    @Guide(description: "Ids from the catalogue, the best first", .maximumCount(10))
    var ids: [String]
}

@Generable private struct Recommendation: Sendable {
    @Generable struct Choice: Sendable {
        @Guide(description: "The id on the card")
        var id: String
        @Guide(description: "Why it suits this request, in one or two short sentences")
        var reason: String
        @Guide(description: "Which of the person's data goes where, in one sentence")
        var data: String
        @Guide(description: "One thing to look out for, in one sentence")
        var caution: String
    }

    @Guide(description: "The best first", .minimumCount(1), .maximumCount(3))
    var choices: [Choice]
    @Guide(description: "One short question to the person, or empty")
    var question: String

    var answer: AdvisorAnswer {
        AdvisorAnswer(choices: choices.map { .init(id: $0.id, reason: $0.reason, data: $0.data, caution: $0.caution) },
                      question: question)
    }
}
#endif
