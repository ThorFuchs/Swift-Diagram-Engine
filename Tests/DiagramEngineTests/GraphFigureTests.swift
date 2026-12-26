// SPDX-License-Identifier: Apache-2.0
#if canImport(GraphGraphicsCore)
import DiagramCatalog
@testable import DiagramEngines
import DiagramProjection
import DiagramRuntime
import Diagrams
import Foundation
import GraphGraphicsCore
import Testing
#if canImport(GraphGraphicsPDF) && canImport(CoreText)
import PDFKit
#endif

private let projectorResult = Result { try Projector.bundled() }

/// The twelve types whose rows have a layout of their own. The expected numbers are worked out by hand.
@MainActor
@Suite(.serialized)
struct GraphFigureTests {
    nonisolated static let types = ["bipartite-network", "bundled-network", "causal-loop", "concept-map", "neural-network", "ring-network", "valued-network",
                                    "data-lineage", "bow-tie", "fault-tree", "decision-tree", "family-tree"]
    let projector: Projector

    init() throws { projector = try projectorResult.get() }

    static func graph(_ source: String, style: DiagramStyle? = nil) throws -> GraphGraphicsSource {
        try GraphGraphicsSource(DiagramRequest(language: .graph, source: source, style: style))
    }

    /// Fixed letter sizes, so that the placement is the same on every platform.
    static func text(_ text: String) -> MeasuredLabel { MeasuredLabel(text, width: Double(max(1, text.count)) * 6.5, height: 15) }

    static func scene(_ source: GraphGraphicsSource) throws -> GraphScene {
        try source.scene(measure: { try MeasuredNode(id: $0, label: $1, width: Double($1.count) * 8 + 16, height: 28) }, measureText: text)
    }

    static func scene(_ type: String, _ data: String, context: String? = nil, parameters: String = "{}", style: DiagramStyle? = nil) throws -> GraphScene {
        try scene(graph(source(type, data, context: context, parameters: parameters), style: style))
    }

    static func source(_ type: String, _ data: String, context: String? = nil, parameters: String = "{}") -> String {
        #"{"selector": "\#(type)", "data": \#(data)\#(context.map { ", \"context\": \($0)" } ?? ""), "parameters": \#(parameters)}"#
    }

