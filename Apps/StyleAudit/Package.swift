// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// Draws every projection and every gallery example in four styles, so that
// `analyze.py` can say which style elements reach which engine.
let package = Package(
    name: "StyleAudit",
    platforms: [.macOS(.v15)],
    dependencies: [.package(name: "Swift-Diagram-Engine", path: "../..")],
    targets: [
        .executableTarget(name: "StyleAudit", dependencies: [
            .product(name: "Diagrams", package: "Swift-Diagram-Engine"),
            .product(name: "DiagramEngines", package: "Swift-Diagram-Engine"),
            .product(name: "DiagramRuntime", package: "Swift-Diagram-Engine"),
            .product(name: "DiagramCatalog", package: "Swift-Diagram-Engine"),
            .product(name: "DiagramProjection", package: "Swift-Diagram-Engine"),
        ]),
    ],
    swiftLanguageModes: [.v6]
)
