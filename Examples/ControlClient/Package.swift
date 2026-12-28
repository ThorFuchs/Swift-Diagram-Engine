// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// A host of its own that checks the control groups of tools/coverage/fixtures.json where no renderer is linked: it reads
// the projected sources with the packages that draw them. CONTROL_ENGINE names another checkout of the engine.
let engine = Context.environment["CONTROL_ENGINE"] ?? "../.."

let package = Package(
    name: "ControlClient",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(name: "Swift-Diagram-Engine", path: engine),
        .package(url: "https://github.com/ThorFuchs/Swift-Cartography.git", from: "0.7.0"),
        .package(url: "https://github.com/ThorFuchs/Swift-Chart-Graphics.git", from: "0.9.0"),
    ],
    targets: [
        .executableTarget(name: "ControlClient", dependencies: [
            .product(name: "DiagramCatalog", package: "Swift-Diagram-Engine"),
            .product(name: "DiagramProjection", package: "Swift-Diagram-Engine"),
            .product(name: "MapDiagrams", package: "Swift-Cartography"),
            .product(name: "CartographyMap", package: "Swift-Cartography"),
            .product(name: "ChartGraphicsCore", package: "Swift-Chart-Graphics"),
        ]),
    ],
    swiftLanguageModes: [.v6]
)
