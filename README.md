<!-- swift-banner:start -->
<h1 align="center" id="swift-diagram-engine">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="Docs/Identity/compact/dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="Docs/Identity/compact/light.svg">
    <img alt="Swift Diagram Engine" src="Docs/Identity/compact/light.png" width="100%">
  </picture>
</h1>
<!-- swift-banner:end -->

[![CI](https://github.com/ThorFuchs/Swift-Diagram-Engine/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/ThorFuchs/Swift-Diagram-Engine/actions/workflows/ci.yml)
[![Swift 6.4](https://img.shields.io/badge/Swift-6.4-orange.svg)](https://www.swift.org)
[![License: Apache-2.0](https://img.shields.io/badge/license-Apache--2.0-blue.svg)](LICENSE)

A Swift package for rendering diagram source and structured data through one
contract. A Mermaid block and a chart of measured values take the same route:
a `DiagramRequest`, an injected registry, the selected language renderer, and
artwork (one PDF page, SVG where the renderer makes one, size in points) or a
typed diagnostic that keeps the request.

- [ADR 0001: two diagram inputs, one rendering contract](Docs/Architecture.md)
- [Contributor brief](AGENTS.md)
- [As-built architecture](Docs/AsBuilt.md)
- [The rounded and the classic look](Docs/Looks.md)

The four products of [Swift-Diagrams](https://github.com/ThorFuchs/Swift-Diagrams)
0.3 moved here with their history (from `8a766534`). The renderers stay
independent packages; Swift-DiagramKit stays the contract below them.

## Products

| Product | What it does | Links |
| --- | --- | --- |
| `Diagrams` | Re-exports Swift-DiagramKit: languages, requests, artwork, errors, `DiagramEngine`, `DiagramRegistry`. | DiagramKit |
| `DiagramCatalog` | Taxonomy `model/family/profile`, 388 specimens with JSON Schemas, payload validation. | Diagrams, DesignTokens (Swift-Style-Engine), DiagramProfiles (Swift-Diagram-Catalog) |
| `DiagramProjection` | Validated payload + parameters + DTCG theme → a renderer's native source via a Liquid recipe. | Catalog, Color, Liquid |
| `DiagramEngines` | Adapters and explicit registrations of the linked renderers; `DiagramRegistry.standard()`, `standardCapabilities`, `DiagramRuntime.standard()`. | every renderer, on Apple platforms; Preparation and Projection for the language `diagram` |
| `DiagramRuntime` | One render path over an injected registry: shared work for equal requests, bounded cache, cancellation per subscriber, obsolete-result rejection, capability diagnostics. | Diagrams only |
| `DiagramViews` | `DiagramView`, a SwiftUI view on the runtime path. | Runtime, SwiftUI |
| `dgc` | CLI on the same runtime path, also called `diagram-engine`. | everything |

## Usage

```swift
import DiagramCatalog
import DiagramEngines      // DiagramRuntime.standard()
import DiagramProjection
import DiagramRuntime
import Diagrams
import Foundation

let runtime = DiagramRuntime.standard()

// 0. A diagram document: JSON with data and view that names no engine. The fence `diagram` in Markdown.
let document = try String(contentsOfFile: "sales.diagram.json", encoding: .utf8)
let sales = try await runtime.render(DiagramRequest(language: .diagram, source: document))

// 1. Raw source and language.
let flow = DiagramRequest(language: .mermaid, source: "flowchart LR\n  A --> B")
let artwork = try await runtime.render(flow)

// 2. Typed data through catalogue, schema, recipe and theme.
let rowsJSON = try String(contentsOfFile: "rows.json", encoding: .utf8)
let contextJSON = try String(contentsOfFile: "context.json", encoding: .utf8)
let projector = try Projector.bundled()
let input = try ExactProjectionInput(selector: ProfileSelector("keyed-measures/bar/grouped-column")!,
                                     data: rowsJSON, context: contextJSON, theme: ["theme": "midnight"])
let projection = try await projector.project(input, engine: "vega-lite")
let chart = try await runtime.render(projection.request)   // same runtime, same registry

// 3. Data first: which profiles fit one dataset, then any of them.
let dataset = try Dataset(data: rowsJSON, context: contextJSON,
                          qualifications: DataQualifications(additive: true))
let selection = projector.select(dataset, support: RenderSupport(runtime: runtime))
for candidate in selection.candidates {
    print(candidate.selector, candidate.suitability, candidate.violations, candidate.missing)
}
let stacked = try await projector.project(dataset, as: ProfileSelector("keyed-measures/bar/stacked-absolute-column")!,
                                          engine: "echarts", theme: ["theme": "editorial"])
```

Selection and projection share one rule set (`Catalog.checkSemantics`):
duplicate or missing category/segment pairs, values outside the domain and
unconfirmed additivity are reported with a path and a possible correction.
Suitability, missing facts, recipe availability and local rendering are
separate fields. Projection refuses what selection called unsuitable and
lists open questions and defaulted parameters on the `Projection`.

A failure is a `DiagramRenderError` that keeps the request: `.unavailable`
(no backend here: not registered, not linked, or not built for this platform),
`.invalidInput` (parse error with position, too long, invalid options; cached)
or `.backendFailure` (transient; not cached). A host that shows one diagram per
place holds a `DiagramSlot`, which drops results that a newer request made
obsolete.

```
dgc render flow.mmd --output flow.svg
dgc types "stacked column"
dgc document keyed-measures/bar/grouped-column > sales.json
dgc check sales.json
dgc project sales.json --output sales.pdf
dgc select --data rows.json --context context.json --additive yes
```

`dgc help` lists all commands. On Linux those that draw end with 3; the others work.

## Documentation

Every product has a DocC catalogue in `Sources/<Target>/<Target>.docc`. The
documentation site adds a landing page and a visual gallery to them; every
drawing on it comes from this package. [Docs/DOCS-SITE.md](Docs/DOCS-SITE.md)
explains how to preview it. Each stable release publishes it at
<https://thorfuchs.github.io/Swift-Diagram-Engine/>.

```bash
bash Scripts/Docs/site.sh --out /tmp/site && python3 Scripts/Docs/serve.py /tmp/site
```

## Platforms

macOS 15, iOS 18 and visionOS 2 with Swift 6.4. The renderers need WebKit,
JavaScriptCore or Rust bridges: AntV G2, Graphviz, PlantUML and Observable Plot
are linked on macOS and iOS only. On Linux the core, catalogue, projection,
runtime and CLI build and test without renderers, and every backend reports
itself as unavailable on this platform.

## Examples

`Examples/` holds client packages of their own, most of them built by CI:
`CoreClient` (only `Diagrams` and `DiagramRuntime`, with its own engine),
`StandardClient` (both reference paths, run from outside the checkout) and
`BaselineClient` (the same Mermaid request through Swift-Diagrams `8a766534`).
`DatasetClient` runs the data-first path without UI: it selects views for a
data and context file, projects every usable view onto every recipe in both
themes, checks each source and draws what this platform renders.
`PreparationClient` computes a document's raw rows, names their source rows and
draws the result with every engine, in the rounded and the classic look.
`GraphClient` draws a control flow natively and, when it links that provider, with
Graphviz (see [Docs/GraphAdapter.md](Docs/GraphAdapter.md)).
`CoverageProbe` and `ControlClient` test every diagram type, and cases that differ in
one fact (see [Docs/ProfileCoverage.md](Docs/ProfileCoverage.md)).
`QuickStart` and `SiteGallery` make the drawings of the documentation site.

## Gallery

`Apps/DiagramGallery` is the engine's demo and showcase app for macOS 27: every
engine's examples drawn live with editable sources, a playground, and the
catalogue's specimens projected onto every engine with a recipe, side by side.
It is its own package on the engine in the same checkout, so the engine's
manifest keeps its platform floor and the app never pins a released engine. See
[its README](Apps/DiagramGallery/README.md) and
[ADR 0002](Docs/ADR-0002-Gallery.md).

```bash
cd Apps/DiagramGallery && swift run diagram-gallery
```

## Catalogue

The catalogue sources are in `catalog/`, `schema/`, `contracts/`, `docs/` and
`evidence/`; `tools/build_swift_resources.py` projects them into the
resources of `DiagramCatalog`. The contract of each type, with its schemas, rules
and example, is written in
[Swift-Diagram-Catalog](https://github.com/ThorFuchs/Swift-Diagram-Catalog). See
[docs/catalog-architecture.md](docs/catalog-architecture.md), and
[docs/type-coverage.md](docs/type-coverage.md) for which engine draws which type.
[Docs/ProfileCoverage.md](Docs/ProfileCoverage.md) says how to test that, and how to read the result as JSON.

## Licence

Apache License 2.0. The renderer packages bundle third-party engines under
their own licences; each package's `Licenses/` folder lists them.
