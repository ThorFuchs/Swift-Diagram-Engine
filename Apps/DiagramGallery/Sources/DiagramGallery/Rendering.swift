import Foundation
import CoreGraphics
import CompositionDiagrams
import Diagrams
import DiagramRuntime
import DiagramEngines
import DiagramProjection

/// A drawn diagram: vector PDF, the SVG where the engine makes one, and
/// its size in points.
public struct Drawing: Sendable {
    public let pdf: Data
    public let svg: String?
    public let size: CGSize
    /// The same drawing with its elements, for native charts and graphs.
    let scene: DiagramScene?
    /// The style it was drawn in, which decides how a selected element looks.
    let style: DiagramStyle?
    /// How long the engine took, in milliseconds.
    public let milliseconds: Double

    public init(pdf: Data, svg: String?, size: CGSize, milliseconds: Double) {
        self.init(pdf: pdf, svg: svg, size: size, scene: nil, style: nil, milliseconds: milliseconds)
    }

    private init(pdf: Data, svg: String?, size: CGSize, scene: DiagramScene?, style: DiagramStyle?, milliseconds: Double) {
        self.pdf = pdf
        self.svg = svg
        self.size = size
        self.scene = scene
        self.style = style
        self.milliseconds = milliseconds
    }

    init(_ artwork: DiagramArtwork, style: DiagramStyle?, milliseconds: Double) {
        self.init(pdf: artwork.pdf, svg: artwork.svg, size: artwork.size, scene: artwork.scene, style: style, milliseconds: milliseconds)
    }
}

/// What an example tells the engine besides its source: the size a chart
/// is designed for, for engines without an intrinsic size.
public struct RenderHints: Hashable, Sendable {
    public var size: CGSize?

    public init(size: CGSize? = nil) {
        self.size = size
    }

    public static let none = RenderHints()
}

/// Why a diagram did not draw, with the place in the source where the
/// engine names one (1-based line and column).
public struct DrawingFailure: Error, Sendable, Hashable, CustomStringConvertible {
    public let message: String
    public let line: Int?
    public let column: Int?

    public init(_ message: String, line: Int? = nil, column: Int? = nil) {
        self.message = message
        self.line = line
        self.column = column
    }

    /// A failure of Swift-Diagram-Engine's runtime, with the source position
    /// of a parse error.
    public init(_ error: DiagramRenderError) {
        if let diagnostic = error.diagnostic {
            self.init(diagnostic.message, line: diagnostic.line, column: diagnostic.column)
        } else {
            self.init(error.description)
        }
    }

    public var description: String {
        switch (line, column) {
        case let (line?, column?): "Line \(line), column \(column): \(message)"
        case let (line?, nil): "Line \(line): \(message)"
        default: message
        }
    }
}

/// Draws a source through Swift-Diagram-Engine: one ``DiagramRuntime`` over
/// the engine's standard registry, so the gallery shows exactly what every
/// other host of the engine gets. Every engine renders on the device,
/// offline; the runtime shares work for equal requests and keeps a bounded
/// cache.
@MainActor public enum GalleryRenderer {
    /// The size the chart engines draw at, when neither the source nor the
    /// example sets one.
    static let chartSize = DiagramSize(width: 760, height: 480)

    /// The runtime the gallery draws with.
    ///
    /// It is the standard composition with three changes. The gallery's advanced
    /// and showcase Mermaid examples set their own theme with `%%{init}%%` or
    /// front matter, so Mermaid lets the source choose its theme here. The
    /// Vega-Lite showcases set colours for light paper in `config`, so there
    /// the gallery's theme replaces them and they stay legible in every theme.
    /// Some Composition examples name a picture, which a host has to hand over.
    public static let runtime: DiagramRuntime = {
        let standard = DiagramRegistry.standardRegistrations
        let composition = CompositionLookEngine.registrations(options: CompositionAssets.options, nested: standard)
        let registrations = standard.map { registration in
            if let own = composition.first(where: { $0.descriptor.language == registration.descriptor.language }) {
                return own
            }
            #if canImport(Mermaid)
            if registration.descriptor.language == .mermaid {
                return DiagramRegistry.Registration(descriptor: MermaidDiagramEngine.descriptor) {
                    MermaidDiagramEngine(lockTheme: false)
                }
            }
            #endif
            #if canImport(VegaLite)
            if registration.descriptor.language == .vegaLite {
                return DiagramRegistry.Registration(descriptor: VegaLiteDiagramEngine.descriptor) {
                    VegaLiteDiagramEngine(lockTheme: true)
                }
            }
            #endif
            return registration
        }
        // The standard registrations claim distinct languages, fences and extensions.
        let registry = (try? DiagramRegistry(registrations)) ?? .standard()
        return DiagramRuntime(registry: registry, capabilities: DiagramRegistry.standardCapabilities,
                              renderTimeout: .seconds(60))
    }()

    /// The request the gallery sends for a source, in the design-token
    /// theme where one is chosen.
    static func request(_ engine: GalleryEngine, source: String, dark: Bool,
                        hints: RenderHints = .none, look: DocumentLook? = nil) -> DiagramRequest {
        let size = hints.size.map { DiagramSize(width: $0.width, height: $0.height) } ?? chartSize
        let request = DiagramRequest(language: engine.diagramLanguage, source: source,
                                     appearance: dark ? .dark : .light, chartSize: size)
        guard let look else { return request }
        // The engine puts the request into the theme as far as its backend takes one.
        return ThemedSource.request(request, roles: look.roles, themeName: look.theme)
    }

    static func draw(_ engine: GalleryEngine, source: String, dark: Bool,
                     hints: RenderHints = .none, look: DocumentLook? = nil) async throws(DrawingFailure) -> Drawing {
        try await draw(request(engine, source: source, dark: dark, hints: hints, look: look))
    }

    /// Draws any request, such as one the catalogue projected.
    public static func draw(_ request: DiagramRequest) async throws(DrawingFailure) -> Drawing {
        let start = ContinuousClock.now
        do {
            let artwork = try await runtime.render(request)
            let elapsed = ContinuousClock.now - start
            let milliseconds = Double(elapsed.components.seconds) * 1000
                + Double(elapsed.components.attoseconds) / 1e15
            return Drawing(artwork, style: request.style, milliseconds: milliseconds)
        } catch let error as DiagramRenderError {
            throw DrawingFailure(error)
        } catch is CancellationError {
            throw DrawingFailure("Cancelled.")
        } catch {
            throw DrawingFailure(String(describing: error))
        }
    }

    /// Starts the engines so the first diagram draws quickly.
    public static func prewarm() async {
        await runtime.registry.prewarm()
    }
}
