// SPDX-License-Identifier: Apache-2.0
import DiagramEngines
import DiagramRuntime
import Diagrams
import Foundation
import Testing

/// Reference path 1: a raw source and its language, through the standard
/// registry and the runtime, without catalogue or template.
@MainActor
@Suite(.serialized)
struct RawSourcePathTests {
    nonisolated static let flowchart = "flowchart LR\n  A --> B"
    nonisolated static let sequence = "@startuml\nAlice -> Bob: Light\n@enduml"

    #if canImport(Darwin)
    @Test func rendersAMermaidFlowchart() async throws {
        let runtime = DiagramRuntime.standard()
        let request = DiagramRequest(language: .mermaid, source: Self.flowchart)
        #expect(runtime.registry.language(forFence: "mermaid") == .mermaid)
        let artwork = try await runtime.render(request)
        #expect(artwork.language == .mermaid)
        #expect(artwork.width > 20 && artwork.height > 10)
        #expect(artwork.pdf.starts(with: Data("%PDF".utf8)))
        let svg = try #require(artwork.svg)
        #expect(svg.contains(">A<") && svg.contains(">B<"), "both node labels drawn")
        #expect(artwork.engineVersion == runtime.registry.descriptor(for: .mermaid)?.engineVersion)
        Evidence.record("raw mermaid", artwork)

        _ = try await runtime.render(request)
        #expect(runtime.statistics.cacheHits == 1)
        _ = try await runtime.render(DiagramRequest(language: .mermaid, source: Self.flowchart, appearance: .dark))
        #expect(runtime.statistics.renders == 2, "appearance is part of the key")
    }
    #endif

    #if os(macOS) || os(iOS)
    @Test func rendersAPlantUMLSequence() async throws {
        let runtime = DiagramRuntime.standard()
        let artwork = try await runtime.render(DiagramRequest(language: .plantUML, source: Self.sequence))
        #expect(artwork.width > 20 && artwork.height > 10)
        #expect(!artwork.pdf.isEmpty)
        let svg = try #require(artwork.svg)
        #expect(svg.contains("Alice") && svg.contains("Bob") && svg.contains("Light"))
        Evidence.record("raw plantuml", artwork)
    }
    #endif

