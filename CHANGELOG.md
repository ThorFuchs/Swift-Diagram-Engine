# Changelog

## Unreleased

- `DiagramEngines` links Swift-Composition-Graphics 0.1 and registers its two
  native engines: `widget` (ChatKit and chat-export widget markup, fence
  `widget`, `.widget`) and `composition` (R0 composition requests, fence
  `composition`, `.composition.json`).
- `DiagramProjection`: a recipe projects `keyed-measures/bar/grouped-column`
  onto Observable Plot (Swift-Plot specifications) as well.
- `DiagramProjection`: the first end-to-end slice from the catalogue to the
  engines. A `Projector` validates a specimen payload, fills in parameter
  defaults, resolves a DTCG theme into style roles and renders a Swift-Liquid
  recipe into a `DiagramRequest`. Recipes for `keyed-measures/bar/grouped-column`
  on Vega-Lite and ECharts; depends on Swift-Liquid 3.x.
- The engine-free core (`DiagramEngine`, `DiagramRequest`, `DiagramArtwork`,
  `DiagramError`, `DiagramLanguage`, `DiagramRegistry`) moved unchanged to
  Swift-DiagramKit 0.2, below the engines. `Diagrams` re-exports it, so
  `import Diagrams` keeps working.
- `DiagramCatalog`: the engine-independent semantic catalogue moves here from
  VizDocs. Taxonomy X06 (`model/family/profile`), 143 specimens with JSON
  Schemas, payload validation and the mapping from catalogue engines to
  `DiagramLanguage`. Its YAML sources, schemas, design contracts, notes and
  validators live in `catalog/`, `schema/`, `contracts/`, `docs/`,
  `evidence/` and `tools/`.
- Depends on Swift-DesignTokens 0.2.x for `JSONValue`, the DTCG resolver and
  the style roles.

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
