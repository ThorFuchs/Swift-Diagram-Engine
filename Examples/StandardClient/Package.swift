// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// A host with the standard registry: both reference paths through one
// runtime, without SwiftUI.
let package = Package(
    name: "StandardClient",
    platforms: [.macOS(.v15), .iOS(.v18), .visionOS(.v2)],
    dependencies: [.package(name: "Swift-Diagram-Engine", path: "../..")],
    targets: [
        .executableTarget(name: "StandardClient", dependencies: [
            .product(name: "DiagramEngines", package: "Swift-Diagram-Engine"),
            .product(name: "DiagramProjection", package: "Swift-Diagram-Engine"),
            .product(name: "DiagramRuntime", package: "Swift-Diagram-Engine"),
        ]),
    ],
    swiftLanguageModes: [.v6]
)
