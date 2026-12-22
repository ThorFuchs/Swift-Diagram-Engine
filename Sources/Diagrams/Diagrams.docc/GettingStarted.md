# Getting started

Find the language of a code block or file, draw it, and use the artwork.

## Create a registry

An app creates one registry with the standard engines from `DiagramEngines`.
Creating it loads no engine: an engine starts when the first diagram of its
language is drawn or prewarmed.

```swift
import Diagrams
import DiagramEngines

let registry = DiagramRegistry.standard()
```

## Find the language

A fenced code block names its language in its info string; the whole string
must match a fence name. A file is matched by its extension.

```swift
import Diagrams
import DiagramEngines

let registry = DiagramRegistry.standard()
let fromFence = registry.language(forFence: "mermaid")         // .mermaid
let fromFile = registry.language(forFileName: "chart.vl.json") // .vegaLite
```

Both return nil when no registered engine claims the name, so the block or file
can be shown as plain source.

## Draw

```swift
import Diagrams
import DiagramEngines

let registry = DiagramRegistry.standard()
let request = DiagramRequest(language: .mermaid, source: "flowchart LR\n  A --> B",
                             appearance: .dark)
let artwork = try await registry.render(request)

let page = artwork.pdf        // one vector PDF page
let drawing = artwork.svg     // the engine's SVG, if it makes one
let width = artwork.width     // in points
```

``DiagramRequest/chartSize`` sets the size of charts that have none of their
own, such as an ECharts option or a G2 specification.

## Draw in an app

When several views show diagrams, or requests change while a diagram draws, use
`DiagramRuntime` from the `DiagramRuntime` product instead of the registry. It
takes a registry and adds a bounded cache, one render for equal requests,
cancellation, and errors that keep the request.

## Show what is cached first

``DiagramRegistry/cached(_:)`` answers from the engines' caches without
drawing. Use it before showing a progress state, so a diagram that was drawn
before appears at once.
