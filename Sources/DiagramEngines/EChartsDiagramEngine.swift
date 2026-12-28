// SPDX-License-Identifier: Apache-2.0
// The engine is linked on Apple platforms only (see Package.swift).
#if canImport(ECharts)
import CoreGraphics
import Diagrams
import ECharts
import VectorKit

/// Apache ECharts option objects through Swift-ECharts' JavaScriptCore engine.
@MainActor
public final class EChartsDiagramEngine: DiagramEngine {
    public nonisolated static let descriptor = DiagramEngineDescriptor(
        language: .echarts, displayName: "ECharts",
        engineVersion: EChartsRenderer.engineVersion, upstreamVersion: EChartsRenderer.echartsVersion,
        package: "Swift-ECharts", fenceNames: ["echarts"], fileExtensions: ["echarts.json"],
        sourceFormat: .json, maximumSourceLength: EChartsRenderer.maximumSourceLength)

    /// A registration that creates an engine with the shared renderer.
    public nonisolated static var registration: DiagramRegistry.Registration {
        DiagramRegistry.Registration(descriptor: descriptor) { EChartsDiagramEngine() }
    }

    /// The size a chart is drawn at when neither the request nor the option
    /// object sets one.
    public nonisolated static let defaultChartSize = DiagramSize(width: 640, height: 400)

    /// The renderer that draws.
    public let renderer: EChartsRenderer

    public init(renderer: EChartsRenderer = .shared) {
        self.renderer = renderer
    }

    func options(for request: DiagramRequest) -> EChartsOptions {
        var options = themedOptions(for: request)
        options.look = request.style?.look ?? .normal
        return options
    }

    private func themedOptions(for request: DiagramRequest) -> EChartsOptions {
        let size = request.chartSize ?? Self.defaultChartSize
        guard let style = request.style, !style.isEmptyApartFromLook else {
            return EChartsOptions(width: size.width, height: size.height,
                                  theme: request.appearance == .dark ? .dark : .default, idPrefix: request.idPrefix)
        }
        // The document style on ECharts' default theme: palette, text, axes
        // and a faint grid in the line color.
        let paper = style.paper(for: request.appearance)
        let colors = EChartsThemeColors(
            palette: style.palette.map(\.hex), background: style.background?.hex, text: style.ink?.hex,
            axis: style.lineColor?.hex,
            grid: style.lineColor.map { DiagramStyle.mix($0, into: paper, amount: 0.35).hex })
        return EChartsOptions(width: size.width, height: size.height, theme: .custom(colors),
                              fontFamily: style.cssFontFamily, idPrefix: request.idPrefix)
    }

    /// The renderer for the PDF with the fonts of the style and of its look, or nil when the default one has them.
    private nonisolated static func fonts(for request: DiagramRequest) -> VectorRenderer? {
        StyleFonts.renderer(for: request.style, more: request.style?.notebookFonts ?? [])
    }

    public func render(_ request: DiagramRequest) async throws -> DiagramArtwork {
        try request.style?.validate()
        let chart = StyledChart(request)
        let options = options(for: chart.request)
        do {
            let artwork: Artwork
            let fonts = Self.fonts(for: request)
            if chart.fills != nil || fonts != nil {
                let source = chart.request.source, fills = chart.fills, renderer = renderer
                artwork = try await Task.detached(priority: Task.currentPriority) {
                    let drawing = try renderer.svg(source, options: options)
                    let svg = fills?.apply(to: drawing) ?? drawing
                    return Artwork(pdf: try (fonts ?? VectorRenderer()).pdf(from: svg).data, svg: svg,
                                   size: CGSize(width: options.width, height: options.height))
                }.value
                try Task.checkCancellation()
            } else {
                artwork = try await renderer.render(chart.request.source, options: options)
            }
            return DiagramArtwork(language: request.language, pdf: artwork.pdf, svg: artwork.svg,
                                  width: artwork.size.width, height: artwork.size.height,
                                  baseline: artwork.baseline, engineVersion: artwork.engineVersion)
        } catch let error as EChartsError {
            throw DiagramError(error).unpositioned(chart.isChanged)
        } catch let error as VectorKitError {
            throw DiagramError.engine(String(describing: error))
        }
    }

    /// Nil for a chart with gradients, patterns or a font of its own, which this engine doesn't keep.
    public func cached(_ request: DiagramRequest) -> Result<DiagramArtwork, DiagramError>? {
        let chart = StyledChart(request)
        guard chart.fills == nil, Self.fonts(for: request) == nil else { return nil }
        return renderer.cached(chart.request.source, options: options(for: chart.request)).map { result in
            result.map { artwork in
                DiagramArtwork(language: request.language, pdf: artwork.pdf, svg: artwork.svg,
                               width: artwork.size.width, height: artwork.size.height,
                               baseline: artwork.baseline, engineVersion: artwork.engineVersion)
            }.mapError { DiagramError(any: $0).unpositioned(chart.isChanged) }
        }
    }

    public func prewarm() async { await renderer.prewarm() }
    public func reset() { renderer.reset() }
}

extension DiagramError {
    init(_ error: EChartsError) {
        switch error {
        case .parse(let diagnostic):
            self = .parse(DiagramDiagnostic(message: diagnostic.message, line: diagnostic.line,
                                            column: diagnostic.column, utf16Offset: diagnostic.utf16Offset))
        case .tooLong: self = .tooLong(limit: EChartsRenderer.maximumSourceLength)
        case .invalidOptions(let message): self = .invalidOptions(message)
        case .engine(let message): self = .engine(message)
        }
    }
}
#endif
