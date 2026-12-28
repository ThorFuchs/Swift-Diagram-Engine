// SPDX-License-Identifier: Apache-2.0
// The engine is linked on Apple platforms only (see Package.swift).
#if canImport(VegaLite)
import CoreGraphics
import Diagrams
import VectorKit
import VegaLite

/// Vega-Lite specifications through Swift-Vega-Lite's JavaScriptCore engine.
@MainActor
public final class VegaLiteDiagramEngine: DiagramEngine {
    public nonisolated static let descriptor = DiagramEngineDescriptor(
        language: .vegaLite, displayName: "Vega-Lite",
        engineVersion: VegaLiteRenderer.engineVersion, upstreamVersion: VegaLiteRenderer.vegaLiteVersion,
        package: "Swift-Vega-Lite", fenceNames: ["vega-lite"], fileExtensions: ["vl.json"],
        sourceFormat: .json, maximumSourceLength: VegaLiteRenderer.maximumSourceLength)

    /// A registration that creates an engine with the shared renderer.
    public nonisolated static var registration: DiagramRegistry.Registration {
        DiagramRegistry.Registration(descriptor: descriptor) { VegaLiteDiagramEngine() }
    }

    /// The renderer that draws.
    public let renderer: VegaLiteRenderer
    /// Whether the request's document style replaces what the specification
    /// sets in its top-level `config` and `background`. By default the
    /// specification wins and the style fills in the rest.
    ///
    /// A request without a style draws in the theme of its appearance, which
    /// always replaces those settings.
    public let lockTheme: Bool

    public init(renderer: VegaLiteRenderer = .shared, lockTheme: Bool = false) {
        self.renderer = renderer
        self.lockTheme = lockTheme
    }

    func options(for request: DiagramRequest) -> VegaLiteOptions {
        var options = themedOptions(for: request)
        options.look = request.style?.look ?? .normal
        return options
    }

    /// Vega-Lite specifications size themselves, so `DiagramRequest.chartSize` is ignored.
    private func themedOptions(for request: DiagramRequest) -> VegaLiteOptions {
        guard let style = request.style, !style.isEmptyApartFromLook else {
            return VegaLiteOptions(theme: request.appearance == .dark ? .dark : .default, idPrefix: request.idPrefix)
        }
        // The document style: category palette, text, axes and a faint grid.
        let paper = style.paper(for: request.appearance)
        let colors = VegaLiteThemeColors(
            palette: style.palette.map(\.hex), background: style.background?.hex, text: style.ink?.hex,
            axis: style.lineColor?.hex,
            grid: style.lineColor.map { DiagramStyle.mix($0, into: paper, amount: 0.35).hex })
        return VegaLiteOptions(theme: .custom(colors), fontFamily: style.cssFontFamily,
                               lockTheme: lockTheme, idPrefix: request.idPrefix)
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
                    let pdf = try (fonts ?? VectorRenderer()).pdf(from: svg)
                    return Artwork(pdf: pdf.data, svg: svg, size: pdf.size)
                }.value
                try Task.checkCancellation()
            } else {
                artwork = try await renderer.render(chart.request.source, options: options)
            }
            return DiagramArtwork(language: request.language, pdf: artwork.pdf, svg: artwork.svg,
                                  width: artwork.size.width, height: artwork.size.height,
                                  baseline: artwork.baseline, engineVersion: artwork.engineVersion)
        } catch let error as VegaLiteError {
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
    init(_ error: VegaLiteError) {
        switch error {
        case .parse(let diagnostic):
            self = .parse(DiagramDiagnostic(message: diagnostic.message, line: diagnostic.line,
                                            column: diagnostic.column, utf16Offset: diagnostic.utf16Offset))
        case .tooLong: self = .tooLong(limit: VegaLiteRenderer.maximumSourceLength)
        case .invalidOptions(let message): self = .invalidOptions(message)
        case .engine(let message): self = .engine(message)
        }
    }
}
#endif
