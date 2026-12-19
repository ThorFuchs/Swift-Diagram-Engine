// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// The migration baseline: the same raw Mermaid request through the old
// package identity, Swift-Diagrams at the migrated revision. Built on its
// own; a client can't link both packages, they declare the same products.
let package = Package(
    name: "BaselineClient",
    platforms: [.macOS(.v15), .iOS(.v18), .visionOS(.v2)],
    dependencies: [
        .package(url: "https://github.com/ThorFuchs/Swift-Diagrams.git",
                 revision: "8a766534ba3a009bad378cebc789ea5b3deeacd0"),
    ],
    targets: [
        .executableTarget(name: "BaselineClient", dependencies: [
            .product(name: "DiagramEngines", package: "Swift-Diagrams"),
        ]),
    ],
    swiftLanguageModes: [.v6]
)