    #if os(macOS) || os(iOS)
    @Test func rendersATemporalMonthGridAndRejectsUnknownKeys() async throws {
        let runtime = DiagramRuntime.standard()
        let temporal = DiagramLanguage(id: "temporal")!
        #expect(runtime.registry.language(forFileName: "december.temporal.json") == temporal)
        let artwork = try await runtime.render(DiagramRequest(language: temporal, source: Samples.raw["temporal"]!))
        #expect(artwork.width == 640 && (240...480).contains(artwork.height), "as high as its content")
        #expect(artwork.svg?.contains("2026-12-16") == true, "highlighted day carries its date")
        Evidence.record("raw temporal", artwork)
        let broken = DiagramRequest(language: temporal,
                                    source: #"{"profile": "calendar.month-grid", "period": "2026-12", "colour": "red"}"#)
        do {
            _ = try await runtime.render(broken)
            Issue.record("unknown key accepted")
        } catch let error as DiagramRenderError {
            guard case .invalidInput(.parse) = error.failure else { Issue.record("\(error.failure)"); return }
            #expect(error.request == broken)
        }
    }

    @Test func rendersAMonthSheetAndRejectsAnUnknownBandRatio() async throws {
        let runtime = DiagramRuntime.standard()
        let temporal = DiagramLanguage(id: "temporal")!
        let sheet = #"{"profile": "calendar.sheet-month", "period": "2027-03", "locale": "de_DE", "theme": "editorial", "size": {"width": 420, "height": 600}, "sheet": {"preset": "month-compact", "decoration": {"band": {"ratio": "3:1"}}}, "highlight": {"days": ["2027-03-20"]}}"#
        let artwork = try await runtime.render(DiagramRequest(language: temporal, source: sheet))
        #expect(artwork.width == 420 && artwork.height == 600)
        #expect(artwork.engineVersion == runtime.registry.descriptor(for: temporal)?.engineVersion)
        Evidence.record("raw temporal sheet", artwork)
        let broken = DiagramRequest(language: temporal, source: #"{"profile": "calendar.sheet-month", "period": "2026-12", "sheet": {"decoration": {"band": {"ratio": "2:1"}}}}"#)
        do {
            _ = try await runtime.render(broken)
            Issue.record("band ratio 2:1 accepted")
        } catch let error as DiagramRenderError {
            let diagnostic = try #require(error.diagnostic, "\(error.failure)")
            #expect(diagnostic.message.contains("/sheet/decoration/band/ratio"))
        }
    }

    @Test func rendersAColourVisionPreviewAtItsFrameAndTheChartSize() async throws {
        let runtime = DiagramRuntime.standard()
        let color = DiagramLanguage(id: "color")!
        #expect(runtime.registry.language(forFileName: "vision.color.json") == color)
        #expect(runtime.registry.descriptor(for: color)?.supportsDarkAppearance == false)
        let source = Samples.raw["color"]!
        let artwork = try await runtime.render(DiagramRequest(language: color, source: source))
        #expect(artwork.width == 780 && (100...560).contains(artwork.height), "frame of the source, as high as its content")
        #expect(!artwork.pdf.isEmpty)
        #expect(artwork.svg?.contains("Ocean Blue") == true, "swatch name is a label")
        Evidence.record("raw color", artwork)
        let resized = try await runtime.render(DiagramRequest(language: color, source: source,
                                                              chartSize: DiagramSize(width: 900, height: 600)))
        #expect(resized.width == 900 && (100...600).contains(resized.height), "chart size replaces the frame")
        let broken = DiagramRequest(language: color, source: #"{"context": {"swatches": []}, "request": {"schemaVersion": 1}}"#)
        do {
            _ = try await runtime.render(broken)
            Issue.record("incomplete request accepted")
        } catch let error as DiagramRenderError {
            guard case .invalidInput(.parse) = error.failure else { Issue.record("\(error.failure)"); return }
        }
    }

    @Test func rendersAMapAtItsFrameOrTheChartSize() async throws {
        let runtime = DiagramRuntime.standard()
        let map = DiagramLanguage(id: "map")!
        #expect(runtime.registry.language(forFileName: "kenya.map.json") == map)
        #expect(runtime.registry.language(forFence: "map") == map)
        #expect(runtime.registry.descriptor(for: map)?.supportsDarkAppearance == false)
        let artwork = try await runtime.render(DiagramRequest(language: map, source: Samples.raw["map"]!))
        #expect(artwork.width == 480 && artwork.height == 480, "frame of the document")
        #expect(!artwork.pdf.isEmpty && artwork.svg != nil)
        // Any release that Package.swift accepts, with the data it drew.
        #expect(artwork.engineVersion.hasPrefix("swift-cartography-") && artwork.engineVersion.contains("+natural-earth"))
        Evidence.record("raw map", artwork)
        let world = #"{"schemaVersion": 1, "preset": {"id": "S02", "version": 1}}"#
        let sized = try await runtime.render(DiagramRequest(language: map, source: world,
                                                            chartSize: DiagramSize(width: 900, height: 450)))
        #expect(sized.width == 900 && sized.height == 450, "chart size without a frame")
        let broken = DiagramRequest(language: map, source: #"{"schemaVersion": 1, "preset": {"id": "S99", "version": 1}}"#)
        do {
            _ = try await runtime.render(broken)
            Issue.record("unknown preset accepted")
        } catch let error as DiagramRenderError {
            guard case .invalidInput(.parse) = error.failure else { Issue.record("\(error.failure)"); return }
        }
    }
    #endif

    /// Without the Mermaid registration the runtime still knows the backend
    /// from its capability, so it reports a missing backend, keeps the
    /// source and never calls the input invalid.
    @Test func aMissingRegistrationIsACapabilityDiagnostic() async throws {
        let registrations = DiagramRegistry.standardRegistrations.filter { $0.descriptor.language != .mermaid }
        let runtime = DiagramRuntime(registry: try DiagramRegistry(registrations),
                                     capabilities: DiagramRegistry.standardCapabilities)
        let request = DiagramRequest(language: .mermaid, source: Self.flowchart)
        let expected: DiagramUnavailability = DiagramPlatform.current == .linux
            ? .unsupportedPlatform(current: .linux, supported: [.macOS, .iOS, .visionOS])
            : .notLinked(package: "Swift-Mermaid")
        do {
            _ = try await runtime.render(request)
            Issue.record("rendered without a registration")
        } catch let error as DiagramRenderError {
            #expect(error.failure == .unavailable(.mermaid, expected))
            #expect(error.request == request, "original request and source preserved")
            #expect(error.request.source == "flowchart LR\n  A --> B")
            #expect(error.diagnostic == nil)
        }
        #expect(runtime.statistics.unavailable == 1)
    }

    /// The declared capabilities agree with the backends this build links.
    @Test func capabilitiesMatchTheLinkedBackends() {
        let registry = DiagramRegistry.standard()
        let capabilities = DiagramRegistry.standardCapabilities
        #expect(Set(capabilities.map(\.language)).count == capabilities.count)
        for descriptor in registry.descriptors {
            let capability = capabilities.first { $0.language == descriptor.language }
            #expect(capability != nil, "\(descriptor.language) has a capability")
            #expect(capability?.isLinked() == true, "\(descriptor.language) linked here")
            #expect(capability?.supportsDarkAppearance == descriptor.supportsDarkAppearance, "\(descriptor.language)")
            #expect(capability?.sourceFormat == descriptor.sourceFormat, "\(descriptor.language)")
            #expect(capability?.package == descriptor.package, "\(descriptor.language)")
        }
        for capability in capabilities where capability.isLinked() {
            #expect(registry.descriptor(for: capability.language) != nil, "\(capability.language) registered")
        }
        Evidence.note("capabilities \(DiagramPlatform.current): linked "
            + registry.descriptors.map { "\($0.language)=\($0.engineVersion)" }.joined(separator: ", "))
    }

    #if canImport(Darwin)
    /// Draws a sample in every linked backend and checks the declared
    /// outputs against the artwork.
    @Test func everyLinkedBackendDeliversItsDeclaredOutputs() async throws {
        let runtime = DiagramRuntime.standard()
        for capability in runtime.capabilities where capability.isLinked() {
            guard let source = Samples.raw[capability.language.id] else {
                Issue.record("no sample for \(capability.language)")
                continue
            }
            let artwork = try await runtime.render(DiagramRequest(language: capability.language, source: source))
            #expect(!artwork.pdf.isEmpty, "\(capability.language) PDF")
            #expect((artwork.svg != nil) == capability.outputs.contains(.svg), "\(capability.language) SVG")
            Evidence.record("matrix \(capability.language)", artwork)
        }
    }
    #endif
}

enum Samples {
    static let raw: [String: String] = [
        "mermaid": RawSourcePathTests.flowchart,
        "plantuml": RawSourcePathTests.sequence,
        "graphviz": "digraph G { source -> parse -> render }",
        "vega-lite": #"{"data": {"values": [{"a": "A", "b": 28}, {"a": "B", "b": 55}]}, "mark": "bar", "encoding": {"x": {"field": "a", "type": "nominal"}, "y": {"field": "b", "type": "quantitative"}}}"#,
        "echarts": #"{"xAxis": {"data": ["Mon", "Tue"]}, "yAxis": {}, "series": [{"type": "bar", "data": [5, 20]}]}"#,
        "g2": #"{"type": "interval", "data": [{"genre": "Sports", "sold": 275}], "encode": {"x": "genre", "y": "sold"}}"#,
        "observable-plot": #"{"marks": [{"mark": "barY", "data": [{"a": "A", "b": 28}], "options": {"x": "a", "y": "b"}}]}"#,
        "widget": #"<Card size="sm"><Title value="Quarterly review" size="sm"/></Card>"#,
        "color": ##"{"context":{"swatches":[{"id":"ocean","name":"Ocean Blue","color":{"space":"srgb","components":[0.12156862745098039,0.3215686274509804,0.5294117647058824]},"source":{"kind":"author","encoding":"hex-srgb","text":"#1F5287"}},{"id":"sage","name":"Sage","color":{"space":"srgb","components":[0.6392156862745098,0.6980392156862745,0.6039215686274509]},"source":{"kind":"author","encoding":"hex-srgb","text":"#A3B29A"}},{"id":"terra","name":"Terracotta","color":{"space":"srgb","components":[0.7568627450980392,0.4823529411764706,0.3764705882352941]},"source":{"kind":"author","encoding":"hex-srgb","text":"#C17B60"}},{"id":"gold","name":"Golden","color":{"space":"srgb","components":[0.8509803921568627,0.6745098039215687,0.32941176470588235]},"source":{"kind":"author","encoding":"hex-srgb","text":"#D9AC54"}}]},"request":{"schemaVersion":1,"profile":"color-vision-preview","input":{"kind":"visionPreview","swatches":["ocean","terra","sage","gold"],"model":{"id":"machado-oliveira-fernandes-2009","revision":"reference-paper-2009","workingSpace":"srgb","outputPolicy":"qualified-preview-only"},"modes":[{"kind":"original"},{"kind":"protan","severity":1},{"kind":"deutan","severity":1},{"kind":"tritan","severity":1}]},"frame":{"width":780,"height":560,"unit":"pt","padding":24},"parameters":{"layout":"rows","labelFields":["name","mode"],"showMode":true}}}"##,
        "map": #"{"schemaVersion": 1, "preset": {"id": "S09", "version": 1}, "subject": {"kind": "features", "refs": [{"kind": "admin0", "namespace": "iso3166-1:alpha3", "value": "KEN"}]}, "frame": {"width": 480, "height": 480}}"#,
        "temporal": #"{"profile": "calendar.month-grid", "period": "2026-12", "locale": "de_DE", "highlight": {"days": ["2026-12-16"]}}"#,
        "typography": #"{"profile": "typography.geometry.glyph-anatomy", "data": {"font": {"ref": "sans.source", "sha256": "08df266400933d3178d081a45f94a08814c3e55b4b7dd2e0ff69cb1329f13ab6", "faceIndex": 0}, "glyph": "U+0067"}, "properties": {"emSize": 320, "showCodepoints": true}}"#,
        "composition": #"{"schemaVersion": 1, "profile": "composition.scalar-card", "input": {"title": "Employees", "value": 1280}, "parameters": {}, "frame": {"width": 320, "height": 200, "unit": "pt", "padding": 12}}"#,
        "swift-charts": #"{"selector": "keyed-measures/bar/vertical-category-column", "data": [{"category": "North", "value": 12}, {"category": "South", "value": 18}], "context": {"unit": "items", "categoryOrder": ["North", "South"]}}"#,
        "graph": #"{"selector": "trees/mindmap/mindmap", "data": [{"node": "Garden"}, {"node": "Plants", "parent": "Garden"}, {"node": "Tools", "parent": "Garden"}]}"#,
        "diagram": #"{"version": 1, "source": {"columns": {"region": {"order": ["North", "South"]}, "sales": {"unit": "items"}}, "rows": [{"region": "North", "sales": 12.5}, {"region": "South", "sales": 18}]}, "projection": {"type": "keyed-measures/bar/vertical-category-column", "roles": {"category": "region", "value": "sales"}}}"#,
    ]
}

/// Lines the as-built note quotes; printed into the test log.
enum Evidence {
    static func record(_ label: String, _ artwork: DiagramArtwork) {
        note("\(label): \(artwork.engineVersion) \(artwork.width)x\(artwork.height) pt, pdf \(artwork.pdf.count) B, "
            + "svg \(artwork.svg.map { "\($0.utf8.count) B" } ?? "none")")
    }

    static func note(_ line: String) {
        print("EVIDENCE \(line)")
    }
}
