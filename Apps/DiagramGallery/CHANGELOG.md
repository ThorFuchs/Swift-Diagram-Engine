# Changelog

## Unreleased

- The gallery moved into the Swift-Diagram-Engine repository as its demo and
  showcase app (`Apps/DiagramGallery`, history kept). It builds against the
  engine in the same checkout and draws every diagram through the engine's
  `DiagramRuntime` over its standard registry instead of calling the
  engine packages itself.
- Engines: Mermaid, PlantUML, Graphviz, Vega-Lite, ECharts, AntV G2, and now
  Observable Plot (12 examples from Swift-Plot 0.1.0) and Composition (54
  requests in 18 design profiles from Swift-Composition-Graphics 0.1.0).
- Projections: the engine's catalogue specimens with a Liquid recipe, one
  payload drawn by every engine with a recipe side by side, with an editable
  payload and the design-token themes.
- KaTeX left the diagram gallery: TeX mathematics belongs to the math engine
  and its gallery.

- First version: a three-column macOS 27 gallery of the Swift diagram family
  with Liquid Glass, live thumbnails and drawings, editable sources in the
  Swift-Highlight editor with error lines underlined, a playground for every
  engine, Open, Copy (PDF, PNG, SVG and source) and Save As (PDF, SVG, PNG,
  source), and a sandboxed Xcode app.
- Engines: Mermaid, KaTeX, Vega-Lite, ECharts and AntV G2. Graphviz and
  PlantUML follow with the first Swift-GraphViz release.
