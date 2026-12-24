// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import DiagramEngines
import DiagramProjection
import DiagramRuntime
import Diagrams
import Foundation
import Testing

private let projectorResult = Result { try Projector.bundled(profile: .v1) }

/// One theme through both inputs: a raw Mermaid source with the document
/// style, and the projected grouped-column specimen, over one registry.
@MainActor
@Suite(.serialized)
struct DocumentThemeTests {
    nonisolated static let flowchart = "flowchart LR\n  A[Draft] -->|approved| B[Published]\n"
    nonisolated static let themes = ["editorial", "midnight"]
    let projector: Projector

    init() throws {
        projector = try projectorResult.get()
    }

    func raw(_ theme: String, source: String = Self.flowchart) throws -> DiagramRequest {
        try projector.themedRequest(DiagramRequest(language: .mermaid, source: source), theme: ["theme": theme])
    }

    func projected(_ theme: String) async throws -> Projection {
        let selector = try #require(ProfileSelector("keyed-measures/bar/grouped-column"))
        let specimen = try #require(projector.catalog.specimens(for: selector).first)
        return try await projector.project(
            ProjectionInput(selector: selector, data: specimen.example.data, context: specimen.example.context,
                            parameters: specimen.example.parameters, theme: ["theme": theme]),
            engine: "vega-lite")
    }

    /// The recipe keeps the token's 16 CSS pixels; the document style of both
    /// requests carries 12 points, converted once.
    @Test(arguments: themes)
    func sixteenPixelsBecomeTwelvePointsOnce(theme: String) async throws {
        let label = try #require(projector.resolver.resolve(context: ["theme": theme])
            .typography("component.axisLabel.typography"))
        #expect(label.fontSize == 16)

        let projection = try await projected(theme)
        #expect(projection.style.fontSize == 16)
        let source = try JSONValue(json: projection.request.source)
        #expect(source["config"]?["axis"]?["labelFontSize"]?.numberValue == 16)
        #expect(source["config"]?["legend"]?["labelFontSize"]?.numberValue == 16)

