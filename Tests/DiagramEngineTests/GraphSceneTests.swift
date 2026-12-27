// SPDX-License-Identifier: Apache-2.0
#if canImport(GraphGraphicsCore)
import DiagramCatalog
import DiagramEngines
import DiagramProjection
import DiagramRuntime
import Diagrams
import Foundation
import GraphGraphicsCore
import Synchronization
import Testing
#if canImport(GraphGraphicsPDF) && canImport(CoreText)
import GraphGraphicsPDF
import PDFKit
#endif

/// Scenes with given positions, and control flows placed by a layout that the host chose.
@MainActor
@Suite(.serialized)
struct GraphSceneTests {
    func graph(_ source: String) throws -> GraphGraphicsSource {
        try GraphGraphicsSource(DiagramRequest(language: .graph, source: source))
    }

    nonisolated static func measure(_ id: NodeID, _ label: String) throws -> MeasuredNode {
        try NativeGraphicsTests.measure(id, label)
    }

    func error(_ body: () throws -> Any) -> DiagramError? {
        do { _ = try body(); return nil } catch { return error as? DiagramError }
    }

    func message(_ source: String) -> String? {
        guard case .parse(let diagnostic)? = error({ try graph(source).scene(measure: Self.measure) }) else { return nil }
        return diagnostic.message
    }

    /// A layout that puts the nodes on a diagonal and counts how often it runs.
    final class Diagonal: GraphLayoutProvider {
        enum Flaw { case none, lost, renamed, unlabeled, fails, slow }
        let capabilities: Set<GraphFeature>
        let flaw: Flaw
        let options: String
        let runs = Mutex(0)
        /// A slow layout ends when the test says so, however busy the machine is.
        let mayEnd = DispatchSemaphore(value: 0)
        var identity: GraphLayoutIdentity { .init(name: "diagonal", version: "1", options: options, seed: 7) }

        init(_ flaw: Flaw = .none, options: String = "", lacks: Set<GraphFeature> = []) {
            (self.flaw, self.options) = (flaw, options)
            capabilities = Set(GraphFeature.allCases).subtracting(lacks)
        }

        func layout(_ input: MeasuredGraph) throws -> GraphScene {
            runs.withLock { $0 += 1 }
            if flaw == .slow { _ = mayEnd.wait(timeout: .now() + 60) }
            if flaw == .fails { throw GraphIssue.provider("diagonal", message: "gave up") }
            let nodes = input.nodes.enumerated().map { GraphScene.Node($1, origin: .init(x: Double($0) * 200, y: Double($0) * 100)) }
            let place = Dictionary(uniqueKeysWithValues: nodes.map { ($0.id, $0.frame.center) })
            var diagnostics: [GraphDiagnostic] = []
            let edges = input.edges.enumerated().map { index, edge -> GraphScene.Edge in
                let from = place[edge.source.nodeID!]!, to = place[edge.target.nodeID!]!
                let isLost = flaw == .lost && index == 0
                if isLost { diagnostics.append(.init(.missingRoute, element: .edge(edge.id), message: "no route")) }
                return .init(id: flaw == .renamed ? .init("other \(index)") : edge.id, source: edge.source, target: edge.target, arrows: edge.arrows,
                             sections: isLost ? [] : [GraphSection(polyline: [from, .init(x: to.x + 1, y: to.y)])!],
                             label: flaw == .unlabeled ? nil : edge.label.map { .init($0, center: .init(x: (from.x + to.x) / 2, y: (from.y + to.y) / 2)) })
            }
            return try GraphScene(nodes: nodes, edges: edges, diagnostics: diagnostics)
        }
    }

    static let flow = #"{"selector": "graphs/workflow/control-flow", "data": [{"source": "a", "target": "b", "label": "über 北京 🚀"}, {"source": "a", "target": "b", "label": "no"}, {"source": "b", "target": "b"}]}"#

    nonisolated static func prepared(_ rows: String, context: String = "{}", parameters: String = "{}") -> String {
        #"{"selector": "graphs/network/prepared-directed-network", "data": [\#(rows)], "context": \#(context), "parameters": \#(parameters)}"#
    }

