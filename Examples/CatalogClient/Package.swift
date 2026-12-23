// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// A client of the catalogue and its design tokens that names no token
// package: it imports only `DiagramCatalog` and gets `Theme`, `TokenValue`
// and `DTCGResolver` through the re-export.
let package = Package(
    name: "CatalogClient",
    platforms: [.macOS(.v15), .iOS(.v18), .visionOS(.v2)],
    dependencies: [.package(name: "Swift-Diagram-Engine", path: "../..")],
    targets: [
        .executableTarget(
            name: "CatalogClient",
            dependencies: [.product(name: "DiagramCatalog", package: "Swift-Diagram-Engine")],
            resources: [.copy("Prior")]),
    ],
    swiftLanguageModes: [.v6]
)
