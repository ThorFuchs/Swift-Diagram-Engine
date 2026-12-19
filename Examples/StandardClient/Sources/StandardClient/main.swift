// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import DiagramEngines
import DiagramProjection
import DiagramRuntime
import Diagrams
import Foundation

/// Both reference paths through one runtime. Writes the artwork to the
/// directory given as the first argument and prints one line per step.
@MainActor
func run() async throws {
    let output = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? ".")
    let runtime = DiagramRuntime.standard()
    func save(_ name: String, _ artwork: DiagramArtwork) throws {
        try artwork.pdf.write(to: output.appendingPathComponent("\(name).pdf"))
        if let svg = artwork.svg { try Data(svg.utf8).write(to: output.appendingPathComponent("\(name).svg")) }
        print("\(name): \(artwork.engineVersion) \(artwork.width)x\(artwork.height) pt, pdf \(artwork.pdf.count) B")
    }

    // 1. A raw Mermaid source.
    let mermaid = DiagramRequest(language: .mermaid, source: "flowchart LR\n  A --> B")
    do {
        try save("raw-mermaid", try await runtime.render(mermaid))
    } catch let error as DiagramRenderError {
        print("raw-mermaid: \(error.failure)")
    }

    // 2. The grouped-column specimen through catalogue, projection and the same runtime.
    let projector = try Projector.bundled()
    let selector = ProfileSelector("keyed-measures/bar/grouped-column")!
    let specimen = projector.catalog.specimens(for: selector).first!
    for engine in projector.engines(for: selector) {
        for theme in ["editorial", "midnight"] {
            let input = ProjectionInput(selector: selector, data: specimen.example.data, context: specimen.example.context,
                                        parameters: specimen.example.parameters, theme: ["theme": theme])
            let projection = try await projector.project(input, engine: engine)
            do {
                try save("grouped-column.\(engine).\(theme)", try await runtime.render(projection.request))
            } catch let error as DiagramRenderError {
                print("grouped-column.\(engine).\(theme): \(error.failure)")
            }
        }
    }
    let stats = runtime.statistics
    print("runtime: renders \(stats.renders), cache hits \(stats.cacheHits), unavailable \(stats.unavailable)")
}

try await run()
