# Changelog

## Unreleased

- The engine-free core (`DiagramEngine`, `DiagramRequest`, `DiagramArtwork`,
  `DiagramError`, `DiagramLanguage`, `DiagramRegistry`) moved unchanged to
  Swift-DiagramKit 0.1, below the engines. `Diagrams` re-exports it, so
  `import Diagrams` keeps working.

## 0.3.0

- PlantUML: Swift-PlantUML 0.1.x is linked on macOS and iOS (`plantuml`
  fence, `.puml`, `.plantuml`, `.pu`, `.iuml` and `.wsd` files).
- Engine floors raised to the patch releases: Swift-Mermaid 0.4.1,
  Swift-ECharts 0.2.1, Swift-Vega-Lite 0.1.1 and Swift-AntV 0.1.1.

## 0.2.0

- Graphviz: Swift-GraphViz 0.1.x is linked on macOS and iOS (`dot` and
  `graphviz` fences, `.dot` and `.gv` files). Graphs are drawn for a light
  background.

## 0.1.0

- Engines: Swift-Mermaid 0.4.x, Swift-ECharts 0.2.x, Swift-Vega-Lite 0.1.x and
  Swift-AntV 0.1.x, all released versions with minor-compatible ranges.

- `Diagrams`: `DiagramLanguage`, `DiagramRequest`, `DiagramArtwork` (PDF, SVG,
  size, baseline, PNG), `DiagramError` and `DiagramDiagnostic`, the
  `DiagramEngine` protocol and the lazy `DiagramRegistry` with exact fence and
  file name lookup, caching, batches, prewarming and unloading.
- `DiagramEngines`: adapters for Swift-Mermaid, Swift-Vega-Lite, Swift-ECharts
  and Swift-AntV, and `DiagramRegistry.standard()`. Adapters for
  Swift-GraphViz and Swift-PlantUML compile once those packages are linked.
