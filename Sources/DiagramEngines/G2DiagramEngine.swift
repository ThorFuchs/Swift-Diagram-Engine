// SPDX-License-Identifier: Apache-2.0
#if canImport(AntV)
import AntV
import CoreGraphics
import Diagrams
import VectorKit

/// AntV G2 specifications through Swift-AntV's JavaScriptCore engine.
/// macOS and iOS only: Swift-AntV has no visionOS build yet.
@MainActor
public final class G2DiagramEngine: DiagramEngine {
    public nonisolated static let descriptor = DiagramEngineDescriptor(
        language: .g2, displayName: "AntV G2",
        engineVersion: G2Renderer.engineVersion, upstreamVersion: G2Renderer.g2Version,
        package: "Swift-AntV", fenceNames: ["g2"], fileExtensions: ["g2.json"],
        sourceFormat: .json, maximumSourceLength: G2Renderer.maximumSourceLength)

    /// A registration that creates an engine with the shared renderer.
    public nonisolated static var registration: DiagramRegistry.Registration {
        DiagramRegistry.Registration(descriptor: descriptor) { G2DiagramEngine() }
    }

    /// The size a chart is drawn at when neither the request nor the
    /// specification sets one.
    public nonisolated static let defaultChartSize = DiagramSize(width: 640, height: 400)

    /// The renderer that draws.
    public let renderer: G2Renderer

    public init(renderer: G2Renderer = .shared) {
        self.renderer = renderer
    }

    func options(for request: DiagramRequest) -> G2Options {
        let size = request.chartSize ?? Self.defaultChartSize
        var options = G2Options(width: size.width, height: size.height,
                                theme: request.appearance == .dark ? G2Theme.dark : G2Theme.light, idPrefix: request.idPrefix)
        options.look = request.style?.look ?? .normal
        return options
    }

    /// The specification with the document style as theme defaults, or the
    /// source itself.
    func styledSource(for chart: StyledChart) -> (text: String, styled: Bool) {
        if let styled = chart.request.style?.g2Source(for: chart.request.source) { return (styled, true) }
        return (chart.request.source, chart.isChanged)
    }

    public func render(_ request: DiagramRequest) async throws -> DiagramArtwork {
        try request.style?.validate()
        let chart = StyledChart(request)
        let source = styledSource(for: chart), options = options(for: request)
        do {
            let artwork: Artwork
            if let fills = chart.fills {
                let renderer = renderer
                artwork = try await Task.detached(priority: Task.currentPriority) {
                    let plain = try renderer.svg(source.text, options: options)
                    let drawing = G2SVG(svg: fills.apply(to: plain.svg), size: plain.size)
                    return Artwork(pdf: try drawing.pdf().data, svg: drawing.svg, size: drawing.size)
                }.value
                try Task.checkCancellation()
            } else {
                artwork = try await renderer.render(source.text, options: options)
            }
            return DiagramArtwork(language: request.language, pdf: artwork.pdf, svg: artwork.svg,
                                  width: artwork.size.width, height: artwork.size.height,
                                  baseline: artwork.baseline, engineVersion: artwork.engineVersion)
        } catch let error as AntVError {
            throw DiagramError(error).unpositioned(source.styled)
        } catch let error as VectorKitError {
            throw DiagramError.engine(String(describing: error))
        }
    }

    /// Nil for a chart with gradients or patterns, which this engine doesn't keep.
    public func cached(_ request: DiagramRequest) -> Result<DiagramArtwork, DiagramError>? {
        let chart = StyledChart(request)
        guard chart.fills == nil else { return nil }
        let source = styledSource(for: chart)
        return renderer.cached(source.text, options: options(for: request)).map { result in
            result.map { artwork in
                DiagramArtwork(language: request.language, pdf: artwork.pdf, svg: artwork.svg,
                               width: artwork.size.width, height: artwork.size.height,
                               baseline: artwork.baseline, engineVersion: artwork.engineVersion)
            }.mapError { DiagramError(any: $0).unpositioned(source.styled) }
        }
    }

    public func prewarm() async { await renderer.prewarm() }
    public func reset() { renderer.reset() }
}

extension DiagramError {
    init(_ error: AntVError) {
        switch error {
        case .parse(let diagnostic):
            self = .parse(DiagramDiagnostic(message: diagnostic.message, line: diagnostic.line,
                                            column: diagnostic.column, utf16Offset: diagnostic.utf16Offset))
        case .tooLong: self = .tooLong(limit: G2Renderer.maximumSourceLength)
        case .invalidOptions(let message): self = .invalidOptions(message)
        case .engine(let message): self = .engine(message)
        }
    }
}
#endif
