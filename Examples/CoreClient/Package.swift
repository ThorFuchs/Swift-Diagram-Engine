// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// A host that routes diagrams without linking any backend: it imports only
// `Diagrams` and `DiagramRuntime` and registers its own engine.
let package = Package(
    name: "CoreClient",
    platforms: [.macOS(.v15), .iOS(.v18), .visionOS(.v2)],
    dependencies: [.package(name: "Swift-Diagram-Engine", path: "../..")],
    targets: [
        .executableTarget(name: "CoreClient", dependencies: [
            .product(name: "Diagrams", package: "Swift-Diagram-Engine"),
            .product(name: "DiagramRuntime", package: "Swift-Diagram-Engine"),
        ]),
        // The same without the runtime: only the request, artwork and registry types.
        .executableTarget(name: "DiagramsClient", dependencies: [
            .product(name: "Diagrams", package: "Swift-Diagram-Engine"),
        ]),
    ],
    swiftLanguageModes: [.v6]
)
