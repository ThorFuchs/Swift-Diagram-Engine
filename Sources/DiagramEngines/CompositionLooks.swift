// SPDX-License-Identifier: Apache-2.0
#if canImport(CompositionDiagrams)
import CompositionDiagrams
import CompositionLayout
import CompositionTokens
import Diagrams
import Foundation

/// Widget markup and composition requests in the look of the request's document style.
///
/// Swift-Composition-Graphics draws with a theme that its engine gets once, for all requests. This
/// engine holds two: a request whose style names Inter, as every theme of `diagram-rounded-v1` does,
/// is drawn in the rounded look. Any other request, also one without a style, keeps the themes of
/// `options`.
///
/// A composition can bring diagrams of other languages along (`NestedDiagrams`). This engine draws them with
/// engines of its own, which it creates when the first such composition comes, and shows them in their places.
@MainActor
public final class CompositionLookEngine: DiagramEngine {
    private let classic: CompositionDiagramEngine
    private let rounded: CompositionDiagramEngine
    /// The version of the descriptor, for everything that this engine draws.
    private let version: String
    private let nested: [DiagramRegistry.Registration]
    private var registry: DiagramRegistry?

    init(language: DiagramLanguage, options: CompositionDiagramOptions, rounded: CompositionDiagramOptions, version: String, nested: [DiagramRegistry.Registration]) {
        (self.version, self.nested) = (version, nested)
        classic = CompositionDiagramEngine(language: language, options: options)
        self.rounded = CompositionDiagramEngine(language: language, options: rounded)
    }

    /// Registrations for both languages. `options` says what pictures and themes requests get; the
    /// rounded look takes everything but the themes from it.
    ///
    /// Without the font pack that holds Inter, as on visionOS, there is only the look of `options`.
    ///
    /// `nested` are the engines for the diagrams that a composition brings along, besides compositions and widgets.
    /// Without them, only those two can stand in a composition. Their versions are part of the descriptor's version,
    /// so a cache never shows an older drawing.
    public nonisolated static func registrations(
        options: CompositionDiagramOptions = CompositionDiagramOptions(), nested: [DiagramRegistry.Registration] = []) -> [DiagramRegistry.Registration] {
        let engines = CompositionDiagramEngine.registrations(options: options)
        let own = Set(engines.map(\.descriptor.language)), others = nested.filter { !own.contains($0.descriptor.language) }
        // FNV-1a: short, and equal in every process.
        let versions = others.map(\.descriptor.engineVersion).joined(separator: "\n").utf8.reduce(0xcbf2_9ce4_8422_2325 as UInt64) { ($0 ^ UInt64($1)) &* 0x100_0000_01b3 }
        let suffix = others.isEmpty ? "" : "+engines." + String(versions, radix: 16)
        var rounded = options
        #if canImport(FontPackSans)
        if let light = try? WidgetThemeTokens.rounded(.light), let dark = try? WidgetThemeTokens.rounded(.dark) {
            (rounded.lightTheme, rounded.darkTheme) = (light, dark)
        }
        #endif
        return engines.map { registration in
            var descriptor = registration.descriptor
            // Widgets hold no diagrams.
            if descriptor.language == .composition { descriptor.engineVersion += suffix }
            return DiagramRegistry.Registration(descriptor: descriptor) { [rounded, language = descriptor.language, version = descriptor.engineVersion] in
                CompositionLookEngine(language: language, options: options, rounded: rounded, version: version, nested: others)
            }
        }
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
        guard request.language == .composition, let parts = try NestedDiagrams.parts(of: request.source) else {
            return stamped(try await engine(for: request).render(request))
        }
        var options = engine(for: request).options
        for (id, diagram) in parts.diagrams {
            let drawing = try await drawings().render(diagram)
            do {
                // An engine without SVG, such as Swift-Chart-Graphics, stands in the figure's SVG as a picture.
                try options.assets.addDrawing(id, pdf: drawing.pdf, svg: drawing.svg, png: drawing.svg == nil ? drawing.png(scale: 2) : nil,
                                              size: Size(width: drawing.width, height: drawing.height))
            } catch let error as DiagramError {
                throw error
            } catch {
                throw DiagramError.engine("the diagram \(id) can't stand in the composition: \(error)")
            }
        }
        var document = request
        document.source = parts.document
        let artwork = try await Task.detached(priority: Task.currentPriority) { [document, options] in
            try CompositionDiagramEngine.artwork(for: document, options: options).get()
        }.value
        try Task.checkCancellation()
        return stamped(artwork)
    }

    /// The drawing with the version of the descriptor, which names the engines for nested diagrams too. Every drawing has
    /// it, also one without nested diagrams, so that hosts can compare the two.
    private nonisolated func stamped(_ artwork: DiagramArtwork) -> DiagramArtwork {
        DiagramArtwork(language: artwork.language, pdf: artwork.pdf, svg: artwork.svg, width: artwork.width, height: artwork.height,
                       baseline: artwork.baseline, engineVersion: version)
    }

    /// The engines for nested diagrams.
    private func drawings() throws -> DiagramRegistry {
        if let registry { return registry }
        let own: [DiagramRegistry.Registration] = [DiagramLanguage.widget, .composition].compactMap { language in
            CompositionDiagramEngine.registrations(options: classic.options).first { $0.descriptor.language == language }.map { registration in
                DiagramRegistry.Registration(descriptor: registration.descriptor) { [options = classic.options, rounded = rounded.options] in
                    CompositionLookEngine(language: language, options: options, rounded: rounded, version: registration.descriptor.engineVersion, nested: [])
                }
            }
        }
        let made = try DiagramRegistry(own + nested)
        registry = made
        return made
    }

    public func cached(_ request: DiagramRequest) -> Result<DiagramArtwork, DiagramError>? {
        engine(for: request).cached(request)?.map(stamped)
    }

    public func reset() {
        classic.reset()
        rounded.reset()
        registry?.unload()
    }
}
#endif
