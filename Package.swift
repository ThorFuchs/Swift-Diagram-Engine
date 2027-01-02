// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// Swift-Diagram-Engine brings raw diagram sources and catalogue data to one
// rendering contract (ADR 0001, Docs/Architecture.md). The four products of
// Swift-Diagrams 0.3 (migrated from 8a766534) keep their names and stay
// importable on their own; the runtime, the CLI and the native views are new.
//
// - `Diagrams` is the engine-free core: languages, requests, artwork, errors,
//   the `DiagramEngine` protocol and the `DiagramRegistry`. It re-exports
//   Swift-DiagramKit, where these types live so that the engines can depend
//   on them without a package cycle. Consumers that only route diagrams
//   (SwiftUI-MD, Swift-MD) depend on it alone.
// - `DiagramEngines` links the engines and adapts each one to the protocol.
//   Apps depend on it and call `DiagramRegistry.standard()`.
// - `DiagramCatalog` is the engine-independent semantic catalogue above that
//   layer: taxonomy (model/family/profile), specimens with their JSON
//   Schemas, and payload validation. The schemas, rules and examples come from
//   Swift-Diagram-Catalog. The YAML sources of the rest live in `catalog/`;
//   `tools/build_swift_resources.py` projects them into JSON resources. It
//   links no engine; style tokens come from Swift-Style-Engine.
// - `DiagramProjection` projects a catalogue specimen onto an engine's native
//   source with a Liquid recipe (Swift-Liquid) and returns the
//   `DiagramRequest` that `DiagramEngines` renders. It links no engine.
// - `DiagramPreparation` computes the `prepare` part of a document with
//   Swift-Pivot, so that raw rows become the rows a diagram type needs. Only
//   this module links Swift-Pivot; documents without that part don't need it.
// - `DiagramRuntime` puts a registry behind one render path: shared work for
//   equal requests, a bounded artwork cache, cancellation per subscriber,
//   rejection of obsolete results and typed diagnostics that keep the
//   request. It links no engine: the registry is injected.
// - `DiagramViews` shows artwork from a runtime in SwiftUI, where SwiftUI exists.
// - `dgc`, also called `diagram-engine`, is a thin CLI over the same runtime path.
//
// The engines run on Apple platforms only (WebKit, JavaScriptCore, Rust
// bridges). On Linux `DiagramEngines` builds without them, so the core,
// catalogue, projection and runtime build and test there too.
//
// Every dependency is a released version with an open range up to its next
// major version (`from:`), so new minor and patch releases arrive without a
// change here. No package is pinned to a commit, a branch or an exact version.
// AntV G2, Graphviz and PlantUML link Rust bridges and are macOS and iOS only.
//
// The dependency graph of the family runs one way:
//
//   Swift-Fonts → Swift-Typography ─┐
//                 Swift-Color ──────┴→ Swift-Style-Engine (DesignTokens) ─┬→ Swift-Diagram-Engine
//   Swift-DiagramKit (no dependencies) → engines ─────────────────────────┤
//   Swift-JSON → Swift-Diagram-Catalog (contracts) ───────────────────────┘
//
// Of the engines only Swift-Composition-Graphics reads tokens itself, from the same Swift-Style-Engine.
let apple: [Platform] = [.macOS, .iOS, .visionOS]

// Charts and trees drawn natively. Both make a scene and an SVG on Linux too; an artwork also needs a PDF, which
// only Apple platforms make so far.
let native: [Platform] = [.macOS, .iOS, .linux]
let nativeGraphics: [Target.Dependency] = [
    .product(name: "ChartGraphicsCore", package: "Swift-Chart-Graphics", condition: .when(platforms: native)),
    .product(name: "ChartGraphicsStyles", package: "Swift-Chart-Graphics", condition: .when(platforms: native)),
    .product(name: "ChartGraphicsScene", package: "Swift-Chart-Graphics", condition: .when(platforms: native)),
    .product(name: "DesignTokensCore", package: "Swift-Style-Engine", condition: .when(platforms: native)),
    .product(name: "GraphGraphicsCore", package: "Swift-Graph-Graphics", condition: .when(platforms: native)),
    .product(name: "GraphGraphicsPDF", package: "Swift-Graph-Graphics", condition: .when(platforms: [.macOS, .iOS])),
    .product(name: "GraphGraphicsScene", package: "Swift-Graph-Graphics", condition: .when(platforms: [.macOS, .iOS])),
    .product(name: "DiagramKitUI", package: "Swift-DiagramKit", condition: .when(platforms: [.macOS, .iOS])),
    // Charts are measured with exact faces.
    .product(name: "Typography", package: "Swift-Typography", condition: .when(platforms: native)),
    .product(name: "Fonts", package: "Swift-Fonts", condition: .when(platforms: native)),
    // Inter, about 18 MB. The rounded profile is the default of native charts.
    .product(name: "FontPackSans", package: "Swift-Fonts", condition: .when(platforms: native)),
]

