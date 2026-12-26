// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// A host that draws control flows with the native layout, or with Graphviz when it links that provider itself:
//
//   swift run GraphClient out
//   GRAPH_CLIENT_GRAPHVIZ=1 swift run --scratch-path .build/graphviz GraphClient out    (macOS)
//
// The trait `Graphviz` belongs to Swift-Graph-Graphics. Swift-Diagram-Engine doesn't set it.
let withGraphviz = Context.environment["GRAPH_CLIENT_GRAPHVIZ"] == "1"

let package = Package(
    name: "GraphClient",
    platforms: [.macOS(.v15), .iOS(.v18)],
    dependencies: [
        .package(name: "Swift-Diagram-Engine", path: "../.."),
        .package(url: "https://github.com/ThorFuchs/Swift-Graph-Graphics.git", from: "0.4.0", traits: withGraphviz ? ["Graphviz"] : []),
    ],
    targets: [
        .executableTarget(
            name: "GraphClient",
            dependencies: [
                .product(name: "DiagramEngines", package: "Swift-Diagram-Engine"),
                .product(name: "DiagramRuntime", package: "Swift-Diagram-Engine"),
                .product(name: "GraphGraphicsCore", package: "Swift-Graph-Graphics"),
            ] + (withGraphviz ? [.product(name: "GraphGraphicsGraphviz", package: "Swift-Graph-Graphics")] : []),
            swiftSettings: withGraphviz ? [.define("GRAPH_CLIENT_GRAPHVIZ")] : []),
    ],
    swiftLanguageModes: [.v6]
)
