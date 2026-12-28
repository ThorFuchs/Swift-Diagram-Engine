// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Diagrams
import Foundation
import Testing
@testable import DiagramProjection

private let shared = Result { try Projector.bundled() }

/// The rounded look: its choice, and what it writes into the sources of the chart engines.
@Suite struct MarkShapingTests {
    let projector: Projector
    let rounded: StyleRoles
    let classic: StyleRoles

    init() throws {
        projector = try shared.get()
        rounded = try projector.roles(theme: ["theme": "editorial"])
        classic = try projector.roles(theme: ["theme": "editorial", Projector.profileKey: "diagram-v1"])
    }

    func shaped(_ source: String, _ language: DiagramLanguage) throws -> JSONValue {
        try JSONValue(json: MarkShaping.source(source, language: language, roles: rounded) ?? source)
    }

    // MARK: - The choice

    @Test func theRoundedLookIsTheDefaultAndTheClassicOneStays() throws {
        #expect(projector.profile == .rounded)
        #expect(rounded.profile == "diagram-rounded-v1" && classic.profile == "diagram-v1")
        #expect(rounded.markRadius > 0 && rounded.markGap > 0 && rounded.markGradient > 0 && rounded.nodeFill != nil)
        #expect(classic.markRadius == 0 && classic.markGap == 0 && classic.markGradient == 0 && classic.nodeFill == nil)
        #expect(classic == (try Projector.bundled(profile: .v1).roles(theme: ["theme": "editorial"])))
        #expect(throws: ProjectionError.unknownProfile("round")) { try projector.roles(theme: [Projector.profileKey: "round"]) }
    }

    @Test func theClassicLookLeavesSourcesAlone() {
        let source = #"{"series": [{"type": "bar", "stack": "a", "data": [1]}]}"#
        #expect(MarkShaping.source(source, language: .echarts, roles: classic) == nil)
        #expect(MarkShaping.source("graph TD; A-->B", language: .mermaid, roles: rounded) == nil)
        #expect(MarkShaping.source("[1]", language: .echarts, roles: rounded) == nil)
        #expect(MarkShaping.source("{", language: .echarts, roles: rounded) == nil)
    }