    func node(_ id: String, _ scene: GraphScene) throws -> GraphScene.Node { try #require(scene.nodes.first { $0.id.rawValue == id }, "\(id)") }

    // MARK: - The catalogue's examples

    /// How many nodes and links each example has, counted in its rows.
    nonisolated static let counts: [String: (nodes: Int, links: Int)] = [
        "bipartite-network": (9, 8), "bundled-network": (9, 10), "causal-loop": (4 + 2, 6), "concept-map": (6, 7), "neural-network": (17, 24 + 30 + 10),
        "ring-network": (8, 8), "valued-network": (6, 7), "data-lineage": (10, 5), "bow-tie": (1 + 1 + 4 + 6, 11), "fault-tree": (5 + 2, 4 + 2),
        "decision-tree": (5, 4), "family-tree": (9 + 3, 3 * 2 + 5),
    ]

    @Test(arguments: types, [DiagramAppearance.light, .dark])
    func placesTheCatalogueExample(id: String, appearance: DiagramAppearance) async throws {
        let specimen = try #require(projector.catalog.specimen(id))
        var request = try await projector.project(DiagramDocument(example: specimen, style: ["theme": appearance == .dark ? "midnight" : "editorial"]), engine: "graph-graphics").request
        request.appearance = appearance
        let source = try GraphGraphicsSource(request), scene = try Self.scene(source)
        #expect(scene.nodes.count == Self.counts[id]?.nodes && scene.edges.count == Self.counts[id]?.links, "\(scene.nodes.count) \(scene.edges.count)")
        #expect(scene.diagnostics.isEmpty, "\(scene.diagnostics)")
        #expect(try Self.scene(source) == scene, "the same drawing every time")
        let svg = SVGExporter(style: source.style(for: request)).svg(scene)
        if let folder = ProcessInfo.processInfo.environment["GRAPH_EVIDENCE"] { try svg.write(toFile: "\(folder)/\(id)-\(appearance).svg", atomically: true, encoding: .utf8) }
        for word in Self.words(source) { #expect(svg.contains(">\(word)</text>"), "\(word)") }
        if id != "neural-network" { #expect(svg.lowercased().contains(String(try #require(request.style?.ink).hex.prefix(7)).lowercased()), "the document's ink") }
    }

    /// Every word of the labels. A long label has several lines.
    nonisolated static func words(_ source: GraphGraphicsSource) -> [String] {
        (source.nodes.flatMap { [$0.label, $0.detail ?? ""] } + source.links.map(\.label)).filter { !$0.isEmpty && !$0.contains(" ") }
    }

    #if canImport(GraphGraphicsPDF) && canImport(CoreText)
    @Test(arguments: types, [DiagramAppearance.light, .dark])
    func drawsTheCatalogueExample(id: String, appearance: DiagramAppearance) async throws {
        let specimen = try #require(projector.catalog.specimen(id))
        var request = try await projector.project(DiagramDocument(example: specimen, style: ["theme": appearance == .dark ? "midnight" : "editorial"]), engine: "graph-graphics").request
        request.appearance = appearance
        let artwork = try await DiagramRuntime.standard().render(request)
        let page = try #require(PDFDocument(data: artwork.pdf)?.page(at: 0))
        for word in try Self.words(GraphGraphicsSource(request)) {
            // A lone sign can come back from the PDF as another character.
            #expect((word.count == 1 || page.string?.contains(word) == true) && artwork.svg?.contains(word) == true, "\(word)")
        }
        #expect(abs(page.bounds(for: .mediaBox).width - artwork.width) < 1)
        if let folder = ProcessInfo.processInfo.environment["GRAPH_EVIDENCE"] { try artwork.pdf.write(to: URL(filePath: "\(folder)/\(id)-\(appearance).pdf")) }
        Evidence.record("native \(id) \(appearance)", artwork)
    }
    #endif

    // MARK: - Networks

    @Test func aNameOnBothSidesIsTwoThings() throws {
        let rows = #"[{"left": "Ana", "right": "Ana", "weight": 2}, {"left": "Ana", "right": "Ben", "weight": 8}, {"left": "Cem", "right": "Ben"}]"#
        let scene = try Self.scene("graphs/network/bipartite-network", rows, context: #"{"titles": {"left": "People", "right": "Mentors"}}"#)
        #expect(Set(scene.nodes.map(\.id.rawValue)) == ["left Ana", "left Cem", "right Ana", "right Ben"])
        // Four times the weight is four times the width. A link without a weight doesn't look like a small one.
        let widths = scene.edges.map { $0.line?.width ?? 0 }
        #expect(abs(widths[1] / widths[0] - 4) < 1e-9 && scene.edges[2].line?.pattern == .dashed)
        #expect(scene.groups.map { $0.label?.text } == ["People", "Mentors"])
        for node in scene.nodes {
            let band = try #require(scene.groups.first { $0.id == node.value.group })
            #expect(node.id.rawValue.hasPrefix(band.id.rawValue) && band.frame.intersects(node.frame) && band.label?.frame.intersects(node.frame) == false)
        }
        #expect(try Self.scene("graphs/network/bipartite-network", rows).groups.isEmpty)
    }

    @Test func groupsInsideAGroupShareItsColor() throws {
        let scene = try Self.scene("graphs/network/bundled-network", #"[{"source": "a", "target": "c"}, {"source": "c", "target": "a"}, {"source": "b", "target": "d"}]"#, context: #"""
            {"nodes": [{"node": "a", "group": "A1"}, {"node": "b", "group": "A2"}, {"node": "c", "group": "B"}, {"node": "d", "group": "B", "label": "Dé"}],
             "groups": [{"group": "A1", "parent": "A"}, {"group": "A2", "parent": "A"}]}
            """#)
        let color = Dictionary(uniqueKeysWithValues: scene.groups.map { ($0.id.rawValue, $0.color) })
        #expect(Set(color.keys) == ["A", "A1", "A2", "B"] && scene.groups.first { $0.id.rawValue == "A1" }?.parent?.rawValue == "A")
        #expect(color["A1"] == color["A"] && color["A2"] == color["A"] && color["B"] != color["A"] && color["B"] != nil)
        #expect(scene.edges.count == 3 && scene.edges.allSatisfy { $0.arrows == .forward })
        #expect(scene.nodes.last?.caption?.text == "Dé")
    }

    /// Two links the same way reinforce. One of three links against the way balances, two reinforce again.
    @Test func theKindOfALoopFollowsFromItsEffects() throws {
        let rows = #"[{"source": "a", "target": "b", "effect": "same"}, {"source": "b", "target": "a", "effect": "same"}, {"source": "b", "target": "c", "effect": "opposite"}, {"source": "c", "target": "a", "effect": "same"}, {"source": "c", "target": "b", "effect": "opposite"}]"#
        let scene = try Self.scene("graphs/network/causal-loop", rows, context: #"{"loops": [{"nodes": ["a", "b"], "label": "growth"}, {"nodes": ["a", "b", "c"]}, {"nodes": ["b", "c"]}]}"#)
        #expect(scene.nodes.suffix(3).map(\.value.label) == ["R", "B", "R"] && scene.nodes.suffix(3).map { $0.caption?.text } == ["growth", nil, nil])
        #expect(scene.edges.map { $0.label?.text } == ["+", "+", "−", "+", "−"])
    }

    @Test func layersAreFullyLinkedInTheirOrder() throws {
        let scene = try Self.scene("graphs/network/neural-network", #"[{"layer": "in", "nodes": 3, "label": "Pixels of the picture"}, {"layer": "mid", "nodes": 1}, {"layer": "out", "nodes": 2, "label": "Yes or no"}]"#)
        #expect(scene.nodes.count == 6 && scene.edges.count == 3 * 1 + 1 * 2)
        #expect(scene.groups.map { $0.label?.text } == ["Pixels of the picture", "mid", "Yes or no"])
        for (band, next) in zip(scene.groups, scene.groups.dropFirst()) { #expect(band.frame.maxX < next.frame.x) }
        #expect(throws: DiagramError.self) { try Self.graph(Self.source("graphs/network/neural-network", "[" + (0..<12).map { #"{"layer": "\#($0)", "nodes": 32}"# }.joined(separator: ",") + "]")) }
    }

    @Test func theValueChoosesTheRing() throws {
        let scene = try Self.scene("graphs/network/ring-network", #"[{"source": "a", "target": "b"}, {"source": "b", "target": "c"}, {"source": "c", "target": "d"}]"#, context: #"""
            {"nodes": [{"node": "d", "value": -1}, {"node": "a", "value": 30}, {"node": "b", "value": 10}, {"node": "c", "value": 9.5}],
             "rings": [{"from": 30}, {"from": 9.5, "label": "some"}, {"from": -2}]}
            """#)
        #expect(Dictionary(uniqueKeysWithValues: scene.nodes.map { ($0.id.rawValue, $0.value.group?.rawValue) }) == ["a": "ring 0", "b": "ring 1", "c": "ring 1", "d": "ring 2"])
        #expect(Set(scene.groups.compactMap { $0.label?.text }) == ["≥ 30", "some", "≥ −2"])
    }

    /// 36 is four times 9, so the circle is twice as wide.
    @Test func sizesAndWeightsAreValues() throws {
        func scene(_ directed: Bool, style: DiagramStyle? = nil) throws -> GraphScene {
            try Self.scene("graphs/network/valued-network", #"[{"source": "a", "target": "b", "weight": 6}, {"source": "b", "target": "c", "weight": 3}]"#, context: #"""
                {"directed": \#(directed), "nodes": [{"node": "a", "value": 36, "group": "X"}, {"node": "b", "value": 9, "group": "Y"}, {"node": "c", "value": 0, "group": "Z"}]}
                """#, style: style)
        }
        let plain = try scene(false), size = plain.nodes.map(\.value.width)
        #expect(abs(size[0] / size[1] - 2) < 1e-9 && size[2] > 0 && size[2] < size[1])
        #expect(abs((plain.edges[0].line?.width ?? 0) / (plain.edges[1].line?.width ?? 1) - 2) < 1e-9)
        #expect(plain.edges.allSatisfy { $0.arrows == .none })
        #expect(try scene(true).edges.allSatisfy { $0.arrows == .forward })
        #expect(plain.groups.map { $0.label?.text } == ["X", "Y", "Z"] && Set(plain.groups.map(\.color)).count == 3)
        // Three groups and two colors: none is used twice, and the frames still name the groups.
        let red = try #require(DiagramColor(hex: "#ff0000")), blue = try #require(DiagramColor(hex: "#0000ff")), green = try #require(DiagramColor(hex: "#00ff00"))
        #expect(try scene(false, style: DiagramStyle(palette: [red, blue])).groups.allSatisfy { $0.color == nil })
        #expect(try scene(false, style: DiagramStyle(palette: [red, blue, green])).nodes.map(\.value.color) == [red, blue, green].map { GraphColor($0) })
    }

    @Test func linksStartAndEndAtTheirColumns() throws {
        let source = try Self.graph(Self.source("graphs/workflow/data-lineage", #"[{"dataset": "A", "column": "id"}, {"dataset": "B", "column": "id"}, {"dataset": "A", "column": "é"}, {"dataset": "C", "column": "x"}]"#, context: #"""
            {"links": [{"source": {"dataset": "A", "column": "é"}, "target": {"dataset": "B", "column": "id"}, "label": "sum"}, {"source": {"dataset": "B"}, "target": {"dataset": "C"}}]}
            """#))
        let scene = try Self.scene(source)
        #expect(source.nodes.map(\.label) == ["id", "id", "é", "x"])
        #expect(scene.edges[0].source.nodeID == "row 2" && scene.edges[0].target.nodeID == "row 1" && scene.edges[0].label?.text == "sum")
        #expect(scene.edges[1].source == .group("B") && scene.edges[1].target == .group("C") && scene.edges.allSatisfy { $0.arrows == .forward })
        let x = Dictionary(uniqueKeysWithValues: scene.groups.map { ($0.id.rawValue, $0.frame.x) })
        #expect(["A", "B", "C"].compactMap { x[$0] } == x.values.sorted())
    }

    // MARK: - Trees

    @Test func barriersStandInTheirOrder() throws {
        let scene = try Self.scene("trees/cause-effect/bow-tie", #"[{"side": "threat", "path": "Rust", "barrier": "Check"}, {"side": "threat", "path": "Rust", "barrier": "Coat"}, {"side": "threat", "path": "Crash"}, {"side": "consequence", "path": "Fire", "barrier": "Check"}, {"side": "consequence", "path": "Rust"}]"#, context: #"{"event": "Leak"}"#)
        func x(_ id: String) throws -> Double { try node(id, scene).frame.center.x }
        #expect(try x("threat 0") < x("threat 0 barrier 0") && x("threat 0 barrier 0") < x("threat 0 barrier 1") && x("threat 0 barrier 1") < x("event"))
        #expect(try x("event") < x("consequence 0 barrier 0") && x("consequence 0 barrier 0") < x("consequence 0"))
        #expect(scene.nodes.filter { $0.value.label == "Check" }.count == 2 && scene.nodes.filter { $0.value.label == "Rust" }.count == 2)
        #expect(!scene.nodes.contains { $0.id == "hazard" })
    }

    /// Both of 0.05 and 0.1 are needed: 0.005. One of 0.02 and 0.005 is enough: 1 − 0.98 · 0.995 = 0.0249.
    @Test func probabilitiesFollowFromTheCauses() throws {
        let rows = { (known: Bool) in
            let p = { (value: Double) in known ? #", "probability": \#(value)"# : "" }
            return #"[{"node": "Dark", "gate": "or"}, {"node": "Lamp", "parent": "Dark"\#(p(0.02))}, {"node": "Power", "parent": "Dark", "gate": "and"}, {"node": "Mains", "parent": "Power"\#(p(0.05))}, {"node": "Battery", "label": "Battery flat", "parent": "Power"\#(p(0.1))}]"#
        }
        let scene = try Self.scene("trees/cause-effect/fault-tree", rows(true))
        #expect(try node("Dark", scene).value.label == "Dark\n2.49 %" && node("Power", scene).value.label == "Power\n0.5 %")
        #expect(try node("Mains", scene).caption?.text == "Mains\n5 %" && node("Battery", scene).caption?.text == "Battery flat\n10 %")
        #expect(try node("gate/Dark", scene).value.shape == .orGate && node("gate/Power", scene).value.shape == .andGate)
        let plain = try Self.scene("trees/cause-effect/fault-tree", rows(false))
        #expect(!SVGExporter().svg(plain).contains("%"))
    }

    /// Behind the branch the new product is worth 0.6 · 200 + 0.4 · 50 = 140, and 100 with the 40 for the branch, against 70. The lowest is 70.
    @Test func expectedValuesChooseTheBranch() throws {
        let rows = #"[{"node": "start", "kind": "decision"}, {"node": "new", "kind": "chance", "parent": "start", "branch": "New", "value": -40}, {"node": "good", "kind": "result", "parent": "new", "branch": "good", "probability": 0.6, "value": 200}, {"node": "bad", "kind": "result", "parent": "new", "probability": 0.4, "value": 50}, {"node": "old", "kind": "result", "parent": "start", "branch": "Old", "value": 70}]"#
        let high = try Self.scene("trees/tree/decision-tree", rows), low = try Self.scene("trees/tree/decision-tree", rows, parameters: #"{"best": "lowest"}"#)
        #expect(high.nodes.map { $0.caption?.text } == ["100", "140", "200", "50", "70"] && low.nodes.map { $0.caption?.text } == ["70", "140", "200", "50", "70"])
        func thick(_ scene: GraphScene) -> [String?] { scene.edges.filter { $0.line == .thick }.map { $0.target.nodeID?.rawValue } }
        #expect(thick(high) == ["new"] && thick(low) == ["old"])
        #expect(Set(high.edges.compactMap { $0.label?.text }) == ["New, −40", "good 60 %", "40 %", "Old"])
        #expect(try node("start", high).value.shape == .box && node("new", high).value.shape == .circle && node("good", high).value.shape == .triangle)
    }

    @Test func childrenHangBetweenBothParents() throws {
        let scene = try Self.scene("trees/tree/family-tree", #"[{"person": "Ada", "detail": "1931–2004"}, {"person": "Bo"}, {"person": "Cy", "parents": ["Bo", "Ada"]}, {"person": "Di", "label": "Diana", "parents": ["Cy"]}, {"person": "Ed"}]"#, context: #"{"partnerships": [{"partners": ["Ada", "Bo"], "label": "1956"}, {"partners": ["Ed", "Cy"]}]}"#)
        func frame(_ id: String) throws -> GraphRect { try node(id, scene).frame }
        #expect(try node("partners 0", scene).value.label == "1956" && node("partners 1", scene).value.label.isEmpty)
        #expect(try frame("Ada").center.y == frame("Bo").center.y && frame("Cy").y > frame("Ada").maxY && frame("Di").y > frame("Cy").maxY)
        #expect(try (min(frame("Ada").x, frame("Bo").x)...max(frame("Ada").maxX, frame("Bo").maxX)).contains(frame("partners 0").center.x))
        #expect(try node("Ada", scene).value.detailLines == 1 && node("Di", scene).value.label == "Diana")
    }

    // MARK: - Numbers

    @Test func numbersSayNoMoreThanTheyKnow() {
        #expect([1200000, 0.1, -40, 0, 1e-7, 123456.789].map { GraphNumber.text($0) } == ["1200000", "0.1", "−40", "0", "0.0000001", "123456.789"])
        #expect([1234.567, 41.99999, 2.0 / 3, -0.00001234, 99999.6].map { GraphNumber.text($0, isComputed: true) } == ["1235", "42", "0.6667", "−0.00001234", "100000"])
        #expect([0, 1, 0.07, 0.1234, 0.00001, 0.0000025].map { GraphNumber.percent($0) } == ["0 %", "100 %", "7 %", "12.34 %", "0.001 %", "2.5 × 10⁻⁶"])
        #expect([0.0249, 0.99999, 0.5].map { GraphNumber.percent($0, isComputed: true) } == ["2.49 %", "> 99.9 %", "50 %"])
    }

    // MARK: - Errors

    /// Each breaks one condition of the contract. The message names the place.
    nonisolated static let broken: [(type: String, data: String, context: String?, message: String)] = [
        ("graphs/network/bipartite-network", "[]", nil, "/data"),
        ("graphs/network/bipartite-network", #"[{"left": "a", "right": "b"}, {"left": "a", "right": "b"}]"#, nil, "/data/1"),
        ("graphs/network/bipartite-network", #"[{"left": "a", "right": "b", "weight": 0}]"#, nil, "/data/0/weight"),
        ("graphs/network/bipartite-network", #"[{"left": "a", "rigth": "b"}]"#, nil, "'rigth'"),
        ("graphs/network/bipartite-network", #"[{"left": "a", "right": "b"}]"#, #"{"titles": {"left": "A"}}"#, "'right'"),
        ("graphs/network/bundled-network", #"[{"source": "a", "target": "b"}]"#, nil, "'context'"),
        ("graphs/network/bundled-network", #"[{"source": "a", "target": "b"}]"#, #"{"nodes": [{"node": "a", "group": "G"}]}"#, "/data/0/target"),
        ("graphs/network/bundled-network", #"[{"source": "a", "target": "b"}]"#, #"{"nodes": [{"node": "a", "group": "G"}, {"node": "b", "group": "H"}], "groups": [{"group": "G", "parent": "H"}, {"group": "H", "parent": "G"}]}"#, "inside itself"),
        ("graphs/network/bundled-network", #"[{"source": "a", "target": "b"}]"#, #"{"nodes": [{"node": "a", "group": "G"}, {"node": "b", "group": "H"}], "groups": [{"group": "I", "parent": "H"}]}"#, "'I' has no node"),
        ("graphs/network/causal-loop", #"[{"source": "a", "target": "b", "effect": "more"}]"#, nil, "/data/0/effect"),
        ("graphs/network/causal-loop", #"[{"source": "a", "target": "a", "effect": "same"}]"#, nil, "itself"),
        ("graphs/network/causal-loop", #"[{"source": "a", "target": "b", "effect": "same"}]"#, #"{"loops": [{"nodes": ["a", "b"]}]}"#, "from 'b' to 'a'"),
        ("graphs/network/concept-map", #"[{"source": "a", "target": "b"}]"#, nil, "'label'"),
        ("graphs/network/concept-map", #"[{"source": "a", "label": "is", "target": "b"}]"#, #"{"directed": true}"#, "'directed'"),
        ("graphs/network/neural-network", #"[{"layer": "a", "nodes": 2}]"#, nil, "two layers"),
        ("graphs/network/neural-network", #"[{"layer": "a", "nodes": 2}, {"layer": "b", "nodes": 33}]"#, nil, "/data/1/nodes"),
        ("graphs/network/ring-network", #"[{"source": "a", "target": "b"}, {"source": "b", "target": "a"}]"#, #"{"nodes": [{"node": "a", "value": 1}, {"node": "b", "value": 1}], "rings": [{"from": 0}]}"#, "/data/1"),
        ("graphs/network/ring-network", #"[{"source": "a", "target": "b"}]"#, #"{"nodes": [{"node": "a", "value": 1}, {"node": "b", "value": 1}], "rings": [{"from": 0}, {"from": 1}]}"#, "/context/rings/1"),
        ("graphs/network/ring-network", #"[{"source": "a", "target": "b"}]"#, #"{"nodes": [{"node": "a", "value": 1}, {"node": "b", "value": 0}], "rings": [{"from": 1}]}"#, "'b' lies below"),
        ("graphs/network/ring-network", #"[{"source": "a", "target": "b"}]"#, #"{"nodes": [{"node": "a", "value": 1}, {"node": "b", "value": 0}], "rings": [{"from": 5}, {"from": 0}]}"#, "from 5 has no node"),
        ("graphs/network/valued-network", #"[{"source": "a", "target": "b", "weight": 1}, {"source": "a", "target": "a"}]"#, #"{"nodes": [{"node": "a"}, {"node": "b"}]}"#, "weight or none"),
        ("graphs/network/valued-network", #"[{"source": "a", "target": "b"}]"#, #"{"nodes": [{"node": "a", "value": 1}, {"node": "b"}]}"#, "value or none"),
        ("graphs/network/valued-network", #"[{"source": "a", "target": "b"}]"#, #"{"nodes": [{"node": "a", "value": -1}, {"node": "b", "value": 1}]}"#, "/context/nodes/0/value"),
        ("graphs/workflow/data-lineage", #"[{"dataset": "A", "column": "x"}, {"dataset": "A", "column": "x"}]"#, #"{"links": []}"#, "/data/1"),
        ("graphs/workflow/data-lineage", #"[{"dataset": "A", "column": "x"}]"#, #"{"links": [{"source": {"dataset": "A", "column": "y"}, "target": {"dataset": "A"}}]}"#, "/context/links/0/source/column"),
        ("trees/cause-effect/bow-tie", #"[{"side": "threat", "path": "a"}]"#, #"{"event": "e"}"#, "no consequence"),
        ("trees/cause-effect/bow-tie", #"[{"side": "threat", "path": "a"}, {"side": "threat", "path": "a", "barrier": "b"}, {"side": "consequence", "path": "c"}]"#, #"{"event": "e"}"#, "/data/1"),
        ("trees/cause-effect/bow-tie", #"[{"side": "threat", "path": "a", "barrier": "b"}, {"side": "threat", "path": "a", "barrier": "b"}, {"side": "consequence", "path": "c"}]"#, #"{"event": "e"}"#, "twice"),
        ("trees/cause-effect/fault-tree", #"[{"node": "a"}, {"node": "b", "parent": "a"}]"#, nil, "no gate"),
        ("trees/cause-effect/fault-tree", #"[{"node": "a", "gate": "or"}]"#, nil, "no causes"),
        ("trees/cause-effect/fault-tree", #"[{"node": "a", "gate": "or"}, {"node": "b", "parent": "a", "probability": 0.1}, {"node": "c", "parent": "a"}]"#, nil, "/data/2"),
        ("trees/cause-effect/fault-tree", #"[{"node": "a", "gate": "or", "probability": 0.1}, {"node": "b", "parent": "a", "probability": 0.1}]"#, nil, "/data/0/probability"),
        ("trees/cause-effect/fault-tree", #"[{"node": "a"}, {"node": "b", "gate": "or", "parent": "c"}, {"node": "c", "gate": "or", "parent": "b"}]"#, nil, "below itself"),
        ("trees/tree/decision-tree", #"[{"node": "a", "kind": "chance"}, {"node": "b", "kind": "result", "parent": "a", "value": 1, "probability": 0.5}]"#, nil, "add up to 0.5"),
        ("trees/tree/decision-tree", #"[{"node": "a", "kind": "decision"}, {"node": "b", "kind": "result", "parent": "a"}]"#, nil, "no value"),
        ("trees/tree/decision-tree", #"[{"node": "a", "kind": "decision"}, {"node": "b", "kind": "chance", "parent": "a"}]"#, nil, "no branches"),
        ("trees/tree/decision-tree", #"[{"node": "a", "kind": "decision", "value": 3}, {"node": "b", "kind": "result", "parent": "a", "value": 1}]"#, nil, "first point"),
        ("trees/tree/decision-tree", #"[{"node": "a", "kind": "decision"}, {"node": "b", "kind": "result", "parent": "a", "value": 1, "probability": 1}]"#, nil, "after a chance"),
        ("trees/tree/family-tree", #"[{"person": "a", "parents": ["b"]}]"#, nil, "/data/0/parents/0"),
        ("trees/tree/family-tree", #"[{"person": "a", "parents": ["b"]}, {"person": "b", "parents": ["a"]}]"#, nil, "own ancestor"),
        ("trees/tree/family-tree", #"[{"person": "a"}, {"person": "b", "parents": ["a"]}]"#, #"{"partnerships": [{"partners": ["a", "b"]}]}"#, "an ancestor and a partner"),
        ("trees/tree/family-tree", #"[{"person": "a"}, {"person": "b"}]"#, #"{"partnerships": [{"partners": ["a", "b"]}, {"partners": ["b", "a"]}]}"#, "twice"),
    ]

    @Test(arguments: broken.indices)
    func whatBreaksAConditionIsAnError(index: Int) throws {
        let (type, data, context, message) = Self.broken[index]
        do {
            _ = try Self.scene(type, data, context: context)
            Issue.record("accepted \(data)")
        } catch DiagramError.parse(let diagnostic) {
            #expect(diagnostic.message.contains(message), "\(diagnostic.message)")
        }
    }

    /// What the engine refuses, the catalogue's rules or schemas find before a projection, and the other way round.
    @Test(arguments: broken.indices)
    func theCatalogueFindsTheSame(index: Int) throws {
        let (type, data, context, _) = Self.broken[index]
        let name = try #require(type.split(separator: "/").last), specimen = try #require(projector.catalog.specimen(String(name)))
        func findings(_ data: JSONValue, _ context: JSONValue?) -> Int {
            projector.catalog.validate(data: data, context: context, for: specimen).count
                + projector.catalog.checkSemantics(data: data, context: context, for: specimen).diagnostics.count
        }
        #expect(try findings(JSONValue(json: data), context.map { try JSONValue(json: $0) }) > 0)
        #expect(findings(specimen.example.data, specimen.example.context) == 0)
    }

    /// The limits of a layout are errors of the source, not of the engine.
    @Test func aLinkToItselfInABundleIsRefused() {
        #expect(throws: DiagramError.self) {
            try Self.scene("graphs/network/bundled-network", #"[{"source": "a", "target": "a"}]"#, context: #"{"nodes": [{"node": "a", "group": "G"}]}"#)
        }
    }
}
#endif
