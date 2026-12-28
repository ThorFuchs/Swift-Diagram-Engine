# ``DiagramPreparation``

Computes the rows of a diagram document before they are drawn.

## Overview

A diagram document can say in `prepare` how its rows come from the raw data: bins,
sums, shares, quantiles or a fitted line. The part is a pipeline of
[Swift-Pivot](https://github.com/ThorFuchs/Swift-Pivot). `prepare(_:limits:)`
computes it and returns the same document over the computed rows, which
`Projector` then turns into a request:

```swift
import DiagramPreparation
import DiagramProjection

func source(of text: String, engine: String) async throws -> String {
    let projector = try Projector.bundled()
    let prepared = try projector.prepare(DiagramDocument(parsing: text))
    return try await projector.project(prepared.document, engine: engine).request.source
}
```

A document without `prepare` comes back unchanged. A projector refuses a document
that still has to be computed, so raw rows are never drawn by mistake.

``PreparedDocument/computation`` holds the computed table and what each step found.
Every row of the table names the rows of the original source behind it.

A mistake is a `DiagramDocumentError` with its place in the document, such as
`prepare.steps[0].pivot.measures[0].column`.

## One call for a drawing

A document names no engine. `project(_:for:appearance:style:)` computes it and chooses an
engine that draws all of it on this device:

```swift
import DiagramPreparation
import DiagramProjection
import DiagramRuntime
import Diagrams

@MainActor
func draw(_ text: String, with runtime: DiagramRuntime, style: DiagramStyle?) async throws -> DiagramArtwork {
    let projector = try Projector.bundled()
    let projection = try await projector.project(
        DiagramDocument(parsing: text), for: RenderSupport(runtime: runtime), style: style)
    return try await runtime.render(projection.request)
}
```

`style` is that of the text around the diagram. A theme or profile in the document wins over it.
With `DiagramEngines` the same is a language, `diagram`, and needs no projector.

## Numbers and missing values

Sums are exact. A division that doesn't come out even is rounded to 15 significant
digits, as many as every engine's numbers keep, and its column says `isRounded`. So the
mean of 12.10, 7.90 and 5 is 8.33333333333333. A pipeline with more `digits` keeps
them, and the projection then refuses the number instead of rounding it.

A missing value or `null` is never 0. It doesn't count in a mean, and a group with
nothing else has no sum. A chart that needs a number there refuses the document.

A cancelled task ends with `CancellationError`.

The module is separate from `DiagramProjection`, so an app that only draws finished
rows doesn't link Swift-Pivot.

## Topics

### Results

- ``PreparedDocument``

### Errors

- ``NoRendererError``
