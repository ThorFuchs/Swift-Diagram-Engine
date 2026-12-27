import DiagramProfiles
import Foundation
import JSON
import Synchronization
import Testing
@testable import DiagramAdvisor

/// Read once; it is several hundred files.
private let bundled = Result { try DiagramCatalogue.bundled() }

/// Answers from fixed lists and keeps every prompt.
private final class ScriptedModel: AdvisorModel {
    let name = "Scripted"
    let contextSize: Int
    let wanted: [String]
    let answer: AdvisorAnswer
    /// Prompts above this many tokens are refused, whatever `contextSize` says.
    let realSize: Int
    let prompts = Mutex<[AdvisorPrompt]>([])

    init(contextSize: Int, wanted: [String], answer: AdvisorAnswer, realSize: Int = .max) {
        self.contextSize = contextSize
        self.wanted = wanted
        self.answer = answer
        self.realSize = realSize
    }

    func choose(_ prompt: AdvisorPrompt, count: ClosedRange<Int>) async throws -> [String] {
        try record(prompt)
        #expect(count.upperBound <= prompt.ids.count && prompt.ids.allSatisfy { prompt.text.contains("\"\($0)\":") })
        return wanted.filter { prompt.text.contains("\"\($0)\":") }
    }

    func recommend(_ prompt: AdvisorPrompt) async throws -> AdvisorAnswer {
        try record(prompt)
        return answer
    }

    private func record(_ prompt: AdvisorPrompt) throws {
        guard prompt.tokens <= realSize else { throw AdvisorError.tooLong }
        prompts.withLock { $0.append(prompt) }
    }
}

private func choice(_ id: String) -> AdvisorAnswer.Choice {
    AdvisorAnswer.Choice(id: id, reason: "It fits.", data: "Region goes on the axis.", caution: "Mind the order.")
}

@Suite("Diagram advisor") struct DiagramAdvisorTests {
    let catalogue: DiagramCatalogue
    let advisor: DiagramAdvisor
    let histogram = DiagramType("sample-populations/histogram/sample-frequency-histogram")!

    init() throws {
        catalogue = try bundled.get()
        advisor = DiagramAdvisor(catalogue: catalogue)
    }

    /// 32K is the context of Private Cloud Compute: two calls, the whole catalogue in the first.
    @Test func aLargeContextReadsTheWholeCatalogueAtOnce() async throws {
        let model = ScriptedModel(contextSize: 32768, wanted: ["sample-frequency-histogram", "vertical-category-column"],
                                  answer: AdvisorAnswer(choices: [choice("sample-frequency-histogram")], question: " "))
        let steps = Mutex<[DiagramAdvisor.Step]>([])
        let advice = try await advisor.advise(on: "How long do our deliveries take?", with: model) { step in
            steps.withLock { $0.append(step) }
        }
        #expect(advice.choices.map(\.type) == [histogram])
        #expect(advice.others.map(\.profile) == ["vertical-category-column"])
        #expect(advice.question == nil)
        #expect(advice.model == "Scripted")
        let prompts = model.prompts.withLock { $0 }
        #expect(prompts.count == 2)
        let digest = CatalogueDigest(catalogue)
        for type in catalogue.types { #expect(prompts[0].text.contains("\"\(digest.id(type))\":"), "\(type)") }
        #expect(prompts.allSatisfy { $0.text.hasSuffix("How long do our deliveries take?") })
        #expect(prompts[1].text.contains("\"hides\""))
        #expect(steps.withLock { $0.count } == 2)
    }

    /// The models on the device have 4K or 8K: the question first, and nothing beyond the context.
    @Test(arguments: [4096, 8192]) func aSmallContextStartsWithTheQuestion(size: Int) async throws {
        let model = ScriptedModel(contextSize: size,
                                  wanted: ["distribution", "amount", "sample-frequency-histogram", "vertical-category-column"],
                                  answer: AdvisorAnswer(choices: [choice("sample-frequency-histogram")]))
        let advice = try await advisor.advise(on: "How long do our deliveries take?", with: model)
        #expect(advice.choices.map(\.type) == [histogram])
        #expect(advice.others.map(\.profile) == ["vertical-category-column"])
        let prompts = model.prompts.withLock { $0 }
        #expect(prompts.allSatisfy { $0.tokens <= size * 3 / 4 })
        #expect(prompts.count <= 8, "\(prompts.count) calls")
        #expect(prompts[0].text.contains("\"distribution\":"))
    }

    /// The estimate can be too low; the advisor then sends less at a time.
    @Test func aRefusedLengthIsSplit() async throws {
        let model = ScriptedModel(contextSize: 32768, wanted: ["distribution", "sample-frequency-histogram"],
                                  answer: AdvisorAnswer(choices: [choice("sample-frequency-histogram")]), realSize: 14000)
        let advice = try await advisor.advise(on: "Delivery times", with: model)
        #expect(advice.choices.map(\.type) == [histogram])
    }

    @Test func aRequestLongerThanTheContextIsRefused() async {
        let model = ScriptedModel(contextSize: 4096, wanted: [], answer: AdvisorAnswer(choices: []))
        await #expect(throws: AdvisorError.tooLong) {
            try await advisor.advise(on: String(repeating: "deliveries ", count: 4000), with: model)
        }
        #expect(model.prompts.withLock { $0.isEmpty })
    }

