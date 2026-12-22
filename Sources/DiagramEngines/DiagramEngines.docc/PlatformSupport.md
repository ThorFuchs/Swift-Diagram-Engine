# Platform support

What is linked where, and how to find out at run time.

## Overview

A renderer is linked only on the platforms its package supports:

| Renderers | macOS | iOS | visionOS | Linux |
| --- | --- | --- | --- | --- |
| Mermaid, Vega-Lite, ECharts, widget markup, composition requests | yes | yes | yes | no |
| PlantUML, Graphviz, AntV G2, Observable Plot, temporal graphics, colour specimens, maps | yes | yes | no | no |
| Typography | yes | yes | no | see below |

*Linked* means that the package builds with the renderer. It does not mean that
every diagram of that language was tested on that platform. The documentation
site's capability table separates the two: it marks a platform as drawn only
when the site's own build drew a diagram there.

## Linux

On Linux the languages, catalogue, projection, runtime and command line work, and
a request for a renderer that is not there fails as unavailable with the list of
platforms that have it. You can still validate data and write the native source
of a chart.

The typography renderer is linked on Linux, but it produces SVG only. An
artwork also needs a PDF page, so a typography request through the registry or
the runtime fails there. Use the SVG function of Swift-Typography-Graphics
directly when you need these drawings on Linux.

## Ask at run time

Do not write platform conditions around a language. Ask the runtime, which also
knows when your own registry leaves a renderer out:

```swift
import DiagramEngines
import DiagramRuntime
import Diagrams

func canDraw(_ language: DiagramLanguage, with runtime: DiagramRuntime) -> Bool {
    if case .available = runtime.availability(of: language) { return true }
    return false
}
```