    // MARK: - Given positions

    /// The places are the given ones up to scale. More links don't move them, as they would in any layout, and the
    /// layout for control flows doesn't run.
    @Test func givenPositionsNeedNoLayout() throws {
        let places = ["a": (0.0, 0.0), "b": (40, 10), "c": (10, 30), "d": (25, 18)]
        func rows(_ links: [(String, String)]) -> String {
            links.map { a, b in #"{"source": "\#(a)", "target": "\#(b)", "x1": \#(places[a]!.0), "y1": \#(places[a]!.1), "x2": \#(places[b]!.0), "y2": \#(places[b]!.1)}"# }.joined(separator: ", ")
        }
        let few = [("a", "b"), ("c", "d")], many = few + [("a", "b"), ("b", "a"), ("a", "c"), ("d", "a"), ("b", "d")]
        let solver = Diagonal()
        func scene(_ links: [(String, String)]) throws -> GraphScene {
            try graph(Self.prepared(rows(links))).scene(measure: Self.measure, flowLayout: solver)
        }
        let sparse = try scene(few), dense = try scene(many)
        #expect(solver.runs.withLock { $0 } == 0)
        #expect(sparse.nodes == dense.nodes && sparse.nodes.map(\.id.rawValue) == ["a", "b", "c", "d"])
        let center = Dictionary(uniqueKeysWithValues: dense.nodes.map { ($0.id.rawValue, $0.frame.center) })
        let a = try #require(center["a"]), b = try #require(center["b"]), c = try #require(center["c"])
        for (id, place) in places {
            let found = try #require(center[id])
            #expect(abs(found.x - (a.x + place.0 / 40 * (b.x - a.x))) < 1e-9 && abs(found.y - (a.y + place.1 / 30 * (c.y - a.y))) < 1e-9, "\(id)")
        }
        // Every link keeps its row, its ends and its direction, and ends at the border of its nodes.
        #expect(dense.edges.map(\.id.rawValue) == many.indices.map { "link \($0)" })
        let frame = Dictionary(uniqueKeysWithValues: dense.nodes.map { ($0.id, $0.frame) })
        for (edge, link) in zip(dense.edges, many) {
            #expect(edge.source.nodeID?.rawValue == link.0 && edge.target.nodeID?.rawValue == link.1 && edge.arrows == .forward)
            for (point, node) in [(edge.sections.first?.start, edge.source.nodeID), (edge.sections.last?.end, edge.target.nodeID)] {
                let box = try #require(node.flatMap { frame[$0] }), point = try #require(point)
                let gap = min(abs(point.x - box.x), abs(point.x - box.maxX), abs(point.y - box.y), abs(point.y - box.maxY))
                #expect(gap < 1e-9 && point.x > box.x - 1e-9 && point.x < box.maxX + 1e-9 && point.y > box.y - 1e-9 && point.y < box.maxY + 1e-9)
            }
        }
        #expect(SVGExporter().svg(dense) == SVGExporter().svg(try scene(many)))
    }

    /// Before, these labels were left out without a word.
    @Test func linksBetweenGivenPositionsKeepTheirLabels() throws {
        let row = { (source: String, target: String, label: String) in
            let up = source == "a"
            return #"{"source": "\#(source)", "target": "\#(target)", "label": "\#(label)", "x1": \#(up ? 0 : 1), "y1": 0, "x2": \#(up ? 1 : 0), "y2": 0}"#
        }
        let rows = [row("a", "b", "über"), row("a", "b", "北京 🚀"), row("b", "a", "back")].joined(separator: ", ")
        let scene = try graph(Self.prepared(rows)).scene(measure: Self.measure)
        #expect(scene.edges.map { $0.label?.text } == ["über", "北京 🚀", "back"])
        let svg = SVGExporter().svg(scene)
        for label in ["über", "北京 🚀", "back"] { #expect(svg.contains(label)) }
        let frames = scene.edges.compactMap { $0.label?.frame }
        for (index, frame) in frames.enumerated() {
            #expect(!scene.nodes.contains { $0.frame.intersects(frame) } && !frames[..<index].contains { $0.intersects(frame) })
        }
        #expect(message(Self.prepared(rows, parameters: #"{"width": 150}"#))?.contains("make the drawing larger") == true)
    }

    /// Four things and five links in every direction. No line runs through a label, its own included.
    @Test func labelsLieBesideTheirLines() throws {
        let places = ["a": (0, 0), "b": (4, 0), "c": (0, 3), "d": (4, 3)]
        func rows(_ links: [(String, String, String)]) -> String {
            links.map { a, b, label in
                #"{"source": "\#(a)", "target": "\#(b)", "label": "\#(label)", "x1": \#(places[a]!.0), "y1": \#(places[a]!.1), "x2": \#(places[b]!.0), "y2": \#(places[b]!.1)}"#
            }.joined(separator: ", ")
        }
        let square = [("a", "b", "level"), ("b", "d", "upright"), ("d", "c", "back"), ("c", "a", "down"), ("a", "d", "slanted")]
        for links in [square, [("a", "b", "one"), ("b", "a", "two")], [("a", "b", "one"), ("a", "b", "two"), ("b", "a", "three")],
                      [("a", "c", "one"), ("a", "c", "two"), ("c", "a", "three"), ("b", "d", "far")]] {
            let scene = try graph(Self.prepared(rows(links))).scene(measure: Self.measure)
            #expect(scene.edges.map { $0.label?.text } == links.map(\.2))
            for edge in scene.edges {
                let label = try #require(edge.label?.frame)
                for other in scene.edges {
                    for section in other.sections {
                        // Points along the line, closer together than a letter.
                        let a = section.start, b = section.end
                        #expect(!(0...2000).contains { step in
                            let t = Double(step) / 2000, x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t
                            return x > label.x && x < label.maxX && y > label.y && y < label.maxY
                        }, "\(other.label?.text ?? "") through \(edge.label?.text ?? "")")
                    }
                }
                #expect(!scene.nodes.contains { $0.frame.intersects(label) })
            }
        }
        // Beside the line, and near enough to belong to it.
        let level = try graph(Self.prepared(rows(square))).scene(measure: Self.measure).edges[0]
        let gap = try #require(level.sections.first).start.y - (try #require(level.label).frame.maxY)
        #expect(abs(gap - 4) < 1e-6 && level.sections.count == 1)
    }

