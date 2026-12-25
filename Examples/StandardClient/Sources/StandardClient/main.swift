// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import DiagramEngines
import DiagramProjection
import DiagramRuntime
import Diagrams
import Foundation

/// Both reference paths through one runtime. Writes the artwork to the
/// directory given as the first argument and prints one line per step. Engine
/// names after it limit the catalogue path to those engines.
@MainActor
func run() async throws {
    let output = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? ".")
    let wanted = Set(CommandLine.arguments.dropFirst(2))
    // The look of the themes: DIAGRAM_PROFILE=diagram-v1 is the classic one, without it they are rounded.
    let profile = ProcessInfo.processInfo.environment["DIAGRAM_PROFILE"].map { ["profile": $0] } ?? [:]
    let font = ProcessInfo.processInfo.environment["DIAGRAM_FONT"]
    /// The request with the theme's font replaced by DIAGRAM_FONT, in its style and in its source.
    func dressed(_ request: DiagramRequest) -> DiagramRequest {
        guard let font, let family = request.style?.fontFamily else { return request }
        var dressed = request
        dressed.style?.fontFamily = font
        dressed.source = request.source.replacingOccurrences(of: family, with: font)
        return dressed
    }
    let runtime = DiagramRuntime.standard()
    func save(_ name: String, _ artwork: DiagramArtwork) throws {
        try artwork.pdf.write(to: output.appendingPathComponent("\(name).pdf"))
        if let svg = artwork.svg { try Data(svg.utf8).write(to: output.appendingPathComponent("\(name).svg")) }
        #if canImport(CoreGraphics)
        try artwork.png().write(to: output.appendingPathComponent("\(name).png"))
        #endif
        print("\(name): \(artwork.engineVersion) \(artwork.width)x\(artwork.height) pt, pdf \(artwork.pdf.count) B")
    }

    // 1. A raw Mermaid source.
    let mermaid = DiagramRequest(language: .mermaid, source: "flowchart LR\n  A --> B")
    do {
        try save("raw-mermaid", try await runtime.render(mermaid))
    } catch let error as DiagramRenderError {
        print("raw-mermaid: \(error.failure)")
    }

    // 2. A raw source in each theme's document style, then with colours of its own, which win.
    let projector = try Projector.bundled()
    let flowchart = "flowchart LR\n  A[Draft] -->|approved| B[Published]\n"
    for theme in ["editorial", "midnight"] {
        for (name, source) in [("themed", flowchart), ("override", flowchart + "  style B fill:#AA0011,color:#FFFFFF\n")] {
            let request = try projector.themedRequest(DiagramRequest(language: .mermaid, source: source), theme: profile.merging(["theme": theme]) { $1 })
            do {
                try save("\(name)-mermaid.\(theme)", try await runtime.render(dressed(request)))
            } catch let error as DiagramRenderError {
                print("\(name)-mermaid.\(theme): \(error.failure)")
            }
        }
    }

    // 3. A grouped column through catalogue, projection and the same runtime. Its rows are written here: compare-baseline.sh
    // compares the drawing with an earlier commit, and the example of the catalogue may change in between.
    let selector = ProfileSelector("keyed-measures/bar/grouped-column")!
    let specimen = projector.catalog.specimens(for: selector).first!
    let data = try JSONValue(json: """
        [{"category": "North", "segment": "Direct", "value": 14}, {"category": "North", "segment": "Partner", "value": 9},
         {"category": "South", "segment": "Direct", "value": 11}, {"category": "South", "segment": "Partner", "value": 17}]
        """)
    let context = try JSONValue(json: #"{"categoryOrder": ["North", "South"], "segmentOrder": ["Direct", "Partner"], "unit": "count"}"#)
    for engine in projector.engines(for: selector) where wanted.isEmpty || wanted.contains(engine) {
        for theme in ["editorial", "midnight"] {
            let input = ProjectionInput(selector: selector, data: data, context: context,
                                        parameters: specimen.example.parameters,
                                        theme: profile.merging(["theme": theme]) { $1 })
            let projection = try await projector.project(input, engine: engine)
            do {
                try save("grouped-column.\(engine).\(theme)", try await runtime.render(dressed(projection.request)))
            } catch let error as DiagramRenderError {
                print("grouped-column.\(engine).\(theme): \(error.failure)")
            }
        }
    }
    let stats = runtime.statistics
    print("runtime: renders \(stats.renders), cache hits \(stats.cacheHits), unavailable \(stats.unavailable)")
}

try await run()
