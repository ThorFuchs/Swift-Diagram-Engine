// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// Swift-Diagrams bundles the diagram engine packages behind one protocol.
//
// - `Diagrams` is the engine-free core: languages, requests, artwork, errors,
//   the `DiagramEngine` protocol and the `DiagramRegistry`. Consumers that
//   only route diagrams (SwiftUI-MD, Swift-MD) depend on it alone.
// - `DiagramEngines` links the engines and adapts each one to the protocol.
//   Apps depend on it and call `DiagramRegistry.standard()`.
//
// Every engine is a released version with a minor-compatible range: the
// engines are pre-1.0, so a new minor may change their API or output.
// Swift-GraphViz and Swift-PlantUML join with the first Swift-GraphViz
// release, whose prebuilt bridge they need; their adapters are already in
// `DiagramEngines` behind `#if canImport`.
let package = Package(
    name: "Swift-Diagrams",
    platforms: [.macOS(.v15), .iOS(.v18), .visionOS(.v2)],
    products: [
        .library(name: "Diagrams", targets: ["Diagrams"]),
        .library(name: "DiagramEngines", targets: ["DiagramEngines"]),
    ],
    dependencies: [
        .package(url: "https://github.com/ThorFuchs/Swift-Mermaid.git", .upToNextMinor(from: "0.4.0")),
        .package(url: "https://github.com/ThorFuchs/Swift-ECharts.git", .upToNextMinor(from: "0.2.0")),
        .package(url: "https://github.com/ThorFuchs/Swift-Vega-Lite.git", .upToNextMinor(from: "0.1.0")),
        .package(url: "https://github.com/ThorFuchs/Swift-AntV.git", .upToNextMinor(from: "0.1.0")),
        // .package(url: "https://github.com/ThorFuchs/Swift-GraphViz.git", .upToNextMinor(from: "0.1.0")),
        // .package(url: "https://github.com/ThorFuchs/Swift-PlantUML.git", .upToNextMinor(from: "0.1.0")),
    ],
    targets: [
        .target(name: "Diagrams"),
        .target(
            name: "DiagramEngines",
            dependencies: [
                "Diagrams",
                .product(name: "Mermaid", package: "Swift-Mermaid"),
                .product(name: "ECharts", package: "Swift-ECharts"),
                .product(name: "VegaLite", package: "Swift-Vega-Lite"),
                // Swift-AntV links Swift-VectorKit's Rust bridge, which has no visionOS build.
                .product(name: "AntV", package: "Swift-AntV", condition: .when(platforms: [.macOS, .iOS])),
                // .product(name: "GraphViz", package: "Swift-GraphViz", condition: .when(platforms: [.macOS, .iOS])),
                // .product(name: "PlantUML", package: "Swift-PlantUML", condition: .when(platforms: [.macOS, .iOS])),
            ]
        ),
        .testTarget(name: "DiagramsTests", dependencies: ["Diagrams"]),
        .testTarget(name: "DiagramEnginesTests", dependencies: ["DiagramEngines"]),
    ],
    swiftLanguageModes: [.v6]
)
