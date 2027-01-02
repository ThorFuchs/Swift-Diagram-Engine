// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import DiagramEngines
import DiagramPreparation
import DiagramProjection
import DiagramRuntime
import Diagrams
import Foundation
import Testing

/// A diagram document through the runtime, as a code block with the word `diagram` is drawn. The engines record what
/// they get, so the choice of the engine and the style are checked on every platform.
@MainActor
struct DiagramDocumentEngineTests {
    static let sales = """
        {
          "version": 1,
          "source": {
            "columns": { "region": { "order": ["Nord", "Süd"] }, "umsatz": { "unit": "Mio. Euro" } },
            "rows": [ { "region": "Nord", "umsatz": 2.10 }, { "region": "Süd", "umsatz": 1.8 } ]
          },
          "projection": {
            "type": "keyed-measures/bar/vertical-category-column",
            "roles": { "category": "region", "value": "umsatz" }
          }
        }
        """
    static let style = DiagramStyle(fontFamily: "Literata", fontSize: 9, ink: DiagramColor(hex: "#112233"), background: DiagramColor(hex: "#FFF8E7"),
                                    palette: ["#AA0011", "#0055AA", "#227733"].compactMap(DiagramColor.init(hex:)))

    let recorder = Recorder()

    func runtime(_ languages: [String] = ["vega-lite", "observable-plot", "echarts", "swift-charts"]) throws -> DiagramRuntime {
        let registrations = languages.map(recorder.registration)
        return DiagramRuntime(registry: try DiagramRegistry(registrations + [DiagramDocumentEngine.registration(engines: registrations)]),
                              capabilities: DiagramRegistry.standardCapabilities)
    }

    func changed(_ old: String, _ new: String) -> String {
        #expect(Self.sales.contains(old))
        return Self.sales.replacingOccurrences(of: old, with: new)
    }

