// SPDX-License-Identifier: Apache-2.0
#if canImport(CompositionDiagrams)
import CompositionDiagrams
import CompositionTokens
import Diagrams
import Foundation

/// Widget markup and composition requests in the look of the request's document style.
///
/// Swift-Composition-Graphics draws with a theme that its engine gets once, for all requests. This
/// engine holds two: a request whose style names Inter, as every theme of `diagram-rounded-v1` does,
/// is drawn in the rounded look. Any other request, also one without a style, keeps the themes of
/// `options`.
@MainActor
public final class CompositionLookEngine: DiagramEngine {
    private let classic: CompositionDiagramEngine
    private let rounded: CompositionDiagramEngine

    init(language: DiagramLanguage, options: CompositionDiagramOptions, rounded: CompositionDiagramOptions) {
        classic = CompositionDiagramEngine(language: language, options: options)
        self.rounded = CompositionDiagramEngine(language: language, options: rounded)
    }

    /// Registrations for both languages. `options` says what pictures and themes requests get; the
    /// rounded look takes everything but the themes from it.
    ///
    /// Without the font pack that holds Inter, as on visionOS, there is only the look of `options`.
    public nonisolated static func registrations(
        options: CompositionDiagramOptions = CompositionDiagramOptions()) -> [DiagramRegistry.Registration] {
        let plain = CompositionDiagramEngine.registrations(options: options)
        #if canImport(FontPackSans)
        guard let light = try? WidgetThemeTokens.rounded(.light), let dark = try? WidgetThemeTokens.rounded(.dark) else { return plain }
        var rounded = options
        (rounded.lightTheme, rounded.darkTheme) = (light, dark)
        return plain.map { registration in
            let language = registration.descriptor.language
            return DiagramRegistry.Registration(descriptor: registration.descriptor) { [rounded] in
                CompositionLookEngine(language: language, options: options, rounded: rounded)
            }
        }
        #else
        return plain
        #endif
    }

    /// Whether the document style of `request` asks for the rounded look.
    nonisolated static func isRounded(_ request: DiagramRequest) -> Bool {
        let family = request.style?.fontFamily?.split(separator: ",").first
        return family?.trimmingCharacters(in: CharacterSet(charactersIn: " \"'")) == "Inter"
    }

    private func engine(for request: DiagramRequest) -> CompositionDiagramEngine {
        Self.isRounded(request) ? rounded : classic
    }

    public func render(_ request: DiagramRequest) async throws -> DiagramArtwork {
        try await engine(for: request).render(request)
    }

    public func cached(_ request: DiagramRequest) -> Result<DiagramArtwork, DiagramError>? {
        engine(for: request).cached(request)
    }

    public func reset() {
        classic.reset()
        rounded.reset()
    }
}
#endif
