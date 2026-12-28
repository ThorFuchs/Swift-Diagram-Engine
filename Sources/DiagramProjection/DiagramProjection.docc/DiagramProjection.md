# ``DiagramProjection``

Turns rows of data into the native source of a chart, in a design-token theme.

## Overview

A ``Projector`` takes a ``Dataset``, a profile from the catalogue and an engine. It
checks the data, fills in parameters, resolves the theme and runs a Liquid
recipe that writes, for example, a Vega-Lite specification. The result is a
``Projection`` whose ``Projection/request`` any runtime can draw.

```swift
import DiagramCatalog
import DiagramProjection
import Diagrams

func chart(rows: String, context: String) async throws -> DiagramRequest {
    let dataset = try Dataset(data: rows, context: context,
                              qualifications: DataQualifications(additive: true))
    let projection = try await Projector.bundled().project(
        dataset, as: ProfileSelector("keyed-measures/bar/grouped-column")!,
        engine: "vega-lite", theme: ["theme": "editorial"])
    return projection.request
}
```

Projection does not draw and links no renderer, so it works on every platform,
including Linux. The specification it writes is ordinary source for that
engine, which you can store, edit or hand to another tool.

Numbers are read exactly. A value that the engine's number type would round is an
``ExactPayloadError`` unless ``PrecisionPolicy`` allows it for that field.

## Topics

### Essentials

- <doc:FromDataToRequest>
- <doc:DiagramDocuments>
- <doc:Theming>
- <doc:WritingARecipe>
- <doc:MessagesWithDiagrams>
- ``Projector``
- ``Dataset``
- ``Projection``
- ``OptionFinding``

### Choosing a view

- ``Selection``
- ``SelectionCandidate``
- ``SelectionRoute``
- ``SelectionFinding``
- ``RenderSupport``
- ``LocalRendering``

### Diagram documents

- ``DiagramDocument``
- ``ResolvedDocument``
- ``DiagramDocumentError``

### Input

- ``ProjectionInput``
- ``ExactProjectionInput``
- ``ExactPayload``
- ``PrecisionPolicy``
- ``PrecisionIssue``
- ``ExactPayloadError``
- ``ProjectionError``

### Recipes and themes

- ``Recipe``
- ``RecipeBook``
- ``StyleRoles``
- ``ThemeReach``
- ``ThemedSource``