    @Test func rolesStoredBeforeTheShapeStillDecode() throws {
        var stored = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(rounded)) as? [String: Any])
        for key in ["markRadius", "markGap", "markGradient", "nodeRadius", "nodeBorderWidth", "nodeFill", "profile"] { stored[key] = nil }
        let roles = try JSONDecoder().decode(StyleRoles.self, from: JSONSerialization.data(withJSONObject: stored))
        #expect(roles.markRadius == 0 && roles.nodeRadius == nil && roles.palette == rounded.palette)
        #expect(try JSONDecoder().decode(StyleRoles.self, from: JSONEncoder().encode(rounded)) == rounded)
    }

    // MARK: - ECharts

    @Test func echartsSeparatesOnlyWhatTouches() throws {
        let option = try shaped(#"{"series": [{"type": "bar", "stack": "a", "data": [1]}, {"type": "bar", "data": [2]}, {"type": "line", "data": [3]}]}"#, .echarts)
        let series = try #require(option["series"]?.arrayValue)
        #expect(series[0]["itemStyle"]?["borderRadius"] == .number(8))
        #expect(series[0]["itemStyle"]?["borderWidth"] == .number(1.25))
        #expect(series[0]["itemStyle"]?["color"]?["type"] == .string("linear"))
        #expect(series[1]["itemStyle"]?["borderWidth"] == nil)
        #expect(series[2]["itemStyle"] == nil)
    }

    @Test func echartsKeepsWhatTheSourceSaysAndColoursThatMeanNumbers() throws {
        let own = try shaped(#"{"series": [{"type": "bar", "itemStyle": {"borderRadius": 0, "color": "transparent"}}]}"#, .echarts)
        #expect(own["series"]?.arrayValue?[0]["itemStyle"] == .object(["borderRadius": .number(0), "color": .string("transparent")]))
        let mapped = try shaped(##"{"visualMap": {"min": 0}, "series": [{"type": "heatmap", "data": []}, {"type": "bar", "itemStyle": {"color": "#112233"}}]}"##, .echarts)
        let series = try #require(mapped["series"]?.arrayValue)
        #expect(series[0]["itemStyle"]?["color"] == nil && series[0]["itemStyle"]?["borderWidth"] == .number(2.5))
        #expect(series[1]["itemStyle"]?["color"] == .string("#112233"))
    }

    // MARK: - Vega-Lite

    @Test func vegaLiteFadesColouredBarsAndNeverQuantities() throws {
        let stack = try shaped(#"{"mark": "bar", "encoding": {"x": {"field": "a"}, "y": {"field": "b"}, "color": {"field": "c", "type": "nominal"}}}"#, .vegaLite)
        let layers = try #require(stack["layer"]?.arrayValue)
        #expect(layers.count == 2 && stack["mark"] == nil)
        #expect(layers[0]["mark"]?["cornerRadius"] == .number(8) && layers[0]["mark"]?["strokeWidth"] == .number(2.5))
        #expect(layers[1]["encoding"]?["detail"]?["field"] == .string("c"))
        let quantity = try shaped(#"{"mark": "rect", "encoding": {"color": {"field": "v", "type": "quantitative"}}}"#, .vegaLite)
        #expect(quantity["layer"] == nil && quantity["mark"]?["fill"] == nil && quantity["mark"]?["cornerRadius"] == .number(8))
        let grouped = try shaped(#"{"mark": "bar", "encoding": {"x": {"field": "a"}, "xOffset": {"field": "c", "scale": {"paddingInner": 0.1}}, "color": {"field": "c", "type": "nominal"}}}"#, .vegaLite)
        #expect(grouped["layer"]?.arrayValue?[0]["mark"]?["stroke"] == nil)
    }

    /// Core Graphics paints transparent white over sectors, so their gradients are opaque, or left out.
    @Test func vegaLiteSectorsGetNoTransparentGradient() throws {
        func ring(_ scale: String) throws -> JSONValue {
            try shaped("""
                {"mark": {"type": "arc", "innerRadius": 40}, "encoding": {"theta": {"field": "v"}, "color": {"field": "c", "type": "nominal"\(scale)}}}
                """, .vegaLite)
        }
        let listed = try ring(##", "scale": {"domain": ["A \"b\"", "C", "D"], "range": ["#000000", "red"]}"##)
        let layers = try #require(listed["layer"]?.arrayValue)
        #expect(layers.count == 2 && layers[1]["mark"]?["fill"] == nil && layers[1]["encoding"]?["color"] == .null)
        #expect(layers[1]["mark"]?["innerRadius"] == .number(40) && layers[1]["mark"]?["stroke"] == layers[0]["mark"]?["stroke"])
        // The second colour is no hex text, so its category stays as it is. The third takes the first colour again.
        let fill = try #require(layers[1]["encoding"]?["fill"]), conditions = try #require(fill["condition"]?.arrayValue)
        #expect(fill["value"] == .string("transparent") && conditions.count == 2)
        #expect(conditions[0]["test"] == .object(["field": .string("c"), "equal": .string("A \"b\"")]))
        #expect(conditions[1]["test"]?["equal"] == .string("D"))
        let stops = try #require(conditions[0]["value"]?["stops"]?.arrayValue)
        #expect(stops[0]["color"]?.stringValue?.hasPrefix("#") == true && stops[0]["color"] != stops[1]["color"])
        #expect(stops[1]["color"] == .string("#000000"))

        let open = try ring("")
        #expect(open["layer"] == nil && open["mark"]?["fill"] == nil && open["mark"]?["cornerRadius"] == .number(8))
    }

    /// Vega-Lite clips a rounded bar by its stack, and a bar from one value to another has none.
    @Test func vegaLiteIntervalsAreNotStacked() throws {
        let histogram = try shaped(#"{"mark": "bar", "encoding": {"x": {"field": "lower"}, "x2": {"field": "upper"}, "y": {"field": "count"}}}"#, .vegaLite)
        #expect(histogram["encoding"]?["y"]?["stack"] == .null)
        #expect(histogram["mark"]?["fill"]?["gradient"] == .string("linear"))
    }

    @Test func vegaLiteConfigWins() throws {
        let spec = try shaped(##"{"config": {"bar": {"cornerRadius": 0, "fill": "#112233"}}, "mark": "bar", "encoding": {"x": {"field": "a"}}}"##, .vegaLite)
        #expect(spec["mark"] == .string("bar"))
    }

    // MARK: - G2 and Observable Plot

    @Test func g2SeparatesStacksAndLeavesLinesPlain() throws {
        let bars = try shaped(#"{"type": "interval", "transform": [{"type": "stackY"}]}"#, .g2)
        #expect(bars["style"]?["radius"] == .number(8) && bars["style"]?["insetTop"] == .number(1.25))
        #expect(bars["theme"]?["category10"]?.arrayValue?.first?.stringValue?.hasPrefix("linear-gradient") == true)
        let mixed = try shaped(#"{"type": "view", "children": [{"type": "interval"}, {"type": "line"}]}"#, .g2)
        #expect(mixed["theme"] == nil && mixed["children"]?.arrayValue?[1]["style"] == nil)
    }

    @Test func plotTakesCornersAndGaps() throws {
        let spec = try shaped(#"{"data": {"rows": [{"a": 1, "b": 2, "c": "x"}]}, "marks": [{"mark": "barY", "data": "rows", "options": {"x": "a", "y": "b", "fill": "c"}}, {"mark": "barY", "data": "rows", "options": {"x": "a", "y": "b", "fill": "steelblue", "r": 2}}]}"#, ThemedSource.observablePlot)
        let marks = try #require(spec["marks"]?.arrayValue)
        #expect(marks[0]["options"]?["r"] == .number(8) && marks[0]["options"]?["insetTop"] == .number(1.25))
        #expect(marks[1]["options"]?["r"] == .number(2) && marks[1]["options"]?["insetTop"] == nil)
    }

    // MARK: - Graphs and native charts

    @Test func onlyNativeGraphsLoseTheBorderOfNodes() throws {
        let mermaid = try projector.themedRequest(DiagramRequest(language: .mermaid, source: "graph TD; A-->B"), theme: ["theme": "editorial"])
        let node = try #require(mermaid.style?.parts[.node])
        #expect(node.lineWidth == 0.75 && node.lineColor != nil && node.radius == 10.5)
        #expect(mermaid.style?.parts[.edge]?.lineColor != nil)
        let graph = try projector.themedRequest(DiagramRequest(language: ThemedSource.graph, source: "{}"), theme: ["theme": "editorial"])
        #expect(graph.style?.parts[.node]?.lineWidth == 0)
        let old = try projector.themedRequest(mermaid, theme: ["theme": "editorial", "profile": "diagram-v1"])
        #expect(old.style?.parts.isEmpty == true)
    }

    @Test func nativeChartsTakeTheProfileByName() throws {
        let request = DiagramRequest(language: ThemedSource.swiftCharts, source: #"{"type": "x"}"#)
        let themed = try JSONValue(json: projector.themedRequest(request, theme: ["theme": "midnight", "profile": "diagram-v1"]).source)
        #expect(themed["theme"] == .string("midnight") && themed["profile"] == .string("diagram-v1"))
        let own = DiagramRequest(language: ThemedSource.swiftCharts, source: #"{"type": "x", "profile": "diagram-v1"}"#)
        #expect(try JSONValue(json: projector.themedRequest(own, theme: ["theme": "midnight"]).source)["profile"] == .string("diagram-v1"))
    }

    // MARK: - Editing the text

    @Test func editsKeepEveryOtherCharacter() throws {
        let source = "{\n  \"a\": 1.50, \"é\\n\": {},\n  \"list\": [ {\"k\": \"}\\\"\"} ]\n}"
        var edit = try #require(JSONTextEdit(source))
        edit.add("a", 2, to: edit.root)
        edit.merge(["x": 1], into: try #require(edit.root["é\n"]))
        edit.replace(try #require(edit.root["list"]?.elements?.first?["k"]), with: "v")
        #expect(edit.result == "{\n  \"a\": 1.50, \"é\\n\": {\"x\": 1},\n  \"list\": [ {\"k\": \"v\"} ]\n}")
        #expect(JSONTextEdit(source)?.result == nil)
    }
}
