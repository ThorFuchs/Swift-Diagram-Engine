// SPDX-License-Identifier: Apache-2.0
// The engines are linked on Apple platforms only (see Package.swift).
#if canImport(Darwin)
import DiagramCatalog
import DiagramEngines
import DiagramProjection
import Diagrams
import Testing

/// The end-to-end slice: one catalogue specimen, projected by Liquid recipes
/// onto three engines with each candidate theme, drawn by the linked engines.
@MainActor
@Suite(.serialized)
struct ProjectionRenderingTests {
    let registry = DiagramRegistry.standard()

    @Test(arguments: ["vega-lite", "echarts", "plot"], ["editorial", "midnight"])
    func rendersGroupedColumn(engine: String, theme: String) async throws {
        let projector = try Projector.bundled()
        let selector = try #require(ProfileSelector("keyed-measures/bar/grouped-column"))
        let specimen = try #require(projector.catalog.specimens(for: selector).first)
        let input = ProjectionInput(selector: selector, data: specimen.example.data, context: specimen.example.context,
                                    parameters: specimen.example.parameters, theme: ["theme": theme])
        let projection = try await projector.project(input, engine: engine)
        let artwork = try await registry.render(projection.request)
        #expect(artwork.width > 100 && artwork.height > 100, "\(engine) \(theme)")
        #expect(!artwork.pdf.isEmpty)
        let svg = try #require(artwork.svg)
        #expect(svg.contains("North") && svg.contains("Partner"), "\(engine) \(theme): labels drawn")
        #expect(svg.uppercased().contains(projection.style.palette[0]), "\(engine) \(theme): token colours drawn")
    }
}
#endif
