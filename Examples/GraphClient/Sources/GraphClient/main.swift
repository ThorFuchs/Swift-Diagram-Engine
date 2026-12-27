// SPDX-License-Identifier: Apache-2.0
import DiagramEngines
import DiagramRuntime
import Diagrams
import Foundation
import GraphGraphicsCore
#if GRAPH_CLIENT_GRAPHVIZ
import GraphGraphicsGraphviz
#endif

/// Writes each drawing to the directory given as the first argument and prints one line per check.
/// Ends with an error as soon as one doesn't hold.
struct Failed: Error, CustomStringConvertible { let description: String }
func check(_ condition: Bool, _ what: String) throws {
    guard condition else { throw Failed(description: "failed: \(what)") }
    print("ok: \(what)")
}

let flow = """
    {"selector": "graphs/workflow/control-flow",
     "data": [{"source": "Größe prüfen", "target": "北京", "label": "ja"}, {"source": "Größe prüfen", "target": "北京", "label": "später"},
              {"source": "Größe prüfen", "target": "Größe prüfen", "label": "nochmal"}, {"source": "北京", "target": "Größe prüfen"}]}
    """
let prepared = """
    {"selector": "graphs/network/prepared-directed-network",
     "data": [{"source": "a", "target": "b", "x1": 0, "y1": 0, "x2": 4, "y2": 1}, {"source": "b", "target": "c", "x1": 4, "y1": 1, "x2": 1, "y2": 3}]}
    """

@MainActor
func run() async throws {
    let output = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? ".")
    func save(_ name: String, _ artwork: DiagramArtwork) throws {
        try artwork.pdf.write(to: output.appendingPathComponent("\(name).pdf"))
        if let svg = artwork.svg { try Data(svg.utf8).write(to: output.appendingPathComponent("\(name).svg")) }
        print("\(name): \(artwork.engineVersion) \(artwork.width)x\(artwork.height) pt, pdf \(artwork.pdf.count) B, svg \(artwork.svg?.utf8.count ?? 0) B")
    }
    let standard = DiagramRuntime.standard()
    let flowRequest = DiagramRequest(language: .graph, source: flow), preparedRequest = DiagramRequest(language: .graph, source: prepared)

    // The scene and its SVG need no platform. The sizes of the boxes are the host's own here.
    let scene = try GraphGraphicsSource(preparedRequest).scene { try MeasuredNode(id: $0, label: $1, width: 60, height: 30) }
    try check(SVGExporter().svg(scene).contains(">c</text>") && scene.edges.count == 2, "given positions as a portable SVG")

    guard case .available(let descriptor) = standard.availability(of: .graph) else {
        do {
            _ = try await standard.render(flowRequest)
            throw Failed(description: "failed: drew without a backend")
        } catch let error as DiagramRenderError {
            try check(error.request == flowRequest, "graph is unavailable here and the source is kept: \(error.failure)")
        }
        return
    }
    try check(!descriptor.engineVersion.contains("graphviz"), "the standard registry has no Graphviz layout: \(descriptor.engineVersion)")
    try save("given-positions", try await standard.render(preparedRequest))
    let native = try await standard.render(flowRequest)
    try save("control-flow.native", native)
    // The language `graphviz` draws DOT sources and is another engine.
    try save("dot-source", try await standard.render(DiagramRequest(language: .graphviz, source: "digraph { a -> b }")))

    #if GRAPH_CLIENT_GRAPHVIZ
    func registry(_ engine: GraphvizGraphLayout.Engine) throws -> DiagramRegistry {
        let own = GraphGraphicsDiagramEngine.registration(flowLayout: GraphvizGraphLayout(engine))
        return try DiagramRegistry(DiagramRegistry.standardRegistrations.filter { $0.descriptor.language != .graph } + [own])
    }
    let dot = try await DiagramRuntime(registry: registry(.dot)).render(flowRequest)
    try save("control-flow.graphviz", dot)
    try check(dot.engineVersion.contains("+graphviz.dot-") && dot.svg != native.svg, "the chosen provider placed the control flow")
    for label in ["ja", "später", "nochmal", "北京"] { try check(dot.svg?.contains(label) == true, "label \(label)") }
    let given = try await DiagramRuntime(registry: registry(.dot)).render(preparedRequest)
    try check(given.svg == (try await standard.render(preparedRequest)).svg, "given positions are the same with the provider")
    var sideways = flowRequest
    sideways.source = flow.dropLast() + #", "parameters": {"direction": "right"}}"#
    do {
        _ = try await DiagramRuntime(registry: registry(.neato)).render(sideways)
        throw Failed(description: "failed: neato has no direction")
    } catch let error as DiagramRenderError {
        try check(!error.failure.isTransient, "neato is not replaced: \(error.failure)")
    }
    #else
    print("built without the Graphviz provider")
    #endif
}

try await run()
