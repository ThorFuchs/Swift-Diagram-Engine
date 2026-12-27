// SPDX-License-Identifier: Apache-2.0
// Swift-PlantUML is linked on macOS and iOS only.
#if canImport(PlantUML)
import CoreGraphics
import Diagrams
import PlantUML
import VectorKit

/// PlantUML diagrams through Swift-PlantUML's JavaScriptCore engine.
/// macOS and iOS only.
@MainActor
public final class PlantUMLDiagramEngine: DiagramEngine {
    public nonisolated static let descriptor = DiagramEngineDescriptor(
        language: .plantUML, displayName: "PlantUML",
        engineVersion: PlantUMLRenderer.engineVersion, upstreamVersion: PlantUMLRenderer.plantUMLVersion,
        package: "Swift-PlantUML", fenceNames: ["plantuml"], fileExtensions: ["puml", "plantuml", "pu", "iuml", "wsd"],
        sourceFormat: .text, maximumSourceLength: PlantUMLRenderer.maximumSourceLength)

    /// A registration that creates an engine with the shared renderer.
    public nonisolated static var registration: DiagramRegistry.Registration {
        DiagramRegistry.Registration(descriptor: descriptor) { PlantUMLDiagramEngine() }
    }

    /// The renderer that draws.
    public let renderer: PlantUMLRenderer

    public init(renderer: PlantUMLRenderer = .shared) {
        self.renderer = renderer
    }

    func options(for request: DiagramRequest) -> PlantUMLOptions {
        var options = PlantUMLOptions(dark: request.appearance == .dark, idPrefix: request.idPrefix)
        options.look = request.style?.look ?? .normal
        return options
    }

    /// The style as `skinparam` lines after the `@start` line, if any.
    func styleInjection(for request: DiagramRequest) -> StyleInjection? {
        request.style?.plantUMLInjection(for: request.source)
    }

    public func render(_ original: DiagramRequest) async throws -> DiagramArtwork {
        try original.style?.validate()
        let fills = DocumentFills(parts: original)
        var request = original
        if let fills { request.style = fills.style }
        let injection = styleInjection(for: request)
        do {
            let source = injection?.apply(to: request.source) ?? request.source
            let options = options(for: request)
            let artwork: Artwork
            if let fills {
                let renderer = renderer
                artwork = try await Task.detached(priority: Task.currentPriority) {
                    let plain = try renderer.svg(source, options: options)
                    let drawing = PlantUMLSVG(svg: fills.apply(to: plain.svg), size: plain.size)
                    return Artwork(pdf: try drawing.pdf().data, svg: drawing.svg, size: drawing.size)
                }.value
                try Task.checkCancellation()
            } else {
                artwork = try await renderer.render(source, options: options)
            }
            return DiagramArtwork(language: request.language, pdf: artwork.pdf, svg: artwork.svg,
                                  width: artwork.size.width, height: artwork.size.height,
                                  baseline: artwork.baseline, engineVersion: artwork.engineVersion)
        } catch let error as PlantUMLError {
            throw DiagramError(error).restored(by: injection)
        } catch let error as VectorKitError {
            throw DiagramError.engine(String(describing: error))
        }
    }

    /// Nil for a diagram with gradients or patterns, which this engine doesn't keep.
    public func cached(_ request: DiagramRequest) -> Result<DiagramArtwork, DiagramError>? {
        guard DocumentFills(parts: request) == nil else { return nil }
        let injection = styleInjection(for: request)
        let source = injection?.apply(to: request.source) ?? request.source
        return renderer.cached(source, options: options(for: request)).map { result in
            result.map { artwork in
                DiagramArtwork(language: request.language, pdf: artwork.pdf, svg: artwork.svg,
                               width: artwork.size.width, height: artwork.size.height,
                               baseline: artwork.baseline, engineVersion: artwork.engineVersion)
            }.mapError { DiagramError(any: $0).restored(by: injection) }
        }
    }

    public func prewarm() async { await renderer.prewarm() }
    public func reset() { renderer.reset() }
}

extension DiagramError {
    init(_ error: PlantUMLError) {
        switch error {
        case .parse(let diagnostic):
            self = .parse(DiagramDiagnostic(message: diagnostic.message, line: diagnostic.line,
                                            column: diagnostic.column, utf16Offset: diagnostic.utf16Offset))
        case .tooLong: self = .tooLong(limit: PlantUMLRenderer.maximumSourceLength)
        case .invalidOptions(let message): self = .invalidOptions(message)
        case .engine(let message): self = .engine(message)
        }
    }
}
#endif
