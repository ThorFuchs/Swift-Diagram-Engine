// SPDX-License-Identifier: Apache-2.0
// The engine is linked on Apple platforms only (see Package.swift).
#if canImport(Mermaid)
import CoreGraphics
import Diagrams
import Mermaid

/// Mermaid diagrams through Swift-Mermaid's offscreen WebKit host.
@MainActor
public final class MermaidDiagramEngine: DiagramEngine {
    public nonisolated static let descriptor = DiagramEngineDescriptor(
        language: .mermaid, displayName: "Mermaid",
        engineVersion: MermaidRenderer.engineVersion, upstreamVersion: MermaidRenderer.mermaidVersion,
        package: "Swift-Mermaid", fenceNames: ["mermaid"], fileExtensions: ["mmd", "mermaid"],
        sourceFormat: .text, maximumSourceLength: MermaidRenderer.maximumSourceLength)

    /// A registration that creates an engine with the shared renderer.
    public nonisolated static var registration: DiagramRegistry.Registration {
        DiagramRegistry.Registration(descriptor: descriptor) { MermaidDiagramEngine() }
    }

    /// The renderer that draws.
    public let renderer: MermaidRenderer
    /// Whether the theme follows the request's appearance even when the
    /// source sets one with `%%{init}%%` or front matter.
    public let lockTheme: Bool

    public init(renderer: MermaidRenderer = .shared, lockTheme: Bool = true) {
        self.renderer = renderer
        self.lockTheme = lockTheme
    }

    func options(for request: DiagramRequest) -> MermaidRenderOptions {
        MermaidRenderOptions(theme: request.appearance == .dark ? .dark : .default,
                             idPrefix: request.idPrefix, lockTheme: lockTheme)
    }

    public func render(_ request: DiagramRequest) async throws -> DiagramArtwork {
        do {
            let artwork = try await renderer.render(request.source, options: options(for: request))
            return DiagramArtwork(language: request.language, pdf: artwork.pdf, svg: artwork.svg,
                                  width: artwork.size.width, height: artwork.size.height,
                                  baseline: artwork.baseline, engineVersion: artwork.engineVersion)
        } catch let error as MermaidError {
            throw DiagramError(error)
        }
    }

    public func cached(_ request: DiagramRequest) -> Result<DiagramArtwork, DiagramError>? {
        renderer.cached(request.source, options: options(for: request)).map { result in
            result.map { artwork in
                DiagramArtwork(language: request.language, pdf: artwork.pdf, svg: artwork.svg,
                               width: artwork.size.width, height: artwork.size.height,
                               baseline: artwork.baseline, engineVersion: artwork.engineVersion)
            }.mapError(DiagramError.init(any:))
        }
    }

    public func prewarm() async { await renderer.prewarm() }
    public func reset() { renderer.reset() }
}

extension DiagramError {
    init(_ error: MermaidError) {
        switch error {
        case .parse(let diagnostic):
            self = .parse(DiagramDiagnostic(message: diagnostic.message, line: diagnostic.line,
                                            column: diagnostic.column, utf16Offset: diagnostic.utf16Offset))
        case .tooLong: self = .tooLong(limit: MermaidRenderer.maximumSourceLength)
        case .invalidOptions(let message): self = .invalidOptions(message)
        case .engine(let message): self = .engine(message)
        }
    }
}
#endif
