// swift-tools-version: 6.4
import PackageDescription

// Swift Diagram Gallery: every diagram engine of the Swift diagram family in
// one macOS 27 app, with a gallery of examples and a playground. The library
// holds the whole app; `swift run diagram-gallery` opens it, and
// App/DiagramGallery.xcodeproj builds a sandboxed Mac app around it.
//
// Until the engines release their example catalogues and the fixes these
// examples rely on, the gallery follows their `claude/example-catalog`
// branches; each switches to `from:` with its next release.
let package = Package(
    name: "DiagramGallery",
    platforms: [.macOS(.v27)],
    products: [
        .library(name: "DiagramGallery", targets: ["DiagramGallery"]),
        .executable(name: "diagram-gallery", targets: ["DiagramGalleryMac"]),
    ],
    dependencies: [
        .package(url: "https://github.com/ThorFuchs/Swift-Mermaid.git", branch: "claude/example-catalog"),
        .package(url: "https://github.com/ThorFuchs/Swift-KaTeX.git", branch: "claude/example-catalog"),
        .package(url: "https://github.com/ThorFuchs/Swift-ECharts.git", branch: "claude/example-catalog"),
        .package(url: "https://github.com/ThorFuchs/Swift-Vega-Lite.git", branch: "claude/example-catalog"),
        .package(url: "https://github.com/ThorFuchs/Swift-AntV.git", branch: "claude/example-catalog"),
        // The diagram grammars shipped in 1.6.0.
        .package(url: "https://github.com/ThorFuchs/Swift-Highlight.git", from: "1.6.0"),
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
