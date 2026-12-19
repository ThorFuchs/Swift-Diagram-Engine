// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import DiagramEngines
import DiagramProjection
import DiagramRuntime
import Diagrams
import Foundation
import JSON
import Testing

private let projectorResult = Result { try Projector.bundled() }

/// Reference path 2: typed data through catalogue, schema validation, recipe
/// and style projection, then through the same runtime and registry as a
/// raw source.
@MainActor
@Suite(.serialized)
struct ProjectedDataPathTests {
    static let selector = ProfileSelector("keyed-measures/bar/grouped-column")!
    let projector: Projector

    init() throws {
        projector = try projectorResult.get()
    }

    func input(theme: String) throws -> ProjectionInput {
        let specimen = try #require(projector.catalog.specimens(for: Self.selector).first)
        return ProjectionInput(selector: Self.selector, data: specimen.example.data, context: specimen.example.context,
                               parameters: specimen.example.parameters, theme: ["theme": theme])
    }

    /// The projected request, checked before anything renders it.
    @Test(arguments: ["vega-lite", "echarts", "plot"], ["editorial", "midnight"])
    func projectsACheckedRequest(engine: String, theme: String) async throws {
        let projection = try await projector.project(input(theme: theme), engine: engine)
        let request = projection.request
        let expectedLanguage = engine == "plot" ? "observable-plot" : engine
        #expect(request.language.id == expectedLanguage)
        #expect(request.appearance == (theme == "midnight" ? .dark : .light))
        #expect(request.chartSize == DiagramSize(width: 640, height: 360), "parameter defaults filled in")
        // The source is one JSON document; Swift-JSON reads it exactly.
        let document = try JSON.parse(request.source)
        #expect(document.objectValue != nil)
        for label in ["North", "South", "Direct", "Partner"] {
            #expect(request.source.contains("\"\(label)\""), "\(engine): \(label)")
        }
        #expect(request.source.contains(projection.style.palette[0]), "\(engine) \(theme): palette")
        #expect(request.source.contains(projection.style.background), "\(engine) \(theme): background")
    }

    /// The same projected request, through the same runtime path as raw
    /// sources: dimensions, PDF, SVG labels and palette.
    #if canImport(Darwin)
    @Test(arguments: ["vega-lite", "echarts", "plot"], ["editorial", "midnight"])
    func rendersThroughTheSameRegistry(engine: String, theme: String) async throws {
        let runtime = DiagramRuntime.standard()
        let projection = try await projector.project(input(theme: theme), engine: engine)
        guard case .available = runtime.availability(of: projection.request.language) else {
            #expect(DiagramPlatform.current == .visionOS && engine == "plot", "only Plot is left out, on visionOS")
            return
        }
        let artwork = try await runtime.render(projection.request)
        #expect(artwork.width == 640 && artwork.height == 360, "\(engine) \(theme): requested outer size")
        #expect(artwork.pdf.starts(with: Data("%PDF".utf8)))
        let svg = try #require(artwork.svg)
        #expect(svg.contains("North") && svg.contains("Partner"), "\(engine) \(theme): labels drawn")
        #expect(svg.uppercased().contains(projection.style.palette[0]), "\(engine) \(theme): token colours drawn")
        Evidence.record("projected grouped-column \(engine) \(theme)", artwork)
    }
    #endif

    /// Repeated input hits the cache; a theme change projects another source
    /// and misses it.
    @Test func themeChangesMissTheCache() async throws {
        let backend = RecordingEngine()
        let runtime = DiagramRuntime(registry: try DiagramRegistry([
            DiagramRegistry.Registration(descriptor: RecordingEngine.descriptor) { backend },
        ]))
        let editorial = try await projector.project(input(theme: "editorial"), engine: "vega-lite").request
        let midnight = try await projector.project(input(theme: "midnight"), engine: "vega-lite").request
        _ = try await runtime.render(editorial)
        _ = try await runtime.render(editorial)
        _ = try await runtime.render(midnight)
        #expect(runtime.statistics.cacheHits == 1)
        #expect(runtime.statistics.renders == 2)
        #expect(backend.sources == [editorial.source, midnight.source])
    }

    /// An invalid payload never reaches a backend; the violation names the
    /// field.
    @Test func invalidPayloadsStopBeforeProjection() async throws {
        var bad = try input(theme: "editorial")
        bad.data = .array([.object(["category": .string("North"), "segment": .string("Direct")])])
        await #expect(throws: ProjectionError.self) { try await projector.project(bad, engine: "vega-lite") }
        do {
            _ = try await projector.project(bad, engine: "vega-lite")
        } catch ProjectionError.invalidPayload(let violations) {
            #expect(violations.contains { $0.path.hasPrefix("data[0]") }, "\(violations)")
        }
    }
}

/// Records what reaches the backend for the Vega-Lite language.
@MainActor
final class RecordingEngine: DiagramEngine {
    static let descriptor = DiagramEngineDescriptor(
        language: .vegaLite, displayName: "Recording", engineVersion: "recording-1", upstreamVersion: "1",
        package: "Tests", fenceNames: ["vega-lite"], fileExtensions: ["vl.json"], sourceFormat: .json,
        maximumSourceLength: 1 << 20)
    var sources: [String] = []

    func render(_ request: DiagramRequest) async throws -> DiagramArtwork {
        sources.append(request.source)
        return DiagramArtwork(language: request.language, pdf: Data("%PDF".utf8), svg: "<svg/>", width: 640,
                              height: 360, engineVersion: Self.descriptor.engineVersion)
    }
}
