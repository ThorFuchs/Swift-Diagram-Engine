// SPDX-License-Identifier: Apache-2.0
#if canImport(Plot)
import Diagrams
import Plot
import VectorKit

/// Observable Plot charts with the gradients, the patterns and the shape of marks of a document style.
///
/// Swift-Plot brings its own engine, which reads only the look of the style. Requests whose style has neither
/// fills, marks nor a font that the PDF needs go to it unchanged, so a theme still reaches Plot through the source alone.
@MainActor
public final class PlotStyleEngine: DiagramEngine {
    public nonisolated static var descriptor: DiagramEngineDescriptor { PlotDiagramEngine.descriptor }

    /// A registration that creates an engine with the shared renderer.
    public nonisolated static var registration: DiagramRegistry.Registration {
        DiagramRegistry.Registration(descriptor: descriptor) { PlotStyleEngine() }
    }

    /// A renderer with the font of the style, and with the handwriting in which Plot sets the notebook look.
    private nonisolated static func fonts(for request: DiagramRequest) -> VectorRenderer? {
        StyleFonts.renderer(for: request.style, more: request.style?.look == .notebook ? ["Noteworthy"] : [])
    }

    private let engine: PlotDiagramEngine

    public init(engine: PlotDiagramEngine = PlotDiagramEngine()) { self.engine = engine }

    public func render(_ request: DiagramRequest) async throws -> DiagramArtwork {
        let chart = StyledChart(request)
        let fonts = Self.fonts(for: request)
        guard chart.fills != nil || chart.isChanged || fonts != nil else { return try await engine.render(request) }
        try request.style?.validate()
        do {
            guard chart.fills != nil || fonts != nil else { return try await engine.render(chart.request) }
            let fills = chart.fills, renderer = engine.renderer, vectorRenderer = fonts ?? engine.vectorRenderer
            let artwork = try await Task.detached(priority: Task.currentPriority) {
                let drawing = try renderer.svg(chart.request.source, options: PlotDiagramEngine.options(for: chart.request))
                let svg = fills?.apply(to: drawing.svg) ?? drawing.svg
                return DiagramArtwork(language: request.language, pdf: try vectorRenderer.pdf(from: svg).data, svg: svg,
                                      width: drawing.width, height: drawing.height, engineVersion: Self.descriptor.engineVersion)
            }.value
            try Task.checkCancellation()
            return artwork
        } catch let error as DiagramError {
            throw error.unpositioned(chart.isChanged)
        } catch let error as VectorKitError {
            throw DiagramError.engine("drawing the PDF: \(error)")
        }
    }

    /// Nil for a chart with gradients, patterns or a font of its own, which this engine doesn't keep.
    public func cached(_ request: DiagramRequest) -> Result<DiagramArtwork, DiagramError>? {
        let chart = StyledChart(request)
        guard chart.fills == nil, Self.fonts(for: request) == nil else { return nil }
        return engine.cached(chart.request).map { $0.mapError { $0.unpositioned(chart.isChanged) } }
    }

    public func prewarm() async { await engine.prewarm() }
    public func reset() { engine.reset() }
}
#endif