    /// Where the summaries are too long, they get shorter before any type is left out.
    @Test func aCrowdedContextReadsShorterSummariesOfEveryType() async throws {
        let digest = CatalogueDigest(catalogue)
        let request = "How long do our deliveries take?"
        let brief = DiagramAdvisor.chooseTypes(request, digest.overview(of: catalogue.types, brief: true)).tokens
        // Three quarters of this context hold the brief summaries, but not the longer ones.
        let model = ScriptedModel(contextSize: (brief + 100) * 4 / 3, wanted: ["sample-frequency-histogram"],
                                  answer: AdvisorAnswer(choices: [choice("sample-frequency-histogram")]))
        #expect(try await advisor.advise(on: request, with: model).choices.map(\.type) == [histogram])
        let prompts = model.prompts.withLock { $0 }
        #expect(prompts.count == 2)
        for type in catalogue.types { #expect(prompts[0].text.contains("\"\(digest.id(type))\":"), "\(type)") }
    }

    /// Invented, repeated and never compared types don't reach the person.
    @Test func onlyTypesOfTheCatalogueAreAdvised() async throws {
        let model = ScriptedModel(contextSize: 32768, wanted: ["sample-frequency-histogram", "treemap"],
                                  answer: AdvisorAnswer(choices: [choice("super-chart"), choice("icicle"), choice(" Treemap "),
                                                                  choice("treemap"), choice("sample-frequency-histogram")]))
        let advice = try await advisor.advise(on: "Anything", with: model)
        #expect(advice.choices.map(\.type.profile) == ["treemap", "sample-frequency-histogram"])

        let inventing = ScriptedModel(contextSize: 32768, wanted: ["treemap"], answer: AdvisorAnswer(choices: [choice("super-chart")]))
        await #expect(throws: AdvisorError.nothingFound) { try await advisor.advise(on: "Anything", with: inventing) }
        let silent = ScriptedModel(contextSize: 32768, wanted: [], answer: AdvisorAnswer(choices: []))
        await #expect(throws: AdvisorError.nothingFound) { try await advisor.advise(on: "Anything", with: silent) }
    }

    @Test func idsLeadBackToTheirType() throws {
        let digest = CatalogueDigest(catalogue)
        #expect(Set(catalogue.types.map(digest.id)).count == catalogue.types.count)
        for type in catalogue.types {
            #expect(digest.type(digest.id(type)) == type)
            #expect(digest.type(type.description) == type)
        }
        for (old, forward) in catalogue.forwards { #expect(digest.type(old.description) == forward.to) }
        #expect(digest.type("super-chart") == nil)
    }

    /// What a model reads is JSON, and every card is whole.
    @Test func theDigestIsJSON() throws {
        let digest = CatalogueDigest(catalogue)
        #expect(try JSON.parse(digest.overview(of: catalogue.types)).objectValue != nil)
        #expect(try JSON.parse(digest.overview(of: digest.topics)).objectValue != nil)
        for topic in digest.topics { #expect(try JSON.parse(digest.overview(of: topic.types)).objectValue != nil, "\(topic.id)") }
        #expect(Set(digest.topics.flatMap(\.types)) == Set(catalogue.types))
        #expect(Set(digest.topics.map(\.id)).count == digest.topics.count)
        for type in catalogue.types {
            let card = try JSON.parse(digest.card(type)).objectValue
            #expect(card?["reading"] != nil && card?["notFor"] != nil, "\(type)")
        }
    }

    /// A catalogue that outgrows two calls on Private Cloud Compute should be noticed here.
    @Test func theOverviewFitsPrivateCloudCompute() {
        let digest = CatalogueDigest(catalogue)
        let request = String(repeating: "x", count: 600)
        let prompt = DiagramAdvisor.chooseTypes(request, digest.overview(of: catalogue.types))
        // The longer summary may outgrow the context; the brief one, which then takes its place, may not.
        let brief = DiagramAdvisor.chooseTypes(request, digest.overview(of: catalogue.types, brief: true))
        #expect(brief.tokens < prompt.tokens && brief.tokens <= 32768 * 3 / 4, "\(brief.tokens) tokens")
        let cards = catalogue.types.map(digest.card).sorted { $0.utf8.count > $1.utf8.count }
        #expect(DiagramAdvisor.compare("x", Array(cards.prefix(DiagramAdvisor.longlist))).tokens <= 32768 * 3 / 4)
        print("overview \(prompt.tokens) tokens, brief \(brief.tokens), topics \(DiagramAdvisor.chooseTopics("x", digest.overview(of: digest.topics)).tokens), largest card \(AdvisorPrompt.tokens(cards[0]))")
    }
}