        let request = try raw(theme)
        #expect(request.source == Self.flowchart)
        #expect(request.style?.fontSize == 12)
        #expect(request.style == projection.request.style)
        #expect(request.appearance == projection.request.appearance)
    }

    /// A style that is already in points reaches the backend as given.
    @Test func resolvedPointsStayUnchanged() async throws {
        let backend = RequestRecorder()
        let runtime = DiagramRuntime(registry: try backend.registry())
        for points in [12.0, 10.5, 9.375] {
            let style = DiagramStyle(fontFamily: "Source Sans 3", fontSize: points)
            let stored = try JSONDecoder().decode(DiagramStyle.self, from: JSONEncoder().encode(style))
            _ = try await runtime.render(DiagramRequest(language: .mermaid, source: Self.flowchart, style: stored))
            #expect(backend.requests.last?.style == style)
        }
        #expect(runtime.statistics.renders == 3)
    }

    /// Both inputs share registry and cache: equal requests hit, a theme
    /// change misses, and so does a change of the style alone.
    @Test func themeAndStyleArePartOfTheCacheKey() async throws {
        let backend = RequestRecorder()
        let runtime = DiagramRuntime(registry: try backend.registry())
        var requests: [DiagramRequest] = []
        for theme in Self.themes {
            requests.append(try raw(theme))
            requests.append(try await projected(theme).request)
        }
        for request in requests + requests { _ = try await runtime.render(request) }
        #expect(backend.requests == requests)
        #expect(runtime.statistics.renders == 4 && runtime.statistics.cacheHits == 4)

        var larger = requests[0]
        larger.style?.fontSize = 13
        _ = try await runtime.render(larger)
        #expect(runtime.statistics.renders == 5)
    }

    /// Labels read at WCAG AA for text (4.5:1), series colours at 3:1 for graphics.
    @Test(arguments: themes)
    func themeColoursKeepTheirContrast(theme: String) throws {
        let style = try #require(raw(theme).style)
        let background = try #require(style.background)
        #expect(Self.contrast(try #require(style.ink), background) >= 4.5)
        #expect(style.palette.count == 3)
        for color in style.palette { #expect(Self.contrast(color, background) >= 3, "\(color)") }
    }

    #if canImport(Darwin)
    /// The styled flowchart as Mermaid draws it: labels, theme colours and 16 CSS pixels.
    @Test(arguments: themes)
    func mermaidDrawsTheTheme(theme: String) async throws {
        let request = try raw(theme)
        let style = try #require(request.style)
        let artwork = try await DiagramRuntime.standard().render(request)
        #expect(artwork.pdf.starts(with: Data("%PDF".utf8)))
        let svg = try #require(artwork.svg)
        for label in ["Draft", "approved", "Published"] { #expect(svg.contains(label), "\(label)") }
        #expect(svg.contains("font-size:16px"), "12 pt are 16 CSS px, not 12 or 21.3")
        #expect(Self.shows(try #require(style.ink), in: svg), "ink")
        #expect(Self.shows(try #require(style.accent), in: svg), "node border")
        Evidence.record("themed mermaid \(theme)", artwork)
    }

    /// What the source sets itself wins over the document style, which fills in the rest.
    @Test func sourceOverridesWin() async throws {
        let runtime = DiagramRuntime.standard()
        let flowchart = Self.flowchart + "  style B fill:#AA0011,color:#FFFFFF\n"
        let mermaid = try #require(try await runtime.render(raw("midnight", source: flowchart)).svg)
        #expect(Self.shows(DiagramColor(red: 0xAA, green: 0x00, blue: 0x11), in: mermaid))

        let chart = ##"{"data": {"values": [{"a": "A", "b": 28}]}, "mark": "bar", "encoding": {"x": {"field": "a", "type": "nominal", "axis": {"labelColor": "#AA0011"}}, "y": {"field": "b", "type": "quantitative"}}}"##
        let request = try projector.themedRequest(DiagramRequest(language: .vegaLite, source: chart),
                                                  theme: ["theme": "midnight"])
        let vega = try #require(try await runtime.render(request).svg)
        #expect(Self.shows(DiagramColor(red: 0xAA, green: 0x00, blue: 0x11), in: vega))
    }

    /// Colours in a specification's top-level `config` and its `background` win; the style fills in the rest,
    /// unless the host locks the theme.
    @Test func vegaLiteConfigWinsOverTheStyle() async throws {
        let chart = ##"{"background": "#FFF7E6", "data": {"values": [{"a": "A", "b": 28}]}, "mark": "bar", "encoding": {"x": {"field": "a", "type": "nominal"}, "y": {"field": "b", "type": "quantitative"}}, "config": {"axis": {"labelColor": "#AA0011"}, "bar": {"color": "#0055AA"}}}"##
        let request = try projector.themedRequest(DiagramRequest(language: .vegaLite, source: chart),
                                                  theme: ["theme": "midnight"])
        let own = [DiagramColor(red: 0xFF, green: 0xF7, blue: 0xE6), DiagramColor(red: 0xAA, green: 0x00, blue: 0x11),
                   DiagramColor(red: 0x00, green: 0x55, blue: 0xAA)]
        let style = try #require(request.style)

        let svg = try #require(try await DiagramRuntime.standard().render(request).svg)
        for color in own { #expect(Self.shows(color, in: svg), "\(color)") }
        #expect(Self.shows(try #require(style.ink), in: svg), "axis titles, which the config leaves open")
        #expect(!Self.shows(try #require(style.background), in: svg))

        let locked = try #require(try await VegaLiteDiagramEngine(lockTheme: true).render(request).svg)
        #expect(!Self.shows(own[0], in: locked) && !Self.shows(own[1], in: locked))
        #expect(Self.shows(try #require(style.background), in: locked))
    }
    #endif

    static func shows(_ color: DiagramColor, in svg: String) -> Bool {
        let text = svg.lowercased().filter { $0 != " " }
        return text.contains(color.opaqueHex.lowercased())
            || text.contains("rgb(\(color.red),\(color.green),\(color.blue))")
    }

    static func contrast(_ a: DiagramColor, _ b: DiagramColor) -> Double {
        func luminance(_ color: DiagramColor) -> Double {
            func linear(_ byte: UInt8) -> Double {
                let c = Double(byte) / 255
                return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear(color.red) + 0.7152 * linear(color.green) + 0.0722 * linear(color.blue)
        }
        let (x, y) = (luminance(a), luminance(b))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }
}

/// Stands in for Mermaid and Vega-Lite and keeps the requests it gets.
@MainActor
private final class RequestRecorder: DiagramEngine {
    var requests: [DiagramRequest] = []

    func registry() throws -> DiagramRegistry {
        try DiagramRegistry([DiagramLanguage.mermaid, .vegaLite].map { language in
            DiagramRegistry.Registration(descriptor: DiagramEngineDescriptor(
                language: language, displayName: "Recorder", engineVersion: "recorder-1", upstreamVersion: "1",
                package: "Tests", fenceNames: [language.id], fileExtensions: [language.id], sourceFormat: .text,
                maximumSourceLength: 1 << 20)) { self }
        })
    }

    func render(_ request: DiagramRequest) async throws -> DiagramArtwork {
        requests.append(request)
        return DiagramArtwork(language: request.language, pdf: Data("%PDF".utf8), svg: "<svg/>", width: 1, height: 1,
                              engineVersion: "recorder-1")
    }
}
