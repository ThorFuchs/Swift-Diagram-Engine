import DiagramAdvisor
import DiagramProfiles
import Foundation
import Testing
@testable import DiagramGallery

/// The catalogue page: every type with its card, to search and filter.
@Suite("Catalogue explorer")
@MainActor struct CatalogueExplorerTests {
    let model = GalleryModel()

    @Test func everyTypeIsOnTheCataloguePageWithItsCard() async throws {
        #expect(model.catalogueModels.flatMap(\.types).map(\.id) == model.types.all.map(\.id))
        await model.loadKnowledge()
        let knowledge = try #require(model.knowledge)
        for type in model.types.all {
            let card = try #require(knowledge.card(type), "\(type.id)")
            for link in card.related + card.notFor.compactMap(\.instead) {
                // A newer catalogue can name a type that this version doesn't have yet. Its card leaves that link out.
                #expect(knowledge.catalogue.profile(link) != nil, "\(type.id) leads to \(link)")
            }
            if knowledge.preparation(type)?.by != nil {
                #expect(ProfileCard.line(knowledge.preparation(type)) != nil, "\(type.id)")
            }
        }
    }

    @Test func filtersNarrowTogether() throws {
        let question = try #require(model.types.question("share"))
        model.filter.question = question.id
        #expect(Set(model.catalogueModels.flatMap(\.types).map(\.id)) == Set(question.types.map(\.id)))
        model.filter.model = "trees"
        let trees = model.catalogueModels
        #expect(trees.map(\.id) == ["trees"])
        model.filter.engine = .echarts
        let drawn = model.catalogueModels.flatMap(\.types)
        #expect(!drawn.isEmpty && drawn.allSatisfy { $0.galleryEngines.contains(.echarts) })
        #expect(drawn.count <= trees.flatMap(\.types).count)
        model.filter = CatalogueFilter()
        #expect(model.catalogueModels.flatMap(\.types).count == model.types.all.count)
    }

    /// The words of a card find its type, in any order.
    @Test func searchReadsTheCards() async throws {
        let histogram = "sample-populations/histogram/sample-frequency-histogram"
        await model.loadKnowledge()
        let type = try #require(model.types.type(histogram))
        let card = try #require(model.knowledge?.card(type))
        let answer = try #require(card.answers.first)
        let words = answer.split { !$0.isLetter && !$0.isNumber && $0 != "-" }.reversed().joined(separator: " ")
        #expect(model.types.search(words, knowledge: model.knowledge).contains { $0.id == histogram })
        model.search = words
        #expect(model.catalogueModels.flatMap(\.types).contains { $0.id == histogram })
        #expect(model.types.search("zzz share", knowledge: model.knowledge).isEmpty)
    }

    /// On the catalogue and advisor pages a type opens in place, elsewhere under its family.
    @Test func typesOpenWhereTheyWereChosen() throws {
        let type = try #require(model.types.all.first)
        for page in [SidebarItem.catalogue, .advisor] {
            model.selection = page
            model.open(type)
            #expect(model.selection == page)
            #expect(model.openedType(in: page)?.id == type.id)
            model.select(nil, in: page)
            #expect(model.openedType(in: page) == nil)
        }
        model.selection = .home
        model.open(type)
        #expect(model.selection == .family("\(type.selector.model)/\(type.selector.family)"))
    }

    /// A tile draws in the look it is asked for, whatever the gallery's is.
    @Test func tilesDrawInEveryLook() async throws {
        let type = try #require(model.types.type("keyed-measures/bar/grouped-column"))
        for theme in model.projections.themes {
            for classic in [false, true] {
                let key = TypeDrawingKey(type: type.id, theme: theme, isClassic: classic)
                await model.typeDrawings.load(key, of: type, in: model.projections)
                guard case .drawn(let drawing)? = model.typeDrawings.states[key] else {
                    Issue.record("\(theme), classic \(classic) doesn't draw")
                    continue
                }
                #expect(!drawing.pdf.isEmpty)
            }
        }
    }

    @Test func theLookIsKeptBetweenLaunches() throws {
        let name = "CatalogueExplorerTests"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.removePersistentDomain(forName: name)
        let first = GalleryModel(defaults: defaults)
        #expect(first.theme == nil && !first.isClassic && first.showsCards)
        first.theme = first.projections.themes.last
        first.isClassic = true
        first.showsCards = false
        let second = GalleryModel(defaults: defaults)
        #expect(second.theme == first.theme && second.isClassic && !second.showsCards)
        defaults.set("gone", forKey: "theme")
        #expect(GalleryModel(defaults: defaults).theme == nil)
    }
}

/// Always gives the same answer, or fails.
private struct FixedModel: AdvisorModel {
    let name: String
    let contextSize = 32768
    let result: Result<String, AdvisorError>

