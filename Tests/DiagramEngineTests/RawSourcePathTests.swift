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
        #expect(artwork.width == 800 && artwork.height == 480)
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
        "temporal": #"{"profile": "calendar.month-grid", "period": "2026-12", "locale": "de_DE", "highlight": {"days": ["2026-12-16"]}}"#,
        "composition": #"{"schemaVersion": 1, "profile": "composition.scalar-card", "input": {"title": "Employees", "value": 1280}, "parameters": {}, "frame": {"width": 320, "height": 200, "unit": "pt", "padding": 12}}"#,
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
