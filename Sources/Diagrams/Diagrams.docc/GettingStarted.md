# Getting started

Find the language of a code block or file, draw it, and show the artwork.

## Create a registry

An app creates one registry with the standard engines from `DiagramEngines`.
Creating it loads no engine: an engine starts when the first diagram of its
language is drawn, cached or prewarmed.

```swift
import Diagrams
import DiagramEngines

let registry = DiagramRegistry.standard()
```

## Find the language

A fenced code block names its language in its info string; the whole string
must match a fence name exactly. A file is matched by its extension.

```swift
let fromFence = registry.language(forFence: "mermaid")     // .mermaid
let fromFile = registry.language(forFileName: "chart.vl.json") // .vegaLite
```

Both return nil when no registered engine claims the name, so the block or
file can be shown as plain source.

## Draw

A ``DiagramRequest`` holds the language, the source and the appearance to draw
for. ``DiagramRegistry/render(_:)`` returns ``DiagramArtwork``:

```swift
let request = DiagramRequest(language: .mermaid, source: source, appearance: .dark)
let artwork = try await registry.render(request)
artwork.pdf        // one vector PDF page
artwork.svg        // the engine's SVG
artwork.size       // in points
let png = try artwork.png(scale: 2)
```

Charts from ECharts and AntV G2 have no intrinsic size; set
``DiagramRequest/chartSize`` when the source doesn't set one.

## Show what is cached first

``DiagramRegistry/cached(_:)`` answers from the engines' caches without
drawing. Use it before showing a progress state, so a diagram that was drawn
before appears at once.
