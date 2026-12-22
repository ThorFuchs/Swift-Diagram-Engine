// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// Draws the documentation site's gallery with the engine of a checkout and
// reports what that engine registers. Scripts/Docs/site.sh points the path at
// the documented revision.
let package = Package(
    name: "SiteGallery",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(name: "Swift-Diagram-Engine", path: "../..")
    ],
    targets: [
        .executableTarget(name: "SiteGallery", dependencies: [
            .product(name: "DiagramCatalog", package: "Swift-Diagram-Engine"),
            .product(name: "DiagramEngines", package: "Swift-Diagram-Engine"),
            .product(name: "DiagramProjection", package: "Swift-Diagram-Engine"),
            .product(name: "DiagramRuntime", package: "Swift-Diagram-Engine"),
            .product(name: "Diagrams", package: "Swift-Diagram-Engine"),
        ]),
    ],
    swiftLanguageModes: [.v6]
)
