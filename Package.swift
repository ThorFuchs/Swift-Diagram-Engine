// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// Swift-Diagrams bundles the diagram engine packages behind one protocol.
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
//   Schemas, and payload validation. Its YAML sources live in `catalog/`;
//   `tools/build_swift_resources.py` projects them into JSON resources. It
//   links no engine; style tokens come from Swift-DesignTokens.
//
// Every engine is a released version with a minor-compatible range: the
// engines are pre-1.0, so a new minor may change their API or output.
// AntV G2, Graphviz and PlantUML link Rust bridges and are macOS and iOS only.
//
// The dependency graph of the family runs one way:
//
//   Swift-Fonts → Swift-Typography ─┐
//                 Swift-Color ──────┴→ Swift-DesignTokens → Swift-DiagramKit → engines → Swift-Diagrams
let package = Package(
    name: "Swift-Diagrams",
    platforms: [.macOS(.v15), .iOS(.v18), .visionOS(.v2)],
    products: [
        .library(name: "Diagrams", targets: ["Diagrams"]),
        .library(name: "DiagramEngines", targets: ["DiagramEngines"]),
        .library(name: "DiagramCatalog", targets: ["DiagramCatalog"]),
    ],
    dependencies: [
        .package(url: "https://github.com/ThorFuchs/Swift-DesignTokens.git", .upToNextMinor(from: "0.2.0")),
        .package(url: "https://github.com/ThorFuchs/Swift-DiagramKit.git", .upToNextMinor(from: "0.3.0")),
        .package(url: "https://github.com/ThorFuchs/Swift-Mermaid.git", .upToNextMinor(from: "0.4.1")),
        .package(url: "https://github.com/ThorFuchs/Swift-ECharts.git", .upToNextMinor(from: "0.2.1")),
        .package(url: "https://github.com/ThorFuchs/Swift-Vega-Lite.git", .upToNextMinor(from: "0.1.1")),
        .package(url: "https://github.com/ThorFuchs/Swift-AntV.git", .upToNextMinor(from: "0.1.1")),
        .package(url: "https://github.com/ThorFuchs/Swift-GraphViz.git", .upToNextMinor(from: "0.1.0")),
        .package(url: "https://github.com/ThorFuchs/Swift-PlantUML.git", .upToNextMinor(from: "0.1.0")),
        .package(url: "https://github.com/ThorFuchs/Swift-Plot.git", .upToNextMinor(from: "0.1.0")),
    ],
    targets: [
        .target(name: "Diagrams", dependencies: [.product(name: "DiagramKit", package: "Swift-DiagramKit")]),
        .target(
            name: "DiagramEngines",
            dependencies: [
                "Diagrams",
                .product(name: "Mermaid", package: "Swift-Mermaid"),
                .product(name: "ECharts", package: "Swift-ECharts"),
                .product(name: "VegaLite", package: "Swift-Vega-Lite"),
                // Swift-AntV links Swift-VectorKit's Rust bridge, which has no visionOS build.
                .product(name: "AntV", package: "Swift-AntV", condition: .when(platforms: [.macOS, .iOS])),
                .product(name: "GraphViz", package: "Swift-GraphViz", condition: .when(platforms: [.macOS, .iOS])),
                .product(name: "PlantUML", package: "Swift-PlantUML", condition: .when(platforms: [.macOS, .iOS])),
                .product(name: "Plot", package: "Swift-Plot", condition: .when(platforms: [.macOS, .iOS])),
            ]
        ),
        .target(
            name: "DiagramCatalog",
            dependencies: ["Diagrams", .product(name: "DesignTokens", package: "Swift-DesignTokens")],
            resources: [.copy("Resources")]
        ),
        .testTarget(name: "DiagramsTests", dependencies: ["Diagrams"]),
        .testTarget(name: "DiagramEnginesTests", dependencies: ["DiagramEngines"]),
        .testTarget(name: "DiagramCatalogTests", dependencies: ["DiagramCatalog"]),
    ],
    swiftLanguageModes: [.v6]
)
