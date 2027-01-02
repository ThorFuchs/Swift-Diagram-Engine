// SPDX-License-Identifier: Apache-2.0
import Diagrams
import DiagramRuntime

extension DiagramRegistry {
    /// Every backend this composition knows, on every platform, in the order
    /// of ``standardRegistrations``. A backend that this platform leaves out
    /// is still listed, so a runtime reports it as unavailable here instead
    /// of unknown.
    ///
    /// Outputs and dark appearance are declared; `DiagramEngineTests` checks
    /// them against the linked backends.
    public nonisolated static var standardCapabilities: [BackendCapability] {
        let apple: [DiagramPlatform] = [.macOS, .iOS, .visionOS]
        let rust: [DiagramPlatform] = [.macOS, .iOS]
        func language(_ id: String) -> DiagramLanguage { DiagramLanguage(id: id)! }
        return [
            BackendCapability(
                language: .mermaid, displayName: "Mermaid", package: "Swift-Mermaid", platforms: apple,
                outputs: [.pdf, .svg], supportsDarkAppearance: true, sourceFormat: .text,
                limitations: ["Runs in an offscreen WebKit host.",
                              "Mermaid accepts document font sizes up to 150 pt (200 CSS px).",
                              "Gradients and patterns of a document style are not drawn; its plain colours are.",
                              "The request's appearance overrides a theme set in the source."]),
            BackendCapability(
                language: .plantUML, displayName: "PlantUML", package: "Swift-PlantUML", platforms: rust,
                outputs: [.pdf, .svg], supportsDarkAppearance: true, sourceFormat: .text,
                limitations: ["No visionOS build of the VectorKit Rust bridge used for PDF.",
                              "PlantUML rounds the document font size to whole SVG units (minimum 1).",
                              "The PDF keeps the font that PlantUML bundles."]),
            BackendCapability(
                language: .graphviz, displayName: "Graphviz", package: "Swift-GraphViz", platforms: rust,
                outputs: [.pdf, .svg], supportsDarkAppearance: false, sourceFormat: .text,
                limitations: ["Draws for a light background, unless the request's style sets another."]),
            BackendCapability(
                language: .vegaLite, displayName: "Vega-Lite", package: "Swift-Vega-Lite", platforms: apple,
                outputs: [.pdf, .svg], supportsDarkAppearance: true, sourceFormat: .json,
                limitations: ["What the specification sets, its config included, wins over the request's style."]),
            BackendCapability(
                language: .echarts, displayName: "ECharts", package: "Swift-ECharts", platforms: apple,
                outputs: [.pdf, .svg], supportsDarkAppearance: true, sourceFormat: .json,
                limitations: ["Chart size comes from the request or a 640 × 400 default."]),
            BackendCapability(
                language: .g2, displayName: "AntV G2", package: "Swift-AntV", platforms: rust,
                outputs: [.pdf, .svg], supportsDarkAppearance: true, sourceFormat: .json,
                limitations: ["Chart size comes from the request or the adapter's default.",
                              "The font of the request's style is not used."]),
            BackendCapability(
                language: language("observable-plot"), displayName: "Observable Plot", package: "Swift-Plot",
                platforms: rust, outputs: [.pdf, .svg], supportsDarkAppearance: true, sourceFormat: .json,
                limitations: ["Takes the colours of the request's style only when it has gradients, patterns or a shape of marks; otherwise they come from the source."]),
            BackendCapability(
                language: language("widget"), displayName: "Widget markup", package: "Swift-Composition-Graphics",
                platforms: apple, outputs: [.pdf, .svg], supportsDarkAppearance: true, sourceFormat: .text,
                limitations: ["Text is measured with bundled font metrics, so a style's font is used only when it is Source Sans 3 or Inter."]),
            BackendCapability(
                language: language("composition"), displayName: "Composition request",
                package: "Swift-Composition-Graphics", platforms: apple, outputs: [.pdf, .svg],
                supportsDarkAppearance: true, sourceFormat: .json,
                limitations: ["Pictures come from the host; the standard registration has none.",
                              "A style's font is used only when it is Source Sans 3 or Inter.",
                              "A table is as high as its rows; at most 24 columns and 500 rows.",
                              "A Kanban board has at most 24 columns.",
                              "An argument graphic has at most 8 points, an outline graphic at most 80.",
                              "A message figure holds up to 4 diagrams of other types. Diagrams without SVG stand in its SVG as pictures."]),
            BackendCapability(
                language: language("temporal"), displayName: "Temporal graphics", package: "Swift-Temporal-Graphics",
                platforms: rust, outputs: [.pdf, .svg], supportsDarkAppearance: true, sourceFormat: .json,
                limitations: ["Text is drawn as glyph outlines of pinned fonts, not as SVG text.",
                              "Locales en_US, en_GB, de_DE and fr_FR.",
                              "A size set in the document wins over the request's chart size; too small is a parse error.",
                              "The SVG has no IDs; the request's ID prefix is only validated."]),
            BackendCapability(
                language: language("color"), displayName: "Colour specimens", package: "Swift-Color-Graphics",
                platforms: rust, outputs: [.pdf, .svg], supportsDarkAppearance: false, sourceFormat: .json,
                limitations: ["The request's style gives the sheet its background, ink and line colour; swatches are data and are never restyled.",
                              "Without a style the sheet is light in both appearances. The font stays Helvetica.",
                              "The request's chart size replaces the source's frame size.",
                              "Sources up to 4 MiB."]),
            BackendCapability(
                language: language("typography"), displayName: "Typography", package: "Swift-Typography-Graphics",
                platforms: rust, outputs: [.pdf, .svg], supportsDarkAppearance: false, sourceFormat: .json,
                limitations: ["Glyph outlines come from exact Swift-Fonts faces (reference, SHA-256, face index); no font fallback.",
                              "The native provider draws characters, plain words and Unicode blocks of the bundled faces.",
                              "Kerning pairs, ligatures, numeral styles, diacritics, feature proofs, variable axes, named instances and emoji need prepared snapshots; the standard registration has none.",
                              "The request's style sets colours, never the font or size of a specimen. Without a style the sheet is light in both appearances.",
                              "The request's chart size is not used.",
                              "Not on Linux: an artwork needs a PDF, and the package draws only SVG there (`TypographyDiagramEngine.drawing(for:options:)`)."]),
            BackendCapability(
                language: language("map"), displayName: "Map", package: "Swift-Cartography",
                platforms: rust, outputs: [.pdf, .svg], supportsDarkAppearance: false, sourceFormat: .json,
                limitations: ["Natural Earth 1:50m is bundled (about 7.5 MiB); 1:10m needs registrations(pack:) with CartographyDetail.",
                              "A theme, a layer style or a colour in the document wins over the request's style.",
                              "Without a style a map is light in both appearances. Names keep Fira Sans and their size.",
                              "The document's frame wins over the request's chart size; without either the map is 800 x 500 pt.",
                              "No Mercator projection, and the opacity of proportional symbols and spikes is fixed.",
                              "Sources up to 256 KiB, author inputs included."]),
            BackendCapability(
                language: language("swift-charts"), displayName: "Chart Graphics", package: "Swift-Chart-Graphics",
                platforms: rust, outputs: [.pdf, .svg], supportsDarkAppearance: true, sourceFormat: .json,
                limitations: ["A theme in the source is standard, editorial or midnight and wins over the request's style.",
                              "Text sizes stay with the profile, whatever the style says.",
                              "Eight category colours in the rounded look, three in the classic one, or those of the style's palette; more categories are an error.",
                              "Pictures come in the context of the source.",
                              "The SVG names its fonts and doesn't hold them.",
                              "Not on Linux: an artwork needs a PDF, and there only the scene and its SVG are made (`ChartGraphicsSource.scene(size:)`)."]),
            BackendCapability(
                language: language("graph"), displayName: "Graph Graphics", package: "Swift-Graph-Graphics",
                platforms: rust, outputs: [.pdf, .svg], supportsDarkAppearance: true, sourceFormat: .json,
                limitations: ["An outline has a meaning only in control flows, swimlanes, fault trees and decision trees.",
                              "The owner of a step and the address of a network have one line, which doesn't break.",
                              "The drawing is as large as its content; the request's chart size is not used.",
                              "A font the system doesn't have is replaced by the system font."]),
            BackendCapability(
                language: .diagram, displayName: "Diagram document", package: "Swift-Diagram-Engine", platforms: apple,
                outputs: [.pdf, .svg], supportsDarkAppearance: true, sourceFormat: .json,
                limitations: ["Drawn by the other backends of the platform; a type that none of them draws is reported as such.",
                              "A theme or profile in the document wins over the request's style and appearance.",
                              "The size is the document's; the request's chart size is not used.",
                              "Documents up to 1 MiB."]),
        ]
    }
}

extension DiagramRuntime {
    /// A runtime with every backend this build links and the capabilities of
    /// the ones it leaves out.
    public static func standard(cacheLimits: ArtworkCache.Limits = .standard) -> DiagramRuntime {
        DiagramRuntime(registry: .standard(), capabilities: DiagramRegistry.standardCapabilities,
                       cacheLimits: cacheLimits)
    }
}
