// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// A host without SwiftUI that starts from data: one dataset, the views that
// fit it, and only the outputs this device can draw.
let package = Package(
    name: "DatasetClient",
    platforms: [.macOS(.v15), .iOS(.v18), .visionOS(.v2)],
    dependencies: [
        .package(name: "Swift-Diagram-Engine", path: "../.."),
        .package(url: "https://github.com/ThorFuchs/Swift-JSON.git", .upToNextMinor(from: "1.14.0")),
    ],
    targets: [
        .executableTarget(name: "DatasetClient", dependencies: [
            .product(name: "DiagramEngines", package: "Swift-Diagram-Engine"),
            .product(name: "DiagramProjection", package: "Swift-Diagram-Engine"),
            .product(name: "DiagramRuntime", package: "Swift-Diagram-Engine"),
            .product(name: "JSON", package: "Swift-JSON"),
        ]),
    ],
    swiftLanguageModes: [.v6]
)
