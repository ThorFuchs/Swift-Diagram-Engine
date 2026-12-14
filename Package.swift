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
// Engines that have no release yet are pinned to a tested revision. Before
// Swift-Diagrams is tagged, every pin must become a `from:` requirement,
// because a versioned package can't depend on a revision.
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
        .package(url: "https://github.com/ThorFuchs/Swift-Mermaid.git", from: "0.3.0"),
        .package(url: "https://github.com/ThorFuchs/Swift-ECharts.git", from: "0.1.0"),
        // No release yet: main as of 2026-12-14 (CI green).
        .package(url: "https://github.com/ThorFuchs/Swift-Vega-Lite.git", revision: "167a5d7055d6bf827bffe61833fd8e4d4b1a0ac2"),
        // No release yet: claude/initial-engine as of 2026-12-14 (CI green).
        .package(url: "https://github.com/ThorFuchs/Swift-AntV.git", revision: "c136863aee21a1d4b1c218ba51744d5995090ee0"),
        // .package(url: "https://github.com/ThorFuchs/Swift-GraphViz.git", from: "0.1.0"),
        // .package(url: "https://github.com/ThorFuchs/Swift-PlantUML.git", from: "0.1.0"),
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