    func failure(_ source: String, _ runtime: DiagramRuntime? = nil) async throws -> DiagramRenderError {
        let runtime = try runtime ?? self.runtime()
        return try #require(await #expect(throws: DiagramRenderError.self) {
            _ = try await runtime.render(DiagramRequest(language: .diagram, source: source))
        })
    }

    // MARK: - Drawing

    @Test func theFenceDrawsTheDocument() async throws {
        let runtime = try runtime()
        let language = try #require(runtime.registry.language(forFence: "diagram"))
        #expect(language == .diagram && runtime.registry.language(forFileName: "sales.diagram.json") == .diagram)
        let artwork = try await runtime.render(DiagramRequest(language: language, source: Self.sales))
        #expect(artwork.language == .diagram && artwork.svg != nil)
        #expect(artwork.engineVersion == runtime.registry.descriptor(for: .diagram)?.engineVersion)
        let drawn = try #require(recorder.requests.first)
        #expect(recorder.requests.count == 1)
        #expect(drawn.source.contains("Nord") && drawn.source.contains("Mio. Euro") && drawn.appearance == .light)
    }

    @Test func thePreparationIsComputedFirst() async throws {
        let source = changed(#""projection""#, #""prepare": {"version": 1, "steps": [{"pivot": {"groupBy": ["region"], "measures": [{"as": "total", "op": "sum", "column": "umsatz"}]}}]}, "projection""#)
            .replacingOccurrences(of: #""value": "umsatz""#, with: #""value": "total""#)
            .replacingOccurrences(of: #""umsatz": 1.8 }"#, with: #""umsatz": 1.8 }, { "region": "Nord", "umsatz": 0.2 }"#)
        _ = try await runtime().render(DiagramRequest(language: .diagram, source: source))
        #expect(try #require(recorder.requests.first).source.contains("2.3"))
    }

    /// Our own charts come first. The notebook look is drawn by others.
    @Test func ownChartsComeFirstUnlessTheyLeaveSomethingOut() async throws {
        let runtime = try runtime()
        _ = try await runtime.render(DiagramRequest(language: .diagram, source: Self.sales))
        #expect(recorder.requests.last?.language == .swiftCharts)

        var notebook = Self.style
        notebook.look = .notebook
        _ = try await runtime.render(DiagramRequest(language: .diagram, source: Self.sales, style: notebook))
        #expect(recorder.requests.last?.language.id == "observable-plot" && recorder.requests.last?.style?.look == .notebook)
        // Without such an engine the drawing has exact lines.
        _ = try await self.runtime(["swift-charts"]).render(DiagramRequest(language: .diagram, source: Self.sales, style: notebook))
        #expect(recorder.requests.last?.language == .swiftCharts)

        let arrow = changed(#""projection""#, #""annotations": [{"kind": "change", "from": {"region": "Nord"}, "to": {"region": "Süd"}}], "projection""#)
        _ = try await runtime.render(DiagramRequest(language: .diagram, source: arrow))
        #expect(recorder.requests.last?.language == .swiftCharts)

        let refused = try await failure(arrow, self.runtime(["vega-lite"]))
        #expect(refused.description.contains("annotations: vega-lite can't draw change."), "\(refused)")
    }

    // MARK: - Style

    @Test(arguments: ["vega-lite", "observable-plot", "echarts"])
    func theStyleOfTheTextReachesTheRecipe(language: String) async throws {
        _ = try await runtime([language]).render(DiagramRequest(language: .diagram, source: Self.sales, style: Self.style))
        let drawn = try #require(recorder.requests.first)
        #expect(drawn.source.uppercased().contains("#112233"), "ink")
        #expect(drawn.source.contains("Literata") || drawn.style?.fontFamily == "Literata")
        #expect(drawn.style?.ink == Self.style.ink && drawn.style?.palette == Self.style.palette && drawn.style?.fontSize == 9)
        #expect(drawn.appearance == .light)
        // The shape of the theme, for the engine to draw.
        #expect((drawn.style?.marks.radius ?? 0) > 0)
    }

    /// An engine that draws a theme by its name would leave the style out.
    @Test func nativeChartsGetTheStyleInsteadOfAThemeName() async throws {
        let runtime = try runtime(["swift-charts"])
        _ = try await runtime.render(DiagramRequest(language: .diagram, source: Self.sales, style: Self.style))
        #expect(recorder.requests.last?.source.contains("\"theme\"") == false)
        _ = try await runtime.render(DiagramRequest(language: .diagram, source: Self.sales, appearance: .dark))
        #expect(recorder.requests.last?.source.contains("\"theme\": \"midnight\"") == true, "\(recorder.requests.last?.source ?? "")")
        #expect(recorder.requests.last?.appearance == .dark)
    }

    @Test func aThemeInTheDocumentWins() async throws {
        let runtime = try runtime(["vega-lite"])
        let own = changed(#""projection""#, #""style": {"theme": "editorial"}, "projection""#)
        _ = try await runtime.render(DiagramRequest(language: .diagram, source: own, appearance: .dark, style: Self.style))
        let drawn = try #require(recorder.requests.last)
        #expect(!drawn.source.uppercased().contains("#112233") && drawn.appearance == .light)
        let expected = try Projector.bundled().documentStyle(theme: ["theme": "editorial"])
        #expect(drawn.style == expected)
    }

    // MARK: - Mistakes

    @Test func aMistakeNamesItsPlaceInTheDocument() async throws {
        let cases = [
            (changed(#""order": ["Nord", "Süd"]"#, ""), "source.columns.region.order: "),
            (changed(#""unit": "Mio. Euro""#, ""), "source.columns.umsatz.unit: "),
            (changed(#""umsatz": 1.8"#, #""umsatz": "viel""#), "source.rows[1].umsatz: "),
            (changed("vertical-category-column", "no-such-column"), "projection.type: "),
            (changed(#""roles""#, #""rolls""#), "projection.rolls: "),
        ]
        for (source, place) in cases {
            let error = try await failure(source)
            guard case .invalidInput(.parse(let diagnostic)) = error.failure else { Issue.record("\(place): \(error.failure)"); continue }
            #expect(diagnostic.message.contains(place), "\(place): \(diagnostic.message)")
            #expect(error.request.source == source)
        }
        #expect(recorder.requests.isEmpty)
    }

    @Test func textThatIsNotJSONHasALine() async throws {
        let error = try await failure("{\n  \"version\": 1,\n  oops\n}")
        #expect(error.diagnostic?.line == 3, "\(error)")
    }

    /// The document is fine, so a host shows its source and says what is missing.
    @Test func aMissingEngineIsNoMistakeOfTheDocument() async throws {
        let error = try await failure(Self.sales, runtime(["mermaid"]))
        guard case .unavailable = error.failure else { Issue.record("\(error.failure)"); return }
    }

    // MARK: - Version

    @Test func theVersionFollowsTheEngines() {
        func version(_ engine: String) -> String {
            DiagramDocumentEngine.registration(engines: [recorder.registration("vega-lite", version: engine)]).descriptor.engineVersion
        }
        #expect(version("1") == version("1") && version("1") != version("2"))
    }

    @MainActor final class Recorder: DiagramEngine {
        var requests: [DiagramRequest] = []

        nonisolated init() {}

        nonisolated func registration(_ language: String) -> DiagramRegistry.Registration { registration(language, version: "recorder-1") }

        nonisolated func registration(_ language: String, version: String) -> DiagramRegistry.Registration {
            DiagramRegistry.Registration(descriptor: DiagramEngineDescriptor(
                language: DiagramLanguage(id: language)!, displayName: "Recorder", engineVersion: version, upstreamVersion: "1",
                package: "Tests", fenceNames: [language], fileExtensions: [language], sourceFormat: .json, maximumSourceLength: 1 << 20)) { self }
        }

        func render(_ request: DiagramRequest) async throws -> DiagramArtwork {
            requests.append(request)
            return DiagramArtwork(language: request.language, pdf: Data("%PDF".utf8), svg: "<svg/>", width: 1, height: 1, engineVersion: "recorder-1")
        }
    }
}
