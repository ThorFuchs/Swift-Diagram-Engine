// SPDX-License-Identifier: Apache-2.0
import Diagrams
import Foundation
import Testing
@testable import DiagramEngines

/// Gradients and patterns of a document style in the engines that know plain colours only.
@Suite struct DocumentFillsTests {
    static let blue = DiagramColor(hex: "#0088FF")!, green = DiagramColor(hex: "#34C759")!, orange = DiagramColor(hex: "#FF8D28")!
    static let white = DiagramColor(hex: "#FFFFFF")!, ink = DiagramColor(hex: "#1C1C1E")!

    let style: DiagramStyle = {
        var style = DiagramStyle(ink: ink, background: white, accent: blue, palette: [blue, green, orange])
        style.fills = [.gradient(DiagramGradient(colors: [DiagramColor(hex: "#6EE7FF")!, DiagramColor(hex: "#5B2BE0")!])),
                       .pattern(DiagramPattern("stripes.diagonal")), .plain]
        return style
    }()

    func chart(_ source: String, _ language: DiagramLanguage, _ style: DiagramStyle? = nil) -> StyledChart {
        StyledChart(DiagramRequest(language: language, source: source, style: style ?? self.style))
    }

    func fills(_ style: DiagramStyle? = nil) throws -> DocumentFills {
        try #require(DocumentFills(style ?? self.style, appearance: .light, source: "{}", prefix: "a"))
    }

    // MARK: - Stand-ins

    /// Vega-Lite rounds bars by clipping them, which would cut off the outline of the notebook look.
    @Test func drawnBarsOfVegaLiteAreNotRounded() {
        let source = #"{"mark": "bar", "encoding": {"x": {"field": "a"}, "y": {"field": "b", "type": "quantitative"}}}"#
        var style = DiagramStyle()
        style.marks.radius = 4
        #expect(chart(source, .vegaLite, style).request.source.contains("cornerRadius"))
        style.look = .notebook
        #expect(!chart(source, .vegaLite, style).request.source.contains("cornerRadius"))
    }

    @Test func aFilledColourGetsACloseStandIn() throws {
        let fills = try fills()
        #expect(fills.entries.map(\.color) == [Self.blue, Self.green])
        #expect(fills.style.palette[0] != Self.blue && fills.style.palette[1] != Self.green && fills.style.palette[2] == Self.orange)
        #expect(fills.style.accent == fills.style.palette[0])
        for entry in fills.entries {
            for channel in [\DiagramColor.red, \.green, \.blue] {
                #expect(abs(Int(entry.color[keyPath: channel]) - Int(entry.standIn[keyPath: channel])) <= 2)
            }
        }
    }

    @Test func aStandInIsNeverAColourOfTheSource() throws {
        let first = try fills().entries[0].standIn.hex
        let second = try #require(DocumentFills(style, appearance: .light, source: "{\"color\": \"\(first.lowercased())\"}", prefix: nil))
        #expect(second.entries[0].standIn.hex != first)
    }

    @Test func plainAndUnknownFillsChangeNothing() {
        var plain = style
        plain.fills = [.plain, .pattern(DiagramPattern("no.such.tile"))]
        #expect(DocumentFills(plain, appearance: .light, source: "", prefix: nil) == nil)
        plain.fills = []
        let source = #"{"series": [{"type": "bar"}]}"#
        let chart = chart(source, .echarts, plain)
        #expect(chart.fills == nil && !chart.isChanged && chart.request.source == source && chart.request.style == plain)
    }

    // MARK: - Sources

