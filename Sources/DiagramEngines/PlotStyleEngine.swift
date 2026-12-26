// SPDX-License-Identifier: Apache-2.0
#if canImport(Plot)
import Diagrams
import Plot
import VectorKit

/// Observable Plot charts with the gradients, the patterns and the shape of marks of a document style.
///
/// Swift-Plot brings its own engine, which reads only the look of the style. Requests whose style has neither
/// fills nor marks go to it unchanged, so a theme still reaches Plot through the source alone.
@MainActor
public final class PlotStyleEngine: DiagramEngine {
    public nonisolated static var descriptor: DiagramEngineDescriptor { PlotDiagramEngine.descriptor }

    /// A registration that creates an engine with the shared renderer.
    public nonisolated static var registration: DiagramRegistry.Registration {
        DiagramRegistry.Registration(descriptor: descriptor) { PlotStyleEngine() }
    }

    /// The system fonts and the handwriting font in which Plot sets the notebook look.
    private nonisolated static let notebookFonts = VectorFontSet.coreText(families: VectorFontSet.commonFamilies + ["Noteworthy"])

    private let engine: PlotDiagramEngine

    public init(engine: PlotDiagramEngine = PlotDiagramEngine()) { self.engine = engine }

    public func render(_ request: DiagramRequest) async throws -> DiagramArtwork {
        let chart = StyledChart(request)
        guard chart.fills != nil || chart.isChanged else { return try await engine.render(request) }
        try request.style?.validate()
        do {
            guard let fills = chart.fills else { return try await engine.render(chart.request) }
            let renderer = engine.renderer, vectorRenderer = engine.vectorRenderer
            let artwork = try await Task.detached(priority: Task.currentPriority) {
                let options = PlotDiagramEngine.options(for: chart.request)
                let drawing = try renderer.svg(chart.request.source, options: options)
                var vectorRenderer = vectorRenderer
                if options.look == .notebook { vectorRenderer.fonts = Self.notebookFonts }
                let svg = fills.apply(to: drawing.svg)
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

    /// Nil for a chart with gradients or patterns, which this engine doesn't keep.
    public func cached(_ request: DiagramRequest) -> Result<DiagramArtwork, DiagramError>? {
        let chart = StyledChart(request)
        guard chart.fills == nil else { return nil }
        return engine.cached(chart.request).map { $0.mapError { $0.unpositioned(chart.isChanged) } }
    }

    public func prewarm() async { await engine.prewarm() }
    public func reset() { engine.reset() }
}
#endif
