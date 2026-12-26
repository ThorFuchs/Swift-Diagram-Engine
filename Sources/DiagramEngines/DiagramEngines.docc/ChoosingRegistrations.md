# Choosing registrations

Offer fewer languages, or configure one renderer.

## Offer fewer languages

`DiagramRegistry.standard()` registers everything this platform links. To offer
less, pick registrations and pass the registry to a runtime:

<!-- doc-examples: apple -->
```swift
import DiagramEngines
import DiagramRuntime
import Diagrams

let registry = try DiagramRegistry([
    MermaidDiagramEngine.registration,
    GraphvizDiagramEngine.registration,
])
let runtime = DiagramRuntime(registry: registry, capabilities: DiagramRegistry.standardCapabilities)
```

With the standard capabilities the runtime can say that PlantUML exists but is
not registered here. Without them it only knows that nobody claims the language.

This choice affects what runs, not what is linked: the package links all
renderers of the platform. To keep them out of a binary, depend on `Diagrams`
and `DiagramRuntime` and on the renderer packages you want.

## The layout of control flows

Control flows are placed natively. A host that links another
`GraphLayoutProvider` can choose it for `graphs/workflow/control-flow`, such as
Graphviz through the trait `Graphviz` of Swift-Graph-Graphics 0.4:

<!-- doc-examples: skip -->
```swift
import DiagramEngines
import Diagrams
import GraphGraphicsGraphviz

let own = GraphGraphicsDiagramEngine.registration(flowLayout: GraphvizGraphLayout())
let registry = try DiagramRegistry(
    DiagramRegistry.standardRegistrations.filter { $0.descriptor.language != .graph } + [own])
```

This package doesn't set the trait and links no such provider. The other types
keep their layout. A provider that fails or lacks a feature is an error, and
the native layout doesn't take its place. The language `graphviz`, which draws
DOT sources, is separate and always there on macOS and iOS.
`Examples/GraphClient` is a complete program with and without the provider.

## Map packs

Maps draw from the bundled Natural Earth data at 1:50 million. The 1:10 million
data is a separate product of Swift-Cartography; register it as that package's
documentation describes.