    @Test func coloursThatASourceTakesFromThePaletteAreFilled() throws {
        let vega = chart(##"{"mark": {"type": "bar", "color": "#0088FF"}, "encoding": {"color": {"field": "a", "type": "nominal", "scale": {"range": ["#0088ff", "#34C759"]}}}}"##, .vegaLite)
        let names = try #require(vega.fills).entries.map(\.standIn.hex)
        #expect(vega.request.source.contains("\"color\": \"\(names[0])\""))
        #expect(vega.request.source.contains("[\"\(names[0])\", \"\(names[1])\"]"))
        let echarts = chart(##"{"color": ["#0088FF"], "series": [{"type": "pie", "data": [{"itemStyle": {"color": "#34C759"}}]}]}"##, .echarts)
        #expect(!echarts.request.source.contains("#0088FF") && !echarts.request.source.contains("#34C759"))
    }

    @Test(arguments: [
        (DiagramLanguage.vegaLite, ##"{"mark": "rect", "encoding": {"color": {"field": "a", "type": "quantitative", "scale": {"range": ["#0088FF", "#34C759"]}}}}"##),
        (.echarts, ##"{"visualMap": {"inRange": {"color": ["#0088FF", "#34C759"]}}, "color": ["#0088FF"], "series": [{"type": "heatmap"}]}"##),
        (.g2, ##"{"type": "cell", "data": [{"a": 1}, {"a": 2}], "encode": {"color": "a"}, "scale": {"color": {"range": ["#0088FF", "#34C759"]}}}"##),
        (DiagramLanguage(id: "observable-plot")!, ##"{"style": {"color": "#1C1C1E"}, "color": {"range": ["#0088FF", "#34C759"]}, "data": {"rows": [{"a": 1}]}, "marks": [{"mark": "cell", "data": "rows", "options": {"fill": "a"}}]}"##),
        // The darkest layer of a horizon chart has the highest numbers.
        (DiagramLanguage(id: "observable-plot")!, ##"{"style": {"color": "#1C1C1E", "background": "#FFFFFF"}, "color": {"type": "categorical", "range": ["#0088FF", "#34C759"]}, "marks": [{"mark": "areaY", "options": {"fill": "#AAD7FF"}}, {"mark": "areaY", "options": {"fill": "#55B0FF"}}, {"mark": "areaY", "options": {"fill": "#0088FF"}}]}"##),
        // Layers of a density lie on each other.
        (DiagramLanguage(id: "observable-plot")!, ##"{"style": {"color": "#1C1C1E"}, "color": {"range": ["#0088FF", "#34C759"], "type": "linear"}, "marks": [{"mark": "density", "options": {"fill": "#0088FF"}}]}"##),
    ])
    func coloursOfNumbersStay(language: DiagramLanguage, source: String) {
        #expect(chart(source, language).request.source == source)
    }

    @Test func aMixedListOfColoursStays() {
        let source = ##"{"style": {"color": "#1C1C1E"}, "color": {"type": "categorical", "range": ["#E4E4E4", "#0088FF", "#1B696C"]}, "marks": []}"##
        #expect(chart(source, DiagramLanguage(id: "observable-plot")!).request.source == source)
    }

    @Test func plotTakesTheStyleWhereTheSourceSaysNothing() throws {
        let chart = chart(#"{"marks": [{"mark": "barY", "options": {"y": "v"}}]}"#, DiagramLanguage(id: "observable-plot")!)
        let source = try #require(JSONSerialization.jsonObject(with: Data(chart.request.source.utf8)) as? [String: Any])
        #expect((source["style"] as? [String: Any])?["background"] as? String == "#FFFFFF")
        #expect(((source["color"] as? [String: Any])?["range"] as? [String])?.count == 3)
    }

    @Test func theShapeOfMarksReachesCharts() throws {
        var shaped = style
        shaped.marks = DiagramMarkStyle(radius: 6, gap: 2, lift: 0.3)
        let chart = chart(#"{"series": [{"type": "bar", "stack": "s"}, {"type": "bar", "stack": "s"}, {"type": "bar", "stack": "s"}]}"#, .echarts, shaped)
        let option = try #require(JSONSerialization.jsonObject(with: Data(chart.request.source.utf8)) as? [String: Any])
        let items = try #require(option["series"] as? [[String: Any]]).map { $0["itemStyle"] as? [String: Any] ?? [:] }
        #expect(items.allSatisfy { $0["borderRadius"] as? Double == 6 && $0["borderWidth"] as? Double == 1 })
        // The light gradient lies on the plain category only.
        #expect(items[0]["color"] == nil && items[1]["color"] == nil && items[2]["color"] != nil)
    }

    // MARK: - Drawings

    @Test func areasAreFilledAndLinesTextAndPointsStayPlain() throws {
        let fills = try fills(), one = fills.entries[0].standIn, two = fills.entries[1].standIn
        let rgb = "rgb(\(one.red), \(one.green), \(one.blue))"
        let svg = fills.apply(to: """
            <svg width="9" height="9"><path aria-label="a > b" d="M0,0h90v90h-90Z" fill="\(one.hex.lowercased())"/>\
            <rect width="20" height="20" style="stroke:none;fill:\(rgb)"/>\
            <path d="M5,0A5,5,0,1,1,-5,0A5,5,0,1,1,5,0" fill="\(one.hex)"/>\
            <circle r="3" fill="\(two.hex)"/><path d="M0,0L90,90" fill="none" stroke="\(one.hex)"/>\
            <text fill="\(rgb)">a</text></svg>
            """)
        // The dot is filled as the key of an area; the circle has no area of its category.
        #expect(svg.matches(of: /url\(#a-area-1\)/).count == 3)
        #expect(svg.contains("style=\"stroke:none;fill:url(#a-area-1)\""))
        #expect(svg.contains("<circle r=\"3\" fill=\"#34C759\"/>"))
        #expect(svg.contains("stroke=\"#0088FF\"") && svg.contains("<text fill=\"rgb(0, 136, 255)\">"))
        #expect(svg.contains("<svg width=\"9\" height=\"9\"><defs><linearGradient id=\"a-area-1\" x1=\"0.5\" y1=\"0\" x2=\"0.5\" y2=\"1\">"))
        #expect(!svg.contains("area-2") && !svg.localizedCaseInsensitiveContains(one.hex) && !svg.contains(two.hex))
    }

    @Test func aGroupGivesItsFillToShapesButNotWithText() throws {
        let fills = try fills(), color = fills.entries[1].standIn.hex
        let shapes = fills.apply(to: "<svg><g fill=\"\(color)\"><rect width=\"20\"/><rect width=\"30\"/></g><rect width=\"9\"/></svg>")
        #expect(shapes.contains("<g fill=\"url(#a-area-2)\"><rect width=\"20\"/>") && shapes.contains("<pattern id=\"a-area-2\""))
        let text = fills.apply(to: "<svg><g fill=\"\(color)\"><rect width=\"20\"/><text>a</text></g></svg>")
        #expect(text == "<svg><g fill=\"#34C759\"><rect width=\"20\"/><text>a</text></g></svg>")
    }

    /// A line with points beside columns: its square key and its points have no area.
    @Test func theKeyOfALineStaysPlain() throws {
        let fills = try fills(), color = fills.entries[1].standIn.hex
        let svg = fills.apply(to: "<svg><path d=\"M-5,-5h10v10h-10Z\" fill=\"\(color)\"/><circle r=\"3\" fill=\"\(color)\"/></svg>")
        #expect(svg == "<svg><path d=\"M-5,-5h10v10h-10Z\" fill=\"#34C759\"/><circle r=\"3\" fill=\"#34C759\"/></svg>")
    }

    @Test func aKeyOfPlotIsFilledWithItsArea() throws {
        let fills = try fills(), color = fills.entries[1].standIn.hex
        let key = "<svg width=\"15\" fill=\"\(color)\"><rect width=\"100%\" height=\"100%\"/></svg>"
        let area = "<path d=\"M0,0h90v90h-90Z\" fill=\"\(color)\"/>"
        #expect(fills.apply(to: "<svg>\(key)\(area)</svg>").matches(of: /url\(#a-area-2\)/).count == 2)
        #expect(!fills.apply(to: "<svg>\(key)</svg>").contains("url("))
    }

    /// The projection writes the light gradient of the rounded look into sources, as a gradient or as a white veil.
    @Test func theFillTakesThePlaceOfTheLightGradient() throws {
        let fills = try fills()
        func gradient(_ id: String, _ top: String, _ base: String) -> String {
            "<linearGradient id=\"\(id)\"><stop offset=\"0\" stop-color=\"\(top)\"/><stop offset=\"1\" stop-color=\"\(base)\"/></linearGradient>"
        }
        let path = "d=\"M0,0h90v90h-90Z\"", other = "d=\"M0,0h70v70h-70Z\""
        let svg = fills.apply(to: "<svg><defs>\(gradient("g", "#4DACFF", "#0088FF"))\(gradient("own", "#FF0000", "#0088FF"))"
            + "\(gradient("veil", "rgba(255,255,255,0.3)", "rgba(255,255,255,0)"))</defs>"
            + "<path \(path) fill=\"url(#g)\"/><path \(path) fill=\"url(#veil)\"/>"
            + "<path \(other) fill=\"url(#own)\"/><path \(other) fill=\"url(#veil)\"/></svg>")
        #expect(svg.contains("<path \(path) fill=\"url(#a-area-1)\"/><path \(path) fill=\"none\"/>"))
        #expect(svg.contains("<path \(other) fill=\"url(#own)\"/><path \(other) fill=\"url(#veil)\"/>"))
    }

    // MARK: - Graphs

    @Test func nodesAndGroupsTakeTheFillOfTheirPart() throws {
        var node = DiagramPartStyle(), group = DiagramPartStyle()
        node.fill = DiagramColor(hex: "#CFE8FF")
        node.fillStyle = .gradient(DiagramGradient(colors: [Self.white, DiagramColor(hex: "#9CD0FF")!]))
        group.fill = DiagramColor(hex: "#F2F2F7")
        group.fillStyle = .pattern(DiagramPattern("stripes.diagonal", background: Self.white))
        var style = style
        style.parts = [.node: node, .group: group]
        func request() -> DiagramRequest { DiagramRequest(language: .graphviz, source: "digraph { a }", style: style) }
        let fills = try #require(DocumentFills(parts: request()))
        // Charts keep the palette, graphs the parts.
        #expect(fills.style.palette == style.palette && fills.entries.count == 2)
        let color = try #require(fills.style.parts[.node]?.fill)
        #expect(try #require(fills.style.graphvizInjection(for: "digraph { a }")).text.contains("fillcolor=\"\(color.hex)\""))
        #expect(fills.apply(to: "<svg><ellipse rx=\"27\" fill=\"\(color.hex.lowercased())\"/></svg>").contains("fill=\"url(#fill-area-1)\""))

        // Words that would be harder to read keep the plain colour.
        style.parts[.node]?.fillStyle = .gradient(DiagramGradient(colors: [Self.white, Self.ink]))
        style.parts[.group]?.fillStyle = nil
        #expect(DocumentFills(parts: request()) == nil)
    }
}
