// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Testing
@testable import DiagramProjection

/// Cards, boards and freeform compositions as requests for Swift-Composition-Graphics.
@Suite struct CompositionRecipeTests {
    let projector: Projector

    init() throws {
        projector = try .bundled()
    }

    private func compose(_ id: String, data: String? = nil, context: String? = nil, parameters: String = "{}", theme: String = "editorial") async throws -> (Projection, JSONValue) {
        let specimen = try #require(projector.catalog.specimen(id))
        let input = ProjectionInput(selector: specimen.selector, data: try data.map { try JSONValue(json: $0) } ?? specimen.example.data,
                                    context: try context.map { try JSONValue(json: $0) } ?? specimen.example.context,
                                    parameters: try JSONValue(json: parameters), theme: ["theme": theme])
        let projection = try await projector.project(input, engine: "composition-graphics")
        return (projection, try JSONValue(json: projection.request.source))
    }

    @Test(arguments: RecipeBookTests.nativeRecipes["composition-graphics"]!)
    func aCardIsTheSameRequestInEveryTheme(id: String) async throws {
        let (light, document) = try await compose(id, parameters: #"{"width":333}"#)
        let (dark, _) = try await compose(id, parameters: #"{"width":333}"#, theme: "midnight")
        #expect(light.request.source == dark.request.source)
        #expect(light.request.appearance == .light && dark.request.appearance == .dark)
        #expect(light.coverage == .checked)
        #expect(light.request.language.id == "composition")
        #expect(document["profile"]?.stringValue == id)
        #expect(document["frame"]?["width"]?.numberValue == 333)
    }

    @Test(arguments: RecipeBookTests.nativeRecipes["composition-graphics"]!)
    func everyChoiceReachesTheRequest(id: String) async throws {
        let schemas = projector.catalog.specimen(id)?.parameters.schema["properties"]?.objectValue ?? [:]
        // The example explains a trend, which has no large number to format.
        for (name, schema) in schemas where name != "width" && !(id == "composition.explanatory-figure" && name == "numberFormat") {
            guard schema["enum"] != nil || schema["type"]?.stringValue == "boolean" else { continue }
            var drawn: Set<String> = []
            let choices = schema["enum"]?.arrayValue ?? [.bool(true), .bool(false)]
            for choice in choices {
                drawn.insert(try await compose(id, parameters: "{\"\(name)\":\(try JSONFilter.encode(Projector.liquid(choice)))}").0.request.source)
            }
            #expect(drawn.count == choices.count, "\(id) \(name)")
        }
    }

    @Test func eachRowBecomesACardOfItsKind() async throws {
        let data = #"""
        [{"card":"metric","title":"A \"b\"","value":0.5,"unit":"m"},{"card":"trend","title":"T","points":[{"label":"x","value":1},{"label":"y","value":-2}]},
         {"card":"status","title":"S","status":"error","text":"Down"},{"card":"note","title":"N","text":"Line {{ 1 }}\nnext"}]
        """#
        let cards = try await compose("composition.card-collection", data: data).1["input"]?["cards"]?.arrayValue ?? []
        let requests = cards.compactMap { $0["content"]?["request"] }
        #expect(requests.compactMap { $0["profile"]?.stringValue } == ["composition.scalar-card", "composition.trend-card", "composition.status-card", "composition.definition-card"])
        #expect(requests.first?["input"] == (try JSONValue(json: #"{"title":"A \"b\"","value":0.5,"unit":"m"}"#)))
        #expect(requests.last?["input"]?["definition"]?.stringValue == "Line {{ 1 }}\nnext")
        #expect(Set(cards.compactMap { $0["id"]?.stringValue }).count == 4)
    }

    /// One card stands in its panel by itself; several stand below each other.
    @Test func aPanelHoldsOneCardOrAColumnOfCards() async throws {
        let note = #""card":"note","title":"N","text":"t""#
        let input = try await compose("composition.side-by-side", data: "[{\"panel\":\"a\",\(note)},{\"panel\":\"b\",\(note)},{\"panel\":\"b\",\(note)}]").1["input"]
        #expect(input?["left"]?["content"]?["request"]?["profile"]?.stringValue == "composition.definition-card")
        #expect(input?["right"]?["content"]?["request"]?["profile"]?.stringValue == "composition.card-collection")
        #expect(input?["right"]?["content"]?["request"]?["input"]?["cards"]?.arrayValue?.count == 2)
    }

    @Test func aFactKeepsItsKindOfValue() async throws {
        let fields = try await compose("composition.key-value-card", data: #"[{"label":"a","value":"1"},{"label":"b","value":1},{"label":"c","value":false},{"label":"d","value":null}]"#).1["input"]?["fields"]?.arrayValue ?? []
        #expect(fields.map { $0["value"] } == [.string("1"), .number(1), .bool(false), .null])
    }

    @Test func aTreeOfRowsBecomesNestedParts() async throws {
        let data = #"""
        [{"node":"g","kind":"grid","columns":2},{"node":"a","parent":"g","kind":"column","length":4},{"node":"b","parent":"g","kind":"text","text":"B","heading":true},
         {"node":"c","parent":"a","kind":"spacer","length":8},{"node":"d","parent":"a","kind":"ellipse","width":10,"height":20}]
        """#
        let input = try await compose("composition.freeform", data: data).1["input"]
        #expect(input == (try JSONValue(json: #"""
        {"kind":"grid","columns":2,"children":[{"kind":"column","gap":4,"children":[{"kind":"spacer","size":8},{"kind":"ellipse","width":10,"height":20}]},{"kind":"text","value":"B","role":"heading"}]}
        """#)))
        #expect(try await compose("composition.freeform", data: #"[{"node":"t","kind":"text","text":"T"}]"#).1["input"] == JSONValue(json: #"{"kind":"text","value":"T"}"#))
    }
}
