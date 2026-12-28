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
        let theme: MermaidTheme
        if let style = request.style, !style.isEmptyApartFromLook {
            theme = .custom(Self.variables(style, appearance: request.appearance))
        } else {
            theme = request.appearance == .dark ? .dark : .default
        }
        var options = MermaidRenderOptions(theme: theme, idPrefix: request.idPrefix, lockTheme: lockTheme)
        options.look = request.style?.look ?? .normal
        return options
    }

    /// Mermaid's `base` theme from the document style: nodes are a light tint
    /// of the accent with an accent border, text in the ink, lines in the line
    /// color, edge labels on the paper, and the palette colors pie slices and
    /// git branches. The parts of the style win over these.
    static func variables(_ style: DiagramStyle, appearance: DiagramAppearance) -> MermaidThemeVariables {
        let paper = style.paper(for: appearance)
        var variables = MermaidThemeVariables(darkMode: appearance == .dark,
                                              background: style.background?.hex ?? "transparent",
                                              fontFamily: style.cssFontFamily, fontSize: style.cssFontSize)
        // Edge labels interrupt their line with a box. Mermaid would darken `secondaryColor` for it, which
        // is black on any dark paper.
        variables.additional["edgeLabelBackground"] = paper.opaqueHex
        if let accent = style.accent {
            variables.primaryColor = DiagramStyle.mix(accent, into: paper, amount: 0.14).hex
            variables.primaryBorderColor = accent.opaqueHex
            variables.secondaryColor = DiagramStyle.mix(accent, into: paper, amount: 0.07).hex
            variables.tertiaryColor = DiagramStyle.mix(accent, into: paper, amount: 0.04).hex
        }
        if let ink = style.ink?.opaqueHex {
            variables.primaryTextColor = ink
            variables.secondaryTextColor = ink
            variables.tertiaryTextColor = ink
            variables.textColor = ink
            variables.noteTextColor = ink
        }
        if let line = style.lineColor?.opaqueHex {
            variables.lineColor = line
            variables.secondaryBorderColor = line
            variables.tertiaryBorderColor = line
        }
        for (index, color) in style.palette.prefix(12).enumerated() {
            variables.additional["pie\(index + 1)"] = color.opaqueHex
        }
        for (index, color) in style.palette.prefix(8).enumerated() {
            variables.additional["git\(index)"] = color.opaqueHex
        }
        // The named properties would win over the parts.
        for (name, value) in style.mermaidPartVariables(for: appearance) {
            switch name {
            case "primaryColor": variables.primaryColor = value
            case "primaryTextColor": variables.primaryTextColor = value
            case "primaryBorderColor": variables.primaryBorderColor = value
            case "secondaryColor": variables.secondaryColor = value
            case "tertiaryColor": variables.tertiaryColor = value
            case "lineColor": variables.lineColor = value
            case "noteTextColor": variables.noteTextColor = value
            default: variables.additional[name] = value
            }
        }
        return variables
    }

    public func render(_ request: DiagramRequest) async throws -> DiagramArtwork {
        try request.style?.validate()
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
