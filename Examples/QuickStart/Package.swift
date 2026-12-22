// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

let package = Package(
    name: "QuickStart",
    platforms: [.macOS(.v15), .iOS(.v18), .visionOS(.v2)],
    dependencies: [
        .package(name: "Swift-Diagram-Engine", path: "../..")
    ],
    targets: [
        .executableTarget(name: "RenderDiagram", dependencies: [
            .product(name: "Diagrams", package: "Swift-Diagram-Engine"),
            .product(name: "DiagramEngines", package: "Swift-Diagram-Engine"),
            .product(name: "DiagramRuntime", package: "Swift-Diagram-Engine"),
        ]),
        .executableTarget(name: "ProjectData", dependencies: [
            .product(name: "DiagramCatalog", package: "Swift-Diagram-Engine"),
            .product(name: "DiagramEngines", package: "Swift-Diagram-Engine"),
            .product(name: "DiagramProjection", package: "Swift-Diagram-Engine"),
            .product(name: "DiagramRuntime", package: "Swift-Diagram-Engine"),
        ]),
    ],
    swiftLanguageModes: [.v6]
)
