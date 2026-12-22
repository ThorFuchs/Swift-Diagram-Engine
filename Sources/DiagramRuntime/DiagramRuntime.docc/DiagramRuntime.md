# ``DiagramRuntime``

One place to draw: cached, shared between equal requests, cancellable, with errors that keep the request.

## Overview

A ``DiagramRuntime/DiagramRuntime`` wraps a `DiagramRegistry`. Views, exports and
command-line tools ask the runtime, and it decides whether to answer from its
cache, to join a render that is already running or to start the renderer.

```swift
import DiagramEngines
import DiagramRuntime
import Diagrams

let runtime = DiagramRuntime.standard()
let request = DiagramRequest(language: .mermaid, source: "flowchart LR\n  A --> B")
let artwork = try await runtime.render(request)
```

`DiagramRuntime.standard()` comes from the `DiagramEngines` product. The runtime
itself links no renderer: it draws with whatever registry it is given, which
keeps it usable in tests and in apps with their own engines.

The runtime does not read files, choose a chart for your data or know about
views. `DiagramProjection` turns data into a request; `DiagramViews` shows
artwork.

## Topics

### Essentials

- <doc:RenderingOnce>
- <doc:HandlingFailures>
- ``DiagramRuntime/DiagramRuntime``
- ``DiagramSlot``

### Caching

- ``ArtworkCache``
- ``DiagramRenderKey``

### Capabilities

- ``BackendCapability``
- ``BackendAvailability``
- ``DiagramUnavailability``
- ``DiagramPlatform``
- ``DiagramOutput``

### Errors

- ``DiagramRenderError``
- ``DiagramFailure``
