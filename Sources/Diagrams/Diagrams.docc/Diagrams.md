# ``Diagrams``

One API for the diagram engines of the Swift diagram family.

## Overview

`Diagrams` routes a diagram's source to the engine for its language and
returns the same `DiagramArtwork` for every engine: one vector PDF page, the
engine's SVG, the size in points and the engine version. It contains no engine
itself. The `DiagramEngines` product adds the adapters for Swift-Mermaid,
Swift-PlantUML, Swift-GraphViz, Swift-Vega-Lite, Swift-ECharts and Swift-AntV
and `DiagramRegistry.standard()`.

Depend on `Diagrams` alone in a package that only routes diagrams, and on
`DiagramEngines` in the app that draws them.

The types themselves (`DiagramRegistry`, `DiagramRequest`, `DiagramArtwork`,
`DiagramLanguage`, `DiagramError`, the `DiagramEngine` protocol) live in
[Swift-DiagramKit](https://github.com/ThorFuchs/Swift-DiagramKit), below the
engines, and `Diagrams` re-exports them unchanged. Their reference, errors and
caching, and how to add an engine, are documented there.

## Topics

### Essentials

- <doc:GettingStarted>
