# Changelog

## Unreleased

- `Diagrams`: `DiagramLanguage`, `DiagramRequest`, `DiagramArtwork` (PDF, SVG,
  size, baseline, PNG), `DiagramError` and `DiagramDiagnostic`, the
  `DiagramEngine` protocol and the lazy `DiagramRegistry` with exact fence and
  file name lookup, caching, batches, prewarming and unloading.
- `DiagramEngines`: adapters for Swift-Mermaid, Swift-Vega-Lite, Swift-ECharts
  and Swift-AntV, and `DiagramRegistry.standard()`. Adapters for
  Swift-GraphViz and Swift-PlantUML compile once those packages are linked.