    func choose(_ prompt: AdvisorPrompt, count: ClosedRange<Int>) async throws -> [String] { [try result.get()] }
    func recommend(_ prompt: AdvisorPrompt) async throws -> AdvisorAnswer {
        AdvisorAnswer(choices: [.init(id: try result.get(), reason: "It fits.", data: "", caution: "")])
    }
}

@Suite("Advisor desk")
@MainActor struct AdvisorDeskTests {
    let desk = AdvisorDesk()

    @Test func theSecondModelAnswersWhenTheFirstIsUnavailable() async throws {
        let knowledge = try await CatalogueKnowledge.load()
        desk.request = "  Which parts take up most?  "
        desk.ask(knowledge, models: [FixedModel(name: "Cloud", result: .failure(.unavailable("No network."))),
                                     FixedModel(name: "Mac", result: .success("treemap"))])
        #expect(desk.isWorking)
        await desk.finish()
        guard case .answered(let advice) = desk.phase else { return #expect(Bool(false), "\(desk.phase)") }
        #expect(advice.request == "Which parts take up most?")
        #expect(advice.model == "Mac")
        #expect(advice.choices.map(\.type.profile) == ["treemap"])
        #expect(desk.note?.contains("Cloud") == true)
        #expect(desk.history == [advice])
    }

    /// A refusal is an answer; asking another model until one agrees isn't the advisor's job.
    @Test func aRefusalIsShown() async throws {
        let knowledge = try await CatalogueKnowledge.load()
        desk.request = "Anything"
        desk.ask(knowledge, models: [FixedModel(name: "Cloud", result: .failure(.refused)),
                                     FixedModel(name: "Mac", result: .success("treemap"))])
        await desk.finish()
        #expect(desk.phase == .failed(AdvisorDesk.message(AdvisorError.refused)))
        #expect(desk.history.isEmpty)
    }

    @Test func theChosenModelComesFirst() {
        #expect(desk.models { _ in .ready } == [.privateCloudCompute, .onDevice])
        #expect(desk.models { $0 == .onDevice ? .ready : .unavailable("") } == [.onDevice])
        desk.preferred = .onDevice
        #expect(desk.models { _ in .ready } == [.onDevice])
        desk.preferred = .privateCloudCompute
        #expect(desk.models { $0 == .onDevice ? .ready : .unavailable("") }.isEmpty)
    }

    /// Tests aren't signed with Apple's entitlement, and asking without it would end the process.
    @Test func withoutTheEntitlementTheCloudIsNeverAsked() {
        #expect(!AppleModel.privateCloudCompute.status.isReady)
        #expect(AppleModel.privateCloudCompute.advisorModel == nil)
    }

    /// Questions with the types that would be a good answer. Needs Apple Intelligence:
    /// `DIAGRAM_ADVISOR_LIVE=1 swift test --filter AdvisorDeskTests`
    @Test(.enabled(if: ProcessInfo.processInfo.environment["DIAGRAM_ADVISOR_LIVE"] == "1"), .serialized, arguments: [
        ("How are the delivery times of our orders distributed?", ["histogram", "density", "box", "ecdf", "cumulative"]),
        ("Wie hat sich unser Umsatz in den letzten fünf Jahren entwickelt?", ["line", "period-column", "area"]),
        ("Which folders take up the most space on my disk, with their subfolders?", ["treemap", "icicle", "sunburst", "packed"]),
        ("Who reports to whom in our company?", ["tree", "org"]),
        ("Wie viele Kunden wechseln von welchem Tarif in welchen?", ["sankey", "chord", "alluvial", "flow", "matrix"]),
        ("Which tasks overlap in our project plan?", ["gantt", "timeline"]),
        ("Which of our shops sold the most last month?", ["bar", "column", "dot", "lollipop"]),
        ("Is there a connection between advertising spend and sales?", ["scatter", "bubble", "regression", "correlation"]),
        ("Wie hoch ist die Arbeitslosigkeit in den einzelnen Bundesländern?", ["choropleth", "map", "cartogram", "bar"]),
        ("Which steps does a refund go through, and who does each?", ["swimlane", "flowchart", "process", "activity", "sequence"]),
    ])
    func aRealModelFindsAGoodType(_ question: String, _ good: [String]) async throws {
        let model = try #require([AppleModel.privateCloudCompute, .onDevice].lazy.compactMap(\.advisorModel).first)
        let advice = try await DiagramAdvisor(catalogue: CatalogueKnowledge.load().catalogue).advise(on: question, with: model)
        let names = advice.choices.map(\.type.profile)
        print("\(question) → \(names.joined(separator: ", ")) (\(advice.model))")
        #expect(names.contains { name in good.contains { name.contains($0) } }, "\(names)")
    }
}
