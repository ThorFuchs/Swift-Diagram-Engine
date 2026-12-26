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

The module is separate from `DiagramProjection`, so an app that only draws finished
rows doesn't link Swift-Pivot.

## Topics

### Results

- ``PreparedDocument``
