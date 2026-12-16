# ``Diagrams``

One API for the diagram engines of the Swift diagram family.

## Overview

`Diagrams` routes a diagram's source to the engine for its language and
returns the same ``DiagramArtwork`` for every engine: one vector PDF page, the
engine's SVG, the size in points and the engine version. It contains no engine
itself. The `DiagramEngines` product adds the adapters for Swift-Mermaid,
Swift-PlantUML, Swift-GraphViz, Swift-Vega-Lite, Swift-ECharts and Swift-AntV
and `DiagramRegistry.standard()`.

Depend on `Diagrams` alone in a package that only routes diagrams, and on
`DiagramEngines` in the app that draws them.

## Topics

### Essentials

- <doc:GettingStarted>
- ``DiagramRegistry``
- ``DiagramRequest``
- ``DiagramArtwork``

### Languages

- ``DiagramLanguage``
- ``DiagramSourceFormat``
- ``DiagramAppearance``
- ``DiagramSize``

### Errors and caching

- <doc:ErrorsAndCaching>
- ``DiagramError``
- ``DiagramDiagnostic``
- ``DiagramRegistryError``

### Engines

- <doc:AddingAnEngine>
- ``DiagramEngine``
- ``DiagramEngineDescriptor``
