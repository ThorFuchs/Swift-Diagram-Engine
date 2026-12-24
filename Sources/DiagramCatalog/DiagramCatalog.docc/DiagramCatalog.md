# ``DiagramCatalog``

What kinds of diagram exist, what data each needs, and whether yours fits.

## Overview

The catalogue describes diagrams without drawing them. A *profile*, such as
`keyed-measures/bar/grouped-column`, names a kind of data (the model), a family of
drawings and one member of that family. A ``Specimen`` documents a profile: what
it is good for, when to avoid it, JSON Schemas for data, context and parameters,
and a complete example. This contract comes from
[Swift-Diagram-Catalog](https://github.com/ThorFuchs/Swift-Diagram-Catalog), which
other packages can read without this one.

```swift
import DiagramCatalog

let catalog = try Catalog.bundled()
let selector = ProfileSelector("keyed-measures/bar/grouped-column")!
for specimen in catalog.specimens(for: selector) {
    print(specimen.name, specimen.semantics.recommendWhen)
}
```

### A catalogue entry is not a renderer

Most specimens describe a diagram that no recipe in this package writes yet. To
find out what can be produced, ask `Projector.engines(for:)` in
`DiagramProjection`; to find out what can be drawn on this device, ask
`Projector.select(_:among:support:)`.

``Catalog/realizations(of:)`` answers a wider question: which engines draw the type
in any way today, including from hand-written source.

This module contains no recipes and starts no renderer. It is enough for an
editor that validates data, or for a tool that recommends a chart.

## Topics

### Essentials

- ``Catalog``
- <doc:CheckingData>
- ``ProfileSelector``
- ``Specimen``

### Taxonomy

- ``Taxonomy``
- ``SemanticModel``
- ``Family``
- ``Profile``

### What draws a type

- ``Realization``
- ``CatalogExample``

### Checks

- ``DataQualifications``
- ``SemanticRules``
- ``SemanticCheck``
- ``SemanticDiagnostic``
- ``RuleCoverage``
- ``SchemaValidator``
- ``SchemaViolation``
- ``CatalogError``

### Engine records

- ``EngineScope``
- ``Engine``
