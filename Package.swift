// swift-tools-version: 6.4
import PackageDescription

// Swift Diagram Gallery: every diagram engine of the Swift diagram family in
// one macOS 27 app, with a gallery of examples and a playground. The library
// holds the whole app; `swift run diagram-gallery` opens it, and
// App/DiagramGallery.xcodeproj builds a sandboxed Mac app around it.
//
// Engines that are not released yet are followed on their branches. Each
// switches to `from:` with its first release.
let package = Package(
    name: "DiagramGallery",
    platforms: [.macOS(.v27)],
    products: [
        .library(name: "DiagramGallery", targets: ["DiagramGallery"]),
        .executable(name: "diagram-gallery", targets: ["DiagramGalleryMac"]),
    ],
    dependencies: [
        .package(url: "https://github.com/ThorFuchs/Swift-Mermaid.git", from: "0.3.0"),
        .package(url: "https://github.com/ThorFuchs/Swift-KaTeX.git", from: "0.6.0"),
        .package(url: "https://github.com/ThorFuchs/Swift-Typst.git", from: "1.2.0"),
        .package(url: "https://github.com/ThorFuchs/Swift-ECharts.git", from: "0.1.0"),
        .package(url: "https://github.com/ThorFuchs/Swift-Vega-Lite.git", branch: "claude/vectorkit-pdf"),
        .package(url: "https://github.com/ThorFuchs/Swift-AntV.git", branch: "claude/initial-engine"),
        .package(url: "https://github.com/ThorFuchs/Swift-Highlight.git", branch: "claude/diagram-grammars"),
        // Swift-GraphViz and Swift-PlantUML join with the first Swift-GraphViz
        // release, whose bridge download they need:
        // .package(url: "https://github.com/ThorFuchs/Swift-GraphViz.git", from: "0.1.0"),
        // .package(url: "https://github.com/ThorFuchs/Swift-PlantUML.git", from: "0.1.0"),
    ],
    targets: [
        .target(
            name: "DiagramGallery",
            dependencies: [
                .product(name: "Mermaid", package: "Swift-Mermaid"),
                .product(name: "KaTeX", package: "Swift-KaTeX"),
                .product(name: "SwiftTypst", package: "Swift-Typst"),
                .product(name: "ECharts", package: "Swift-ECharts"),
                .product(name: "VegaLite", package: "Swift-Vega-Lite"),
                .product(name: "AntV", package: "Swift-AntV"),
                .product(name: "SwiftHighlight", package: "Swift-Highlight"),
                .product(name: "SwiftHighlightEditor", package: "Swift-Highlight"),
                // .product(name: "GraphViz", package: "Swift-GraphViz"),
                // .product(name: "PlantUML", package: "Swift-PlantUML"),
            ],
            resources: [.copy("Resources/Examples")]
        ),
        .executableTarget(name: "DiagramGalleryMac", dependencies: ["DiagramGallery"]),
        .testTarget(name: "DiagramGalleryTests", dependencies: ["DiagramGallery"]),
    ],
    swiftLanguageModes: [.v6]
)
