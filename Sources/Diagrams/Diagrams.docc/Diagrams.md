# ``Diagrams``

Languages, requests, artwork and the registry: what every diagram engine and every host agree on.

## Overview

A ``DiagramRequest`` names a language and carries its source. A
``DiagramRegistry`` finds the engine for that language, and every engine answers
with the same ``DiagramArtwork``: one vector PDF page, the engine's SVG if it
makes one, the size in points and the engine version.

`Diagrams` contains no engine. Depend on it alone in a package that only routes
diagrams, such as a Markdown parser. An app that draws them adds the
`DiagramEngines` product, which registers the thirteen languages of this
package, and usually `DiagramRuntime`, which adds caching, shared work and
cancellation.

| You want to | Use |
| --- | --- |
| describe a diagram, or read a language from a fence or file name | `Diagrams` |
| draw with the bundled renderers | `DiagramEngines` |
| draw the same diagram once for many places, and cancel | `DiagramRuntime` |
| turn rows of data into a chart | `DiagramProjection` with `DiagramCatalog` |
| show a diagram in SwiftUI | `DiagramViews` |

### Where the types come from

The types are declared in
[Swift-DiagramKit](https://github.com/ThorFuchs/Swift-DiagramKit), below the
engines, so that a renderer such as Swift-Mermaid can adopt them without
depending on this package. `Diagrams` re-exports DiagramKit unchanged, and the
source links on these pages lead to that repository. Propose changes to the
contract there. How a language is read and laid out belongs to its renderer
package.

## Topics

### Essentials

- <doc:GettingStarted>
- <doc:AddingAnEngine>

### Requests

- ``DiagramRequest``
- ``DiagramLanguage``
- ``DiagramSourceFormat``
- ``DiagramAppearance``
- ``DiagramSize``
- ``DiagramStyle``
- ``NestedDiagrams``

### Results

- ``DiagramArtwork``
- ``DiagramError``
- ``DiagramDiagnostic``

### Engines

- ``DiagramRegistry``
- ``DiagramEngine``
- ``DiagramEngineDescriptor``