let package = Package(
    name: "Swift-Diagram-Engine",
    platforms: [.macOS(.v15), .iOS(.v18), .visionOS(.v2)],
    products: [
        .library(name: "Diagrams", targets: ["Diagrams"]),
        .library(name: "DiagramEngines", targets: ["DiagramEngines"]),
        .library(name: "DiagramCatalog", targets: ["DiagramCatalog"]),
        .library(name: "DiagramProjection", targets: ["DiagramProjection"]),
        .library(name: "DiagramPreparation", targets: ["DiagramPreparation"]),
        .library(name: "DiagramRuntime", targets: ["DiagramRuntime"]),
        .library(name: "DiagramViews", targets: ["DiagramViews"]),
        // One program under its short and its former name.
        .executable(name: "dgc", targets: ["DiagramEngineCLI"]),
        .executable(name: "diagram-engine", targets: ["DiagramEngineCLI"]),
    ],
    dependencies: [
        // The only provider of the module `DesignTokens`, which `DiagramCatalog` re-exports. The trait
        // carries the published API: without it `Theme`, `TokenValue` and `resolve(context:)` are absent.
        // Called Swift-Styles before 2.0.
        .package(url: "https://github.com/ThorFuchs/Swift-Style-Engine.git", from: "2.0.0",
                 traits: ["FontResolution"]),
        .package(url: "https://github.com/ThorFuchs/Swift-Color.git", from: "0.2.1"),
        // The contracts of the diagram types. They are written there and nowhere else.
        .package(url: "https://github.com/ThorFuchs/Swift-Diagram-Catalog.git", from: "1.8.0"),
        .package(url: "https://github.com/ThorFuchs/Swift-Liquid.git", from: "4.0.2"),
        .package(url: "https://github.com/ThorFuchs/Swift-JSON.git", from: "2.0.0"),
        // The arithmetic of `DiagramPreparation`. 1.0 is the first version with pipelines.
        .package(url: "https://github.com/ThorFuchs/Swift-Pivot.git", from: "1.0.0"),
        // 0.4.1 is the first version with `DiagramStyle.values` and `grid`, 0.4.0 the first with `DiagramScene`.
        // 0.3.2 and Composition 0.2 are the first versions without Swift-DesignTokens. Older ones bring a
        // second `DesignTokens` target into the graph, which SwiftPM refuses.
        .package(url: "https://github.com/ThorFuchs/Swift-DiagramKit.git", from: "0.4.1"),
        // The first versions with the notebook look.
        .package(url: "https://github.com/ThorFuchs/Swift-Mermaid.git", from: "0.5.1"),
        .package(url: "https://github.com/ThorFuchs/Swift-ECharts.git", from: "0.4.0"),
        .package(url: "https://github.com/ThorFuchs/Swift-Vega-Lite.git", from: "0.3.0"),
        .package(url: "https://github.com/ThorFuchs/Swift-AntV.git", from: "0.3.0"),
        .package(url: "https://github.com/ThorFuchs/Swift-GraphViz.git", from: "0.2.0"),
        .package(url: "https://github.com/ThorFuchs/Swift-PlantUML.git", from: "0.3.0"),
        .package(url: "https://github.com/ThorFuchs/Swift-Plot.git", from: "0.2.0"),
        // Draws the PDF of a chart after gradients and patterns are put into its SVG.
        .package(url: "https://github.com/ThorFuchs/Swift-VectorKit.git", from: "0.3.0"),
        // Cartography 0.6.0 and Graph-Graphics 0.4.0 are the first versions that draw the
        // gradients and patterns of a document style; Color-Graphics 0.2.0 and Typography-Graphics 0.4.0 take its colours.
        .package(url: "https://github.com/ThorFuchs/Swift-Composition-Graphics.git", from: "0.11.0"),
        .package(url: "https://github.com/ThorFuchs/Swift-Temporal-Graphics.git", from: "0.6.1"),
        .package(url: "https://github.com/ThorFuchs/Swift-Color-Graphics.git", from: "0.2.0"),
        // Typography specimens: the TypographyDiagrams adapter over Swift-Typography's glyph geometry.
        // 0.4.0 is the first version with `FontStack`, which measures the charts.
        .package(url: "https://github.com/ThorFuchs/Swift-Typography.git", from: "0.4.0"),
        .package(url: "https://github.com/ThorFuchs/Swift-Fonts.git", from: "0.3.1"),
        .package(url: "https://github.com/ThorFuchs/Swift-Typography-Graphics.git", from: "0.4.0"),
        .package(url: "https://github.com/ThorFuchs/Swift-Cartography.git", from: "0.7.0"),
        // The first versions that lay out charts and graphs in the scene of Swift-DiagramKit.
        .package(url: "https://github.com/ThorFuchs/Swift-Chart-Graphics.git", from: "0.11.0"),
        .package(url: "https://github.com/ThorFuchs/Swift-Graph-Graphics.git", from: "0.6.0", traits: ["DiagramScene"]),
    ],
    targets: [
        .target(name: "Diagrams", dependencies: [.product(name: "DiagramKit", package: "Swift-DiagramKit")]),
        .target(
            name: "DiagramEngines",
            dependencies: nativeGraphics + [
                "Diagrams", "DiagramRuntime",
                // Diagram documents, the language `diagram`: computed, projected and then drawn by the other engines.
                "DiagramPreparation", "DiagramProjection", "DiagramCatalog",
                .product(name: "JSON", package: "Swift-JSON"),
                // The tiles of patterns.
                .product(name: "ColorKit", package: "Swift-Color"),
                .product(name: "Paint", package: "Swift-Color"),
                // WebKit and JavaScriptCore: Apple platforms only.
                .product(name: "Mermaid", package: "Swift-Mermaid", condition: .when(platforms: apple)),
                .product(name: "ECharts", package: "Swift-ECharts", condition: .when(platforms: apple)),
                .product(name: "VegaLite", package: "Swift-Vega-Lite", condition: .when(platforms: apple)),
                // Swift-AntV links Swift-VectorKit's Rust bridge, which has no visionOS build.
                .product(name: "AntV", package: "Swift-AntV", condition: .when(platforms: [.macOS, .iOS])),
                .product(name: "GraphViz", package: "Swift-GraphViz", condition: .when(platforms: [.macOS, .iOS])),
                .product(name: "PlantUML", package: "Swift-PlantUML", condition: .when(platforms: [.macOS, .iOS])),
                .product(name: "Plot", package: "Swift-Plot", condition: .when(platforms: [.macOS, .iOS])),
                .product(name: "VectorKit", package: "Swift-VectorKit", condition: .when(platforms: apple)),
                // Native Swift on CoreGraphics: widget markup and R0 composition requests.
                .product(name: "CompositionDiagrams", package: "Swift-Composition-Graphics",
                         condition: .when(platforms: apple)),
                .product(name: "CompositionLayout", package: "Swift-Composition-Graphics",
                         condition: .when(platforms: apple)),
                .product(name: "CompositionTokens", package: "Swift-Composition-Graphics",
                         condition: .when(platforms: apple)),
                // CoreText and CryptoKit: calendars and clocks on macOS and iOS (the package declares no visionOS).
                .product(name: "TemporalDiagrams", package: "Swift-Temporal-Graphics",
                         condition: .when(platforms: [.macOS, .iOS])),
                // Colour specimens on Swift-Color; PDF with CoreGraphics (the package declares macOS and iOS).
                .product(name: "ColorGraphicsDiagrams", package: "Swift-Color-Graphics",
                         condition: .when(platforms: [.macOS, .iOS])),
                // Typography specimens from exact Swift-Fonts faces: CoreText on Apple, HarfBuzz/FreeType on
                // Linux. The adapter package declares macOS and iOS. On Linux it draws SVG but no PDF, so
                // `standardRegistrations` leaves it out there; clients and tests can still call it directly.
                .product(name: "TypographyDiagrams", package: "Swift-Typography-Graphics",
                         condition: .when(platforms: [.macOS, .iOS, .linux])),
                // Maps from the bundled Natural Earth 1:50m pack; PDF with CoreGraphics and CoreText.
                .product(name: "MapDiagrams", package: "Swift-Cartography",
                         condition: .when(platforms: [.macOS, .iOS])),
            ]
        ),
        .target(
            name: "DiagramCatalog",
            dependencies: [
                "Diagrams", .product(name: "DesignTokens", package: "Swift-Style-Engine"),
                .product(name: "DiagramProfiles", package: "Swift-Diagram-Catalog"),
                .product(name: "JSON", package: "Swift-JSON"),
            ],
            resources: [.copy("Resources")]
        ),
        .target(
            name: "DiagramProjection",
            dependencies: [
                "Diagrams", "DiagramCatalog", "DiagramRuntime",
                .product(name: "ColorKit", package: "Swift-Color"),
                .product(name: "Liquid", package: "Swift-Liquid"),
                .product(name: "JSON", package: "Swift-JSON"),
            ],
            resources: [.copy("Resources")]
        ),
        .target(
            name: "DiagramPreparation",
            dependencies: [
                "DiagramCatalog", "DiagramProjection",
                .product(name: "JSON", package: "Swift-JSON"),
                .product(name: "Pivot", package: "Swift-Pivot"),
                .product(name: "PivotStatistics", package: "Swift-Pivot"),
            ]
        ),
        .target(name: "DiagramRuntime", dependencies: ["Diagrams"]),
        .target(name: "DiagramViews", dependencies: [
            "DiagramRuntime", .product(name: "DiagramKitUI", package: "Swift-DiagramKit", condition: .when(platforms: apple)),
        ]),
        .executableTarget(
            name: "DiagramEngineCLI",
            dependencies: ["DiagramRuntime", "DiagramEngines", "DiagramPreparation", "DiagramProjection", "DiagramCatalog",
                           .product(name: "JSON", package: "Swift-JSON")]
        ),
        .testTarget(name: "DiagramEngineCLITests", dependencies: ["DiagramEngineCLI", "DiagramRuntime", "DiagramEngines"]),
        .testTarget(name: "DiagramsTests", dependencies: ["Diagrams"]),
        .testTarget(name: "DiagramRuntimeTests", dependencies: ["DiagramRuntime"]),
        .testTarget(
            name: "DiagramEngineTests",
            dependencies: nativeGraphics + [
                "DiagramRuntime", "DiagramEngines", "DiagramProjection", "DiagramCatalog",
                .product(name: "JSON", package: "Swift-JSON"),
                .product(name: "TypographyDiagrams", package: "Swift-Typography-Graphics",
                         condition: .when(platforms: [.macOS, .iOS, .linux])),
            ]
        ),
        .testTarget(name: "DiagramEnginesTests", dependencies: ["DiagramEngines", "DiagramProjection"]),
        .testTarget(name: "DiagramCatalogTests",
                    dependencies: ["DiagramCatalog", .product(name: "DiagramProfiles", package: "Swift-Diagram-Catalog")]),
        .testTarget(name: "DiagramProjectionTests",
                    dependencies: ["DiagramProjection", .product(name: "JSON", package: "Swift-JSON"),
                                   .product(name: "Liquid", package: "Swift-Liquid"),
                                   // Portable. The renderer's own icons and widths, against what the projector assumes.
                                   .product(name: "CompositionCore", package: "Swift-Composition-Graphics"),
                                   .product(name: "CompositionTemplates", package: "Swift-Composition-Graphics"),
                                   .product(name: "CompositionLayout", package: "Swift-Composition-Graphics",
                                            condition: .when(platforms: apple + [.linux]))],
                    resources: [.copy("Fixtures")]),
        .testTarget(name: "DiagramPreparationTests",
                    dependencies: nativeGraphics + ["DiagramPreparation", "DiagramProjection", "DiagramCatalog", "DiagramRuntime", "DiagramEngines",
                                   .product(name: "DiagramProfiles", package: "Swift-Diagram-Catalog"),
                                   .product(name: "JSON", package: "Swift-JSON"),
                                   .product(name: "Pivot", package: "Swift-Pivot"),
                                   .product(name: "PivotStatistics", package: "Swift-Pivot")],
                    resources: [.copy("Fixtures")]),
    ],
    swiftLanguageModes: [.v6]
)
