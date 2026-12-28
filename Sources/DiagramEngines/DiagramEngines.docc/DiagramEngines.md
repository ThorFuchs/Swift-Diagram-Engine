# ``DiagramEngines``

The bundled renderers, registered for sixteen languages.

## Overview

Depend on this product in the app or tool that draws. It links the renderer
packages and gives you three things: `DiagramRegistry.standard()`, the
declaration of what each renderer can do (`DiagramRegistry.standardCapabilities`)
and `DiagramRuntime.standard()`, a runtime with both.

```swift
import DiagramEngines
import DiagramRuntime
import Diagrams

let runtime = DiagramRuntime.standard()
for capability in runtime.capabilities {
    switch runtime.availability(of: capability.language) {
    case .available(let engine): print(capability.displayName, engine.engineVersion)
    case .unavailable(let reason): print(capability.displayName, reason)
    }
}
```

| Language | Identifier | Renderer package |
| --- | --- | --- |
| Mermaid | `mermaid` | Swift-Mermaid |
| PlantUML | `plantuml` | Swift-PlantUML |
| Graphviz | `graphviz` | Swift-GraphViz |
| Vega-Lite | `vega-lite` | Swift-Vega-Lite |
| ECharts | `echarts` | Swift-ECharts |
| AntV G2 | `g2` | Swift-AntV |
| Observable Plot | `observable-plot` | Swift-Plot |
| Widget markup | `widget` | Swift-Composition-Graphics |
| Composition request | `composition` | Swift-Composition-Graphics |
| Temporal graphics | `temporal` | Swift-Temporal-Graphics |
| Colour specimens | `color` | Swift-Color-Graphics |
| Typography | `typography` | Swift-Typography-Graphics |
| Map | `map` | Swift-Cartography |
| Swift Charts | `swift-charts` | Swift-Chart-Graphics |
| Tree | `graph` | Swift-Graph-Graphics |
| Diagram document | `diagram` | the packages above |

A diagram document is JSON with data and how to show it. It names no engine: ``DiagramDocumentEngine``
computes it and lets one of the others draw it.

The adapters here translate a request, its appearance and its document style
into the renderer's own options. Parsing and layout belong to the renderer
packages: report a wrongly drawn Mermaid chart to Swift-Mermaid, and a style
that does not reach it here.

## Topics

### Choosing engines

- <doc:PlatformSupport>
- <doc:ChoosingRegistrations>

### Adapters

- ``MermaidDiagramEngine``
- ``PlantUMLDiagramEngine``
- ``GraphvizDiagramEngine``
- ``VegaLiteDiagramEngine``
- ``EChartsDiagramEngine``
- ``G2DiagramEngine``
- ``DiagramDocumentEngine``
