// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import DiagramProjection
import Diagrams
import Foundation
import Testing

/// The notebook look as a member of a theme: which requests get it, and what it changes in them.
struct NotebookLookTests {
    private let projector: Projector
    private let theme = ["theme": "editorial", Projector.lookKey: "notebook"]

    init() throws { projector = try .bundled() }

    @Test func rawSourcesTakeTheLookWhereTheirEngineDrawsIt() throws {
        let plot = DiagramLanguage(id: "observable-plot")!
        for language in [DiagramLanguage.mermaid, .plantUML, .vegaLite, .echarts, .g2, plot] {
            let request = try projector.themedRequest(DiagramRequest(language: language, source: "{}"), theme: theme)
            #expect(ThemedSource.drawsNotebook(language), "\(language.id)")
            #expect(request.style?.look == .notebook, "\(language.id)")
            // The font of the theme would take the place of the handwriting.
            #expect(request.style?.fontFamily == nil, "\(language.id)")
            #expect(!request.source.contains("Inter"), "\(language.id): \(request.source)")
            #expect(request.style?.palette.isEmpty == false, "\(language.id): the colours stay")
        }
        for id in ["graphviz", "graph", "map", "composition", "widget", "temporal", "swift-charts", "color", "typography"] {
            let language = DiagramLanguage(id: id)!
            let raw = DiagramRequest(language: language, source: "{}")
            #expect(!ThemedSource.drawsNotebook(language), "\(id)")
            #expect(try projector.themedRequest(raw, theme: theme) == projector.themedRequest(raw, theme: ["theme": "editorial"]), "\(id)")
        }
    }

    @Test func normalIsTheDefaultAndOtherNamesAreRefused() throws {
        #expect(try projector.roles(theme: ["theme": "midnight", "look": "normal"]) == projector.roles(theme: ["theme": "midnight"]))
        #expect(throws: ProjectionError.unknownLook("sketch")) { try projector.roles(theme: ["look": "sketch"]) }
        // The look goes with either profile.
        let classic = try projector.roles(theme: ["theme": "editorial", "profile": "diagram-v1", "look": "notebook"])
        #expect(classic.profile == "diagram-v1" && classic.look == .notebook)
        #expect(try projector.documentStyle(theme: theme).look == .notebook)
    }

    /// Rounded marks have a gradient, which the notebook look would leave plain instead of hatching it.
    @Test(arguments: ["echarts", "vega-lite", "plot"])
    func projectedChartsHavePlainColoursToHatch(engine: String) async throws {
        let selector = try #require(ProfileSelector("keyed-measures/bar/grouped-column"))
        let specimen = try #require(projector.catalog.specimens(for: selector).first)
        func project(_ theme: [String: String]) async throws -> Projection {
            try await projector.project(ProjectionInput(selector: selector, data: specimen.example.data, context: specimen.example.context,
                                                        parameters: specimen.example.parameters, theme: theme), engine: engine)
        }
        let normal = try await project(["theme": "editorial"]), notebook = try await project(theme)
        #expect(normal.request.style?.look == .normal && notebook.request.style?.look == .notebook)
        #expect(!notebook.request.source.lowercased().contains("gradient"), "\(notebook.request.source)")
        #expect(!notebook.request.source.contains("Inter"))
        if engine == "echarts" { #expect(normal.request.source.contains("colorStops")) }
        #expect(!notebook.request.source.contains("colorStops"))
        if engine == "vega-lite" {
            // The line in the colour of the background would hide the drawn outline.
            #expect(normal.request.source.contains("\"strokeWidth\"") && !notebook.request.source.contains("\"strokeWidth\""))
            // Vega-Lite rounds bars by clipping them, which would cut off that outline.
            #expect(normal.request.source.contains("cornerRadius") && !notebook.request.source.contains("cornerRadius"))
        }
        #expect(notebook.leftOut == normal.leftOut)
    }

    /// The parts of a ring have their drawn outlines, not the line in the colour of the background.
    @Test(arguments: ["echarts", "vega-lite"])
    func ringsKeepTheirOutlines(engine: String) async throws {
        let specimen = try #require(projector.catalog.specimen("radial-part-to-whole"))
        func width(_ theme: [String: String]) async throws -> JSONValue? {
            let input = ProjectionInput(selector: specimen.selector, data: specimen.example.data, context: specimen.example.context,
                                        parameters: specimen.example.parameters, theme: theme)
            let source = try JSONValue(json: await projector.project(input, engine: engine).request.source)
            if engine == "echarts" { return source["series"]?.arrayValue?.first?["itemStyle"]?["borderWidth"] }
            return (source["mark"] ?? source["layer"]?.arrayValue?.first?["mark"])?["strokeWidth"]
        }
        #expect(try await width(theme) == .number(0))
        #expect(try await width(["theme": "editorial"]) == .number(2.5))
    }

    /// An engine without the look draws the theme as usual, and the projection says so.
    @Test func anEngineWithoutTheLookIsNamed() async throws {
        let selector = try #require(ProfileSelector("keyed-measures/bar/grouped-column"))
        let specimen = try #require(projector.catalog.specimens(for: selector).first)
        let projection = try await projector.project(ProjectionInput(selector: selector, data: specimen.example.data, context: specimen.example.context,
                                                                     parameters: specimen.example.parameters, theme: theme), engine: "chart-graphics")
        let finding = try #require(projection.leftOut.first { $0.path == "style.look" })
        #expect(finding.effect == .noted && finding.engines.contains("echarts") && !finding.engines.contains("chart-graphics"))
        #expect(projection.request.style?.look == .normal && projection.style.look == nil)
    }

    @Test func aDocumentKeepsTheLook() throws {
        let selector = try #require(ProfileSelector("keyed-measures/bar/grouped-column"))
        let specimen = try #require(projector.catalog.specimens(for: selector).first)
        let document = try DiagramDocument(parsing: DiagramDocument(example: specimen, style: theme).text())
        #expect(document.style == theme)
        #expect(try projector.resolve(document).input.theme == theme)
    }
}