    @Test(arguments: [
        (prepared(#"{"source": "a", "target": "b", "x1": 0, "y1": 0, "x2": 1, "y2": 1}"#, context: #"{"nodes": [{"node": "a"}, {"node": "b"}, {"node": "c"}]}"#), "/context/nodes/2"),
        (prepared(#"{"source": "a", "target": "b", "x1": 0, "y1": 0, "x2": 1, "y2": 1}"#, context: #"{"directed": false}"#), "/context/directed"),
        (prepared(#"{"source": "a", "target": "b", "x1": 0, "y1": 0, "x2": 1, "y2": 1}"#, parameters: #"{"direction": "right"}"#), "'direction' has no meaning"),
        (#"{"selector": "graphs/network/force-network", "data": [{"source": "a", "target": "b"}], "parameters": {"direction": "right"}}"#, "'direction' has no meaning"),
        (#"{"selector": "graphs/network/circular-network", "data": [{"source": "a", "target": "b"}], "parameters": {"showLevels": true}}"#, "'showLevels' has no meaning"),
        (#"{"selector": "graphs/network/radial-network", "data": [{"source": "a", "target": "b"}], "context": {"center": "a"}, "parameters": {"nodeRadius": 9}}"#, "'nodeRadius' has no meaning"),
        // Not in the contract of the rows. A host that has ports, groups or constraints brings a scene of its own.
        (#"{"selector": "graphs/workflow/control-flow", "data": [{"source": "a", "target": "b", "sourcePort": "out"}]}"#, "unknown field 'sourcePort'"),
        (#"{"selector": "graphs/workflow/control-flow", "data": [{"source": "a", "target": "b", "constraint": true}]}"#, "unknown field 'constraint'"),
        (#"{"selector": "graphs/workflow/control-flow", "data": [{"source": "a", "target": "b"}], "context": {"groups": [{"group": "G"}]}}"#, "unknown field 'groups'"),
        (#"{"selector": "graphs/workflow/control-flow", "data": [{"source": "a", "target": "b"}], "context": {"nodes": [{"node": "a", "group": "G"}, {"node": "b"}]}}"#, "unknown field 'group'"),
    ])
    func whatCannotBeDrawnIsAnError(source: String, expected: String) {
        let found = message(source)
        #expect(found?.contains(expected) == true, "\(found ?? "accepted")")
    }

    /// The catalogue leads the earlier key to a type that places the things itself. Rows with positions don't get that
    /// drawing without a word: they are refused, and rows without positions are drawn.
    @Test func theEarlierKeyDoesNotMoveGivenPositions() async throws {
        let projector = try Projector.bundled(), old = ProfileSelector("graphs/network/prepared-directed-network")!
        #expect(projector.catalog.forwards[old]?.description == "graphs/network/directed-network")
        func project(_ row: String) async throws -> DiagramRequest {
            try await projector.project(ProjectionInput(selector: old, data: JSONValue(json: "[\(row)]"), theme: ["theme": "editorial"]), engine: "graph-graphics").request
        }
        await #expect(throws: (any Error).self) { try await project(#"{"source": "a", "target": "b", "x1": 0, "y1": 0, "x2": 1, "y2": 1}"#) }
        let request = try await project(#"{"source": "a", "target": "b"}"#)
        #expect(try GraphGraphicsSource(request).layout == .directedNetwork)
    }

    // MARK: - A chosen layout

    @Test func aControlFlowIsPlacedByTheChosenLayout() throws {
        let chosen = Diagonal(), source = try graph(Self.flow)
        let scene = try source.scene(measure: Self.measure, flowLayout: chosen)
        #expect(chosen.runs.withLock { $0 } == 1)
        #expect(scene.nodes.map(\.origin) == [.init(x: 0, y: 0), .init(x: 200, y: 100)])
        #expect(scene.edges.map(\.id.rawValue) == ["link 0", "link 1", "link 2"] && scene.edges.map { $0.label?.text } == ["über 北京 🚀", "no", nil])
        #expect(try source.scene(measure: Self.measure) != scene, "without one, the native layout")
    }

    /// The other types have one layout each, and a chosen one doesn't take its place.
    @Test func otherTypesKeepTheirLayout() throws {
        let chosen = Diagonal()
        for source in [#"{"selector": "trees/tree/tidy-tree", "data": [{"node": "a"}, {"node": "b", "parent": "a"}]}"#,
                       #"{"selector": "graphs/network/force-network", "data": [{"source": "a", "target": "b"}]}"#,
                       #"{"selector": "graphs/workflow/process-chain", "data": [{"step": "a"}, {"step": "b", "after": ["a"]}]}"#] {
            #expect(try graph(source).scene(measure: Self.measure, flowLayout: chosen) == graph(source).scene(measure: Self.measure))
        }
        #expect(chosen.runs.withLock { $0 } == 0)
    }

    @Test func aChosenLayoutThatLacksAFeatureIsNotReplaced() throws {
        func fail(_ source: String, _ layout: Diagonal) throws -> DiagramError? {
            let source = try graph(source)
            return error { try source.scene(measure: Self.measure, flowLayout: layout) }
        }
        let noLoops = Diagonal(lacks: [.selfLoops])
        #expect(try fail(Self.flow, noLoops) == .invalidOptions("diagonal does not support selfLoops, which edge link 2 needs"))
        #expect(noLoops.runs.withLock { $0 } == 0)
        let right = Self.flow.dropLast() + #", "parameters": {"direction": "right"}}"#
        #expect(try fail(String(right), Diagonal(lacks: [.direction])) == .invalidOptions("diagonal does not support direction"))
        #expect(try fail(String(right), Diagonal()) == nil && fail(Self.flow, Diagonal(lacks: [.direction])) == nil)
        #expect(try fail(Self.flow, Diagonal(.fails)) == .engine("diagonal: gave up"))
        for flaw in [Diagonal.Flaw.renamed, .unlabeled] {
            guard case .engine(let message)? = try fail(Self.flow, Diagonal(flaw)) else { Issue.record("accepted"); continue }
            #expect(message.contains("other nodes, groups, links or labels"))
        }
    }

    // MARK: - Drawing

    #if canImport(GraphGraphicsPDF) && canImport(CoreText)
    func registry(_ layout: Diagonal) throws -> DiagramRegistry {
        try DiagramRegistry(DiagramRegistry.standardRegistrations.filter { $0.descriptor.language != .graph }
            + [GraphGraphicsDiagramEngine.registration(flowLayout: layout)])
    }

    /// The middle of a label on the page, y down.
    func center(of label: String, in artwork: DiagramArtwork) throws -> CGPoint {
        let document = try #require(PDFDocument(data: artwork.pdf)), page = try #require(document.page(at: 0))
        let box = try #require(document.findString(label).first).bounds(for: page)
        return CGPoint(x: box.midX, y: artwork.height - box.midY)
    }

    /// The texts of the PDF stand in the boxes that the scene gives them, measured with the real font.
    @Test func thePDFKeepsTheGivenPlaces() async throws {
        let names = ["Größe", "北京", "Ship 🚀"]
        let rows = #"{"source": "Größe", "target": "北京", "label": "läuft", "x1": 0, "y1": 0, "x2": 9, "y2": 4}, {"source": "北京", "target": "Ship 🚀", "x1": 9, "y1": 4, "x2": 4, "y2": 9}"#
        let request = DiagramRequest(language: .graph, source: Self.prepared(rows))
        let artwork = try await DiagramRegistry.standard().render(request)
        #expect(try await DiagramRegistry.standard().render(request).svg == artwork.svg)
        let source = try GraphGraphicsSource(request), style = source.style(for: request), text = GraphText(font: style.font)
        let scene = try source.scene(measure: { try text.node(id: $0, label: $1) }, measureText: text.measure(_:))
        let (left, top) = (scene.bounds.x - style.margin, scene.bounds.y - style.margin)
        #expect(abs(artwork.width - scene.width - 2 * style.margin) < 1)
        for (name, node) in zip(names, scene.nodes) {
            #expect(artwork.svg?.contains(name) == true)
            // PDFKit doesn't find every emoji.
            let found = try center(of: name == names[2] ? "Ship" : name, in: artwork)
            #expect(node.frame.contains(GraphPoint(x: found.x + left, y: found.y + top)), "\(name)")
        }
        #expect(artwork.svg?.contains("läuft") == true)
        Evidence.record("graph given places", artwork)
    }

    /// Groups, ports, a loop and a hidden constraint of a scene that the host placed.
    @Test func drawsASceneOfTheHost() throws {
        let text = GraphText(font: GraphStyle.light.font)
        func node(_ id: String, _ x: Double, _ port: GraphPort) throws -> GraphScene.Node {
            .init(try MeasuredNode(id: .init(id), label: id, width: 90, height: 40, ports: [port], group: "G"), origin: .init(x: x, y: 40))
        }
        let out = GraphPort(id: "out", side: .right, offset: 10), into = GraphPort(id: "in", side: .left, offset: 30)
        let a = try node("Größe", 0, out), b = try node("北京", 200, into)
        func edge(_ id: String, _ points: [GraphPoint], constraint: Bool = false, label: String? = nil) throws -> GraphScene.Edge {
            .init(id: .init(id), source: .node(a.id, port: "out"), target: .node(b.id, port: "in"), arrows: .forward,
                  sections: points.isEmpty ? [] : [try #require(GraphSection(polyline: points))],
                  label: label.map { .init(text.measure($0), center: .init(x: 145, y: 60)) }, isConstraint: constraint)
        }
        let group = GraphScene.Group(id: "G", frame: .init(x: -12, y: 0, width: 314, height: 92), label: .init(text.measure("Lager"), center: .init(x: 20, y: 14)))
        let ends = [out.anchor(in: a.frame), into.anchor(in: b.frame)]
        let loop = GraphScene.Edge(id: "loop", source: a.id, target: a.id, arrows: .forward,
                                   points: [.init(x: 20, y: 80), .init(x: 20, y: 88), .init(x: 60, y: 88), .init(x: 60, y: 80)])
        let plain = try GraphScene(nodes: [a, b], groups: [group], edges: [edge("e", ends, label: "é"), loop])
        let bound = try GraphScene(nodes: [a, b], groups: [group], edges: [edge("e", ends, label: "é"), loop, edge("hidden", ends, constraint: true, label: "secret")])
        let artwork = try GraphGraphicsDiagramEngine.artwork(of: bound)
        #expect(artwork.svg == SVGExporter(style: .light).svg(bound) && artwork.svg?.contains("secret") == false)
        #expect(try GraphGraphicsDiagramEngine.artwork(of: plain).size == artwork.size, "a constraint takes no room")
        let page = try #require(PDFDocument(data: artwork.pdf)?.page(at: 0)?.string)
        for label in ["Größe", "北京", "Lager", "é"] { #expect(page.contains(label) && artwork.svg?.contains(label) == true, "\(label)") }
        #expect(!page.contains("secret"))
        Evidence.record("graph host scene", artwork)

        let lost = try GraphScene(nodes: [a, b], groups: [group], edges: [edge("e", [])], diagnostics: [.init(.missingRoute, element: .edge("e"), message: "no route")])
        #expect(throws: DiagramError.engine("edge e: no route")) { try GraphGraphicsDiagramEngine.artwork(of: lost) }
    }

    @Test func aRegistryDrawsWithTheChosenLayout() async throws {
        let request = DiagramRequest(language: .graph, source: Self.flow), layout = Diagonal(options: "gap=1")
        let own = DiagramRuntime(registry: try registry(layout)), standard = DiagramRuntime.standard()
        let artwork = try await own.render(request), native = try await standard.render(request)
        #expect(artwork.engineVersion == native.engineVersion + "+diagonal-1(gap=1;seed=7)" && artwork.svg != native.svg)
        _ = try await own.render(request)
        #expect(layout.runs.withLock { $0 } == 1 && own.statistics.cacheHits == 1)
        let other = DiagramRuntime(registry: try registry(Diagonal(options: "gap=2")))
        #expect(own.key(for: request) != other.key(for: request) && own.key(for: request) != standard.key(for: request))
        await #expect(throws: DiagramRenderError(request: request, failure: .backendFailure("edge link 0: no route"))) {
            try await DiagramRuntime(registry: registry(Diagonal(.lost))).render(request)
        }
    }

    /// A layout that has started runs to its end, but its scene is not drawn for a caller that left.
    @Test func aLateSceneIsDropped() async throws {
        let request = DiagramRequest(language: .graph, source: Self.flow), layout = Diagonal(.slow)
        let engine = GraphGraphicsDiagramEngine(flowLayout: layout)
        let late = Task { try await engine.render(request) }
        while layout.runs.withLock({ $0 }) == 0 { try await Task.sleep(for: .milliseconds(5)) }
        late.cancel()
        layout.mayEnd.signal()
        await #expect(throws: CancellationError.self) { try await late.value }
        #expect(layout.runs.withLock { $0 } == 1)

        let runtime = DiagramRuntime(registry: try registry(layout))
        let first = Task { try await runtime.render(request) }, second = Task { try await runtime.render(request) }
        while layout.runs.withLock({ $0 }) == 1 || runtime.statistics.joins == 0 { try await Task.sleep(for: .milliseconds(5)) }
        first.cancel()
        await #expect(throws: CancellationError.self) { try await first.value }
        layout.mayEnd.signal()
        #expect(try await second.value.svg?.contains("北京") == true, "the other caller still gets it")
        #expect(layout.runs.withLock { $0 } == 2)
    }
    #endif
}
#endif
