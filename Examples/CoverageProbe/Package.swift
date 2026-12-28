// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// Observes what one build of the engine does with every type of the catalogue: Docs/ProfileCoverage.md.
// It uses public API only, so the same probe reads any revision. COVERAGE_ENGINE names another checkout.
let engine = Context.environment["COVERAGE_ENGINE"] ?? "../.."

let package = Package(
    name: "CoverageProbe",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(name: "Swift-Diagram-Engine", path: engine),
        .package(url: "https://github.com/ThorFuchs/Swift-Diagram-Catalog.git", from: "1.7.0"),
        .package(url: "https://github.com/ThorFuchs/Swift-JSON.git", from: "2.0.0"),
        // Digests on Linux; Apple platforms have CryptoKit.
        .package(url: "https://github.com/apple/swift-crypto.git", "5.2.0"..<"6.0.0"),
    ],
    targets: [
        .target(name: "ProfileCoverage", dependencies: [
            .product(name: "DiagramCatalog", package: "Swift-Diagram-Engine"),
            .product(name: "DiagramPreparation", package: "Swift-Diagram-Engine"),
            .product(name: "DiagramProjection", package: "Swift-Diagram-Engine"),
            .product(name: "DiagramRuntime", package: "Swift-Diagram-Engine"),
            .product(name: "DiagramProfiles", package: "Swift-Diagram-Catalog"),
            .product(name: "JSON", package: "Swift-JSON"),
            .product(name: "Crypto", package: "swift-crypto", condition: .when(platforms: [.linux])),
        ]),
        .executableTarget(name: "CoverageProbe", dependencies: [
            "ProfileCoverage",
            .product(name: "DiagramEngines", package: "Swift-Diagram-Engine"),
        ]),
        .testTarget(name: "ProfileCoverageTests", dependencies: [
            "ProfileCoverage",
            .product(name: "DiagramCatalog", package: "Swift-Diagram-Engine"),
            .product(name: "DiagramProjection", package: "Swift-Diagram-Engine"),
            .product(name: "DiagramRuntime", package: "Swift-Diagram-Engine"),
        ]),
    ],
    swiftLanguageModes: [.v6]
)
