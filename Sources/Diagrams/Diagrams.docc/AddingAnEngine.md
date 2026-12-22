# Adding an engine

Register your own language next to the bundled ones.

## Overview

An engine is a main-actor class that adopts ``DiagramEngine``. A
``DiagramEngineDescriptor`` says which language, fences and file extensions it
claims. The registry creates the engine when the first diagram of its language
is drawn.

`Examples/CoreClient` in the repository is a complete program with its own
engine. It depends on `Diagrams` and `DiagramRuntime` only and links none of the
bundled renderers.

## Combine it with the standard engines

A registry is built from a list of registrations, so the host decides what it
contains:

```swift
import DiagramEngines
import DiagramRuntime
import Diagrams

func makeRuntime(adding own: DiagramRegistry.Registration) throws -> DiagramRuntime {
    // Leave out what the app does not need, add what it brings.
    let kept = DiagramRegistry.standardRegistrations.filter { $0.descriptor.language != .g2 }
    let registry = try DiagramRegistry(kept + [own])
    return DiagramRuntime(registry: registry, capabilities: DiagramRegistry.standardCapabilities)
}
```

Two registrations that claim the same language, fence or file extension are an
error, not a silent override.

## What an engine promises

- One PDF page and the size in points. SVG is optional.
- An ``DiagramEngineDescriptor/engineVersion`` that changes whenever the drawing
  of the same source changes. Caches use it as part of their key.
- A ``DiagramError`` with a position for source it cannot read, so a host can
  point at the line.
