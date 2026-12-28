// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Diagrams
import Foundation
import Testing
@testable import DiagramProjection

private let shared = Result { try Projector.bundled() }

/// Diagrams inside a message figure.
@Suite struct NestedProjectionTests {
    let projector: Projector
    let figure: Specimen

    init() throws {
        projector = try shared.get()
        figure = try #require(projector.catalog.specimen("composition.message-figure"))
    }

    private func project(_ data: JSONValue, parameters: String = "{}", with projector: Projector? = nil) async throws -> Projection {
        try await (projector ?? self.projector).project(ProjectionInput(selector: figure.selector, data: data, context: JSONValue(json: #"{"message": "a \"b\" {{ x }}"}"#),
                                                                        parameters: JSONValue(json: parameters)), engine: "composition-graphics")
    }
    private func diagram(_ id: String, parameters: JSONValue? = nil) throws -> JSONValue {
        let own = try #require(projector.catalog.specimen(id))
        return .object(["part": .string("diagram"), "text": .string("What it shows"), "diagram": .object([
            "type": .string(own.selector.description), "data": own.example.data, "context": own.example.context ?? .object([:]), "parameters": parameters ?? own.example.parameters ?? .object([:])])])
    }

    /// The diagram with an icon at its first point.
    private func withIcon(_ name: String, _ part: JSONValue) -> JSONValue {
        guard var row = part.objectValue, var own = row["diagram"]?.objectValue, var data = own["data"]?.arrayValue, var first = data.first?.objectValue else { return part }
        first["icon"] = .string(name)
        data[0] = .object(first)
        own["data"] = .array(data)
        row["diagram"] = .object(own)
        return .object(row)
    }

    @Test func theExampleBringsItsChartAlong() async throws {
        let projection = try await projector.project(DiagramDocument(example: figure), engine: "composition-graphics")
        let parts = try #require(try NestedDiagrams.parts(of: projection.request.source))
        let chart = try #require(parts.diagrams.first)
        #expect(parts.diagrams.count == 1 && chart.id == "diagram-1" && chart.request.language.id == "swift-charts")
        #expect(chart.request.chartSize == DiagramSize(width: 414, height: 233) && chart.request.style == projection.request.style)
        let document = try JSONValue(json: parts.document)
        #expect(document["diagrams"] == nil && document["frame"]?["width"]?.numberValue == 680)
        #expect(try document["figure"]?["items"] == JSONValue(json: #"""
        [{"kind": "diagram", "asset": "diagram-1", "alt": "Loans per day: 410 on Monday, rising to 731 on Saturday", "title": "Loans per day"},
         {"kind": "number", "value": "731", "text": "loans on Saturday, 30 percent more than on Friday"},
         {"kind": "point", "text": "They come when both parents are free", "title": "Families"},
         {"kind": "quote", "text": "On Saturday I need two more hands.", "by": "Head of the lending desk"}]
        """#))
        // Equal documents make equal requests, or a cache would never help.
        #expect(try await projector.project(DiagramDocument(example: figure), engine: "composition-graphics").request == projection.request)
    }

    @Test func whatADiagramLeavesOutHasItsPlaceInTheFigure() async throws {
        let map = try await project(.array([diagram("proportional-symbol-map", parameters: JSONValue(json: #"{"symbolOpacity": 0.5}"#))]))
        #expect(Set(map.leftOut.map(\.path)) == ["data[0].diagram.context.outlines", "data[0].diagram.parameters.symbolOpacity"])
        // The sections of a timeline are drawn.
        #expect(try await project(.array([diagram("ordered-event-timeline")])).leftOut.isEmpty)
        var flow = try #require(try diagram("control-flow").objectValue), own = try #require(flow["diagram"]?.objectValue)
        var context = try #require(own["context"]?.objectValue)
        context["groups"] = try JSONValue(json: #"[{"group": "a", "label": "Checks"}]"#)
        own["context"] = .object(context)
        flow["diagram"] = .object(own)
        let grouped = JSONValue.array([.object(flow)])
        await #expect { _ = try await project(grouped) } throws: { error in
            guard case ProjectionError.optionsNotDrawn(let found) = error else { return false }
            return found.map(\.path) == ["data[0].diagram.context.groups"]
        }
        // The size that the figure gives a graph isn't a wish of the caller.
        #expect(try await project(.array([diagram("tidy-tree", parameters: .object([:]))])).leftOut.isEmpty)
        // An icon that the renderer doesn't know.
        let points = try diagram("equal-points")
        let pictured = withIcon("no-such-sign", points)
        #expect(try await project(.array([pictured])).openQuestions.map(\.path) == ["data[0].diagram.data[0].icon"])
    }

    @Test func aCompositionInAFigureWrapsAtItsWidth() async throws {
        let data = JSONValue.array([try diagram("shifts"), try diagram("strategy-house")])
        let parts = try #require(try NestedDiagrams.parts(of: await project(data).request.source))
        #expect(try JSONValue(json: parts.document)["figure"]?["message"]?.stringValue == #"a "b" {{ x }}"#)
        for (_, request) in parts.diagrams {
            let frame = try JSONValue(json: request.source)["frame"]
            #expect(request.language.id == "composition" && frame?["width"]?.numberValue == 314 && frame?["padding"]?.numberValue == 0)
        }
        // The border of a card runs around its margin.
        let card = try #require(try NestedDiagrams.parts(of: await project(.array([diagram("composition.scalar-card")])).request.source)).diagrams[0].request
        #expect(try JSONValue(json: card.source)["frame"]?["padding"]?.numberValue ?? 0 > 0)
    }

    @Test func threeSideBySideAreDrawnWiderThanShown() async throws {
        #expect(Projector.nestedWidths(count: 3, hasWords: false, arrangement: nil, isFirstLarger: false) == Array(repeating: 608.0 / 3, count: 3))
        #expect(Projector.drawnWidth(608.0 / 3) == 280 && Projector.drawnWidth(300.7) == 300)
        // Tables and cards take whole points only.
        let parts = try #require(try NestedDiagrams.parts(of: await project(.array([JSONValue](repeating: diagram("typed-data-table"), count: 3))).request.source))
        #expect(try parts.diagrams.map { try JSONValue(json: $0.request.source)["frame"]?["width"]?.numberValue } == [280, 280, 280])
    }

    @Test func aSizeThatSomebodyChoseStays() throws {
        let schema = try #require(projector.catalog.specimen("vertical-category-column")).parameters.schema
        #expect(Projector.sized(nil, schema: schema, width: 414).parameters == .object(["width": .number(414), "height": .number(233)]))
        #expect(Projector.sized(nil, schema: schema, width: 200).height == 200)
        let own = JSONValue.object(["width": .number(500)])
        #expect(Projector.sized(own, schema: schema, width: 414).parameters == own)
        #expect(Projector.sized(nil, schema: .object([:]), width: 414).parameters == nil)
    }

    @Test func theHostChoosesTheEngines() async throws {
        let data = JSONValue.array([try diagram("vertical-category-column")])
        var other = projector
        other.nestedEngines = ["mermaid", "echarts"]
        #expect(try NestedDiagrams.parts(of: await project(data, with: other).request.source)?.diagrams.first?.request.language.id == "echarts")
        other.nestedEngines = ["mermaid"]
        await #expect(throws: ProjectionError.noRecipe(specimen: "vertical-category-column", engine: "mermaid")) { try await project(data, with: other) }
    }

    /// Every type has an engine for a figure, and its request survives the way through the source.
    @Test func everyTypeCanStandInAFigure() async throws {
        for specimen in projector.catalog.specimens where specimen.selector.model != "accounting" && specimen.id != figure.id && projector.nestedEngines.contains(where: { projector.recipes.recipe(specimen: specimen.id, engine: $0) != nil }) {
            let data = JSONValue.array([try diagram(specimen.id)])
            do {
                let parts = try NestedDiagrams.parts(of: await project(data).request.source)
                #expect(parts?.diagrams.count == 1, "\(specimen.id)")
            } catch {
                Issue.record("\(specimen.id): \(error)")
            }
        }
    }
}
