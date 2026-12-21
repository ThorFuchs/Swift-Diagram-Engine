// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// Swift Diagram Gallery: the demo and showcase app of Swift-Diagram-Engine,
// for macOS 27. It lives in the engine repository and builds against the
// engine in the same checkout (`path: "../.."`), so every change to the
// engine shows up here at once and the app shows exactly what the engine
// draws: every diagram goes through `DiagramRuntime` over the engine's
// standard registry, and the Projections page through its catalogue and
// Liquid projection.
//
// The library holds the whole app; `swift run diagram-gallery` opens it, and
// App/DiagramGallery.xcodeproj builds a sandboxed Mac app around it. The app
// is a separate package so that the engine's own manifest keeps its platform
// floor (macOS 15, iOS 18, visionOS 2) and never depends on the editor.
let package = Package(
    name: "DiagramGallery",
    platforms: [.macOS(.v27)],
    products: [
        .library(name: "DiagramGallery", targets: ["DiagramGallery"]),
        .executable(name: "diagram-gallery", targets: ["DiagramGalleryMac"]),
    ],
    dependencies: [
        .package(name: "Swift-Diagram-Engine", path: "../.."),
        // Not imported here; pins the engine's DesignTokens to the CT-D01 candidate of the shared
        // Wave 2 graph (Swift-Typography#22) instead of release 0.2.x.
        .package(url: "https://github.com/ThorFuchs/Swift-DesignTokens.git", revision: "219b5643d31b863bd5968ae2c147f9481a11013c"),
        // The code editor and the diagram grammars (shipped in 1.6.0).
        .package(url: "https://github.com/ThorFuchs/Swift-Highlight.git", from: "1.6.0"),
    ],
    targets: [
        .target(
            name: "DiagramGallery",
            dependencies: [
                .product(name: "Diagrams", package: "Swift-Diagram-Engine"),
                .product(name: "DiagramEngines", package: "Swift-Diagram-Engine"),
                .product(name: "DiagramRuntime", package: "Swift-Diagram-Engine"),
                .product(name: "DiagramCatalog", package: "Swift-Diagram-Engine"),
                .product(name: "DiagramProjection", package: "Swift-Diagram-Engine"),
                .product(name: "SwiftHighlight", package: "Swift-Highlight"),
                .product(name: "SwiftHighlightEditor", package: "Swift-Highlight"),
            ],
            resources: [.copy("Resources/Examples"), .copy("Resources/Datasets")]
        ),
        .executableTarget(name: "DiagramGalleryMac", dependencies: ["DiagramGallery"]),
        .testTarget(name: "DiagramGalleryTests", dependencies: ["DiagramGallery"]),
    ],
    swiftLanguageModes: [.v6]
)
