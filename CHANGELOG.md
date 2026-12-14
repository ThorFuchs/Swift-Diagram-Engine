# Changelog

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
