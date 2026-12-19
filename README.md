# Swift-Diagrams

[![Version](https://img.shields.io/github/v/tag/ThorFuchs/Swift-Diagrams?sort=semver&filter=%21bridge-%2A&label=version)](https://github.com/ThorFuchs/Swift-Diagrams/tags)
[![CI](https://github.com/ThorFuchs/Swift-Diagrams/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/ThorFuchs/Swift-Diagrams/actions/workflows/ci.yml)
[![Swift 6.4](https://img.shields.io/badge/Swift-6.4-orange.svg)](https://www.swift.org)
[![Platforms](https://img.shields.io/badge/platforms-macOS%2015%20%7C%20iOS%2018%20%7C%20visionOS%202-lightgrey.svg)](#requirements)
[![License: Apache-2.0](https://img.shields.io/badge/license-Apache--2.0-blue.svg)](LICENSE)

One Swift API for the diagram engines of the Swift diagram family. Swift-Diagrams
routes a diagram's source to the engine for its language and returns the same
artwork for all of them: one vector PDF page, the engine's SVG, the size in
points and the engine version.

| Language | Fence | Files | Engine package | Status |
| --- | --- | --- | --- | --- |
| Mermaid | `mermaid` | `.mmd`, `.mermaid` | [Swift-Mermaid](https://github.com/ThorFuchs/Swift-Mermaid) | linked, 0.4.x (from 0.4.1) |
| Vega-Lite | `vega-lite` | `.vl.json` | [Swift-Vega-Lite](https://github.com/ThorFuchs/Swift-Vega-Lite) | linked, 0.1.x (from 0.1.1) |
| ECharts | `echarts` | `.echarts.json` | [Swift-ECharts](https://github.com/ThorFuchs/Swift-ECharts) | linked, 0.2.x (from 0.2.1) |
| AntV G2 | `g2` | `.g2.json` | [Swift-AntV](https://github.com/ThorFuchs/Swift-AntV) | linked on macOS and iOS, 0.1.x (from 0.1.1) |
| Graphviz | `dot`, `graphviz` | `.dot`, `.gv` | [Swift-GraphViz](https://github.com/ThorFuchs/Swift-GraphViz) | linked on macOS and iOS, 0.1.x |
| PlantUML | `plantuml` | `.puml`, `.plantuml`, … | [Swift-PlantUML](https://github.com/ThorFuchs/Swift-PlantUML) | linked on macOS and iOS, 0.1.x |
| Observable Plot | `observable-plot` | `.plot.json` | [Swift-Plot](https://github.com/ThorFuchs/Swift-Plot) | linked on macOS and iOS, 0.1.x (from 0.1.0) |
| Widget markup (ChatKit, chat exports) | `widget` | `.widget` | [Swift-Composition-Graphics](https://github.com/ThorFuchs/Swift-Composition-Graphics) | linked, native Swift, 0.1.x (from 0.1.0) |
| Composition requests (R0 profiles) | `composition` | `.composition.json` | [Swift-Composition-Graphics](https://github.com/ThorFuchs/Swift-Composition-Graphics) | linked, native Swift, 0.1.x (from 0.1.0) |

Every engine runs locally and offline; see each package for its host,
security model and limits.

## Installation

Add the package to `Package.swift`:

```swift
.package(url: "https://github.com/ThorFuchs/Swift-Diagrams.git", .upToNextMinor(from: "0.3.0")),
```

and add `DiagramEngines` to an app target, or only `Diagrams` to a package
that routes diagrams without linking the engines.

## Products

- **`Diagrams`**: the engine-free core. `DiagramLanguage`, `DiagramRequest`,
  `DiagramArtwork`, `DiagramError`, the `DiagramEngine` protocol and the
  `DiagramRegistry`. Packages that only route diagrams depend on this alone.
  The types live in [Swift-DiagramKit](https://github.com/ThorFuchs/Swift-DiagramKit),
  below the engines, and `Diagrams` re-exports them, so `import Diagrams`
  keeps working.
- **`DiagramEngines`**: the adapters for the engine packages and
  `DiagramRegistry.standard()`. Apps depend on this.
- **`DiagramCatalog`**: the engine-independent semantic catalogue above the
  engines. A diagram is chosen by `model/family/profile` and described by
  data JSON, parameters and style tokens; the catalogue holds the taxonomy,
  143 specimens with JSON Schemas for data, context and parameters, and the
  payload validation. It links no engine. Style comes from
  [Swift-DesignTokens](https://github.com/ThorFuchs/Swift-DesignTokens).
  See [The catalogue](#the-catalogue).
- **`DiagramProjection`**: projects a catalogue specimen onto an engine's
  native source with a Liquid recipe and returns the `DiagramRequest` to
  render. See [Projection](#projection).

## Usage

```swift
import Diagrams
import DiagramEngines

let registry = DiagramRegistry.standard()   // creates no engine yet

// A fenced code block: the whole info string must name the language exactly.
if let language = registry.language(forFence: info) {
    let request = DiagramRequest(language: language, source: code, appearance: .dark)
    if let result = registry.cached(request) {
        show(result)                          // drawn before: no progress state
    } else {
        do {
            show(.success(try await registry.render(request)))
        } catch let error as DiagramError {
            show(.failure(error))             // keep the source; .parse has a position
        }
    }
}
```

- **Lazy engines.** A registry holds registrations. It creates an engine when
  the first diagram of its language is drawn or prewarmed, so a document
  without diagrams loads nothing. `unload()` releases them under memory
  pressure.
- **Requests are cache keys.** Equal requests to the same `engineVersion` draw
  identical artwork. `cached(_:)` answers from the engines' caches without
  drawing; artwork and parse errors are cached, engine failures aren't
  (`DiagramError.isTransient`).
- **Errors.** One `DiagramError` for every engine: `parse` with a 1-based line
  and column and a UTF-16 offset into the caller's source, `tooLong`,
  `invalidOptions`, `engine` (transient) and `unsupportedLanguage`.
  Cancellation is always `CancellationError`.
- **Appearance.** `.light` or `.dark`. Engines without a dark theme
  (`supportsDarkAppearance == false`, Graphviz) draw for a light background.
- **Charts.** ECharts and G2 charts have no intrinsic size; `chartSize` sets
  it when the source doesn't (default 640 × 400 points).
- **Your own engine.** Conform a class to `DiagramEngine` and add a
  `DiagramRegistry.Registration` with its descriptor.

## Requirements

macOS 15, iOS 18 or visionOS 2, Swift 6.4. AntV G2, Graphviz and PlantUML link
Swift-VectorKit's Rust bridge and are macOS and iOS only.

## Releasing

Every engine is required as a released version with a minor-compatible range;
see [RELEASING.md](RELEASING.md) and [CHANGELOG.md](CHANGELOG.md).

## Security and limits

Swift-Diagrams draws nothing itself: every source goes to its engine package,
which treats it as data, rejects references to files and the network, and
bounds its size and work. Each engine documents its safeguards in its own
security guide (see [Related projects](#related-projects)). The registry adds
exact name matching for fences and file extensions and rejects conflicting
registrations. Report vulnerabilities privately as described in
[SECURITY.md](SECURITY.md).

## Documentation

The DocC getting-started guide is published on the
[Swift Package Index](https://swiftpackageindex.com/ThorFuchs/Swift-Diagrams).
In Xcode, choose **Product > Build Documentation** to browse them locally.
The reference of the core types, errors and caching, and adding an engine are
documented in [Swift-DiagramKit](https://github.com/ThorFuchs/Swift-DiagramKit).

## Related projects

Swift-Diagrams is the consolidation layer of the Swift diagram family: it
depends on the engine packages and gives them one API. The graph runs one way:

```
Swift-Fonts → Swift-Typography ─┐
              Swift-Color ──────┴→ Swift-DesignTokens → Swift-DiagramKit → engines → Swift-Diagrams
```
[Swift-Diagram-Gallery](https://github.com/ThorFuchs/Swift-Diagram-Gallery)
shows every engine in a macOS demo app.

| Package | What it is |
| --- | --- |
| [Swift-Mermaid](https://github.com/ThorFuchs/Swift-Mermaid) | Mermaid diagrams (flowcharts, sequence, class, state, Gantt and more), drawn by bundled Mermaid in offscreen WebKit. |
| [Swift-PlantUML](https://github.com/ThorFuchs/Swift-PlantUML) | PlantUML diagrams, drawn by PlantUML's JavaScript build in JavaScriptCore with Graphviz from Swift-GraphViz. |
| [Swift-GraphViz](https://github.com/ThorFuchs/Swift-GraphViz) | DOT graphs with all eight Graphviz layout engines, from a Rust port of Graphviz linked into the app. |
| [Swift-Vega-Lite](https://github.com/ThorFuchs/Swift-Vega-Lite) | Vega-Lite charts from JSON, drawn in JavaScriptCore. |
| [Swift-ECharts](https://github.com/ThorFuchs/Swift-ECharts) | Apache ECharts charts from JSON, drawn in JavaScriptCore. |
| [Swift-AntV](https://github.com/ThorFuchs/Swift-AntV) | AntV G2 charts from JSON, drawn in JavaScriptCore. |
| [Swift-DiagramKit](https://github.com/ThorFuchs/Swift-DiagramKit) | The engine contract and shared infrastructure, below every engine; `Diagrams` re-exports it. |
| [Swift-DesignTokens](https://github.com/ThorFuchs/Swift-DesignTokens) | W3C design tokens, themes and the resolver, over Swift-Typography, Swift-Fonts and Swift-Color. |
| [Swift-VectorKit](https://github.com/ThorFuchs/Swift-VectorKit) | SVG to vector PDF and PNG without WebKit; the shared rendering core of the engines. |
| [Swift-Diagram-Gallery](https://github.com/ThorFuchs/Swift-Diagram-Gallery) | A macOS demo app with every engine's examples side by side and a playground. |

Users and neighbours:

| Package | Relationship |
| --- | --- |
| [SwiftUI-MD](https://github.com/ThorFuchs/SwiftUI-MD) | Markdown views for SwiftUI that draw diagram code fences. |
| [Swift-MD](https://github.com/ThorFuchs/Swift-MD) | A Swift Markdown compiler with HTML and document export. |
| [Swift-Highlight](https://github.com/ThorFuchs/Swift-Highlight) | Syntax highlighting and a code editor, with grammars for the diagram languages. |

## Contributing and support

Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request, ask
questions and report bugs as described in [SUPPORT.md](SUPPORT.md), and report
vulnerabilities privately as described in [SECURITY.md](SECURITY.md). Everyone
taking part follows the [Code of Conduct](CODE_OF_CONDUCT.md).

## Licence

Apache License 2.0. The engine packages bundle third-party engines under their
own licences (among them elkjs under EPL-2.0 in Swift-Mermaid); each package's
`Licenses/` folder lists them, and apps must ship those notices.

## The catalogue

`DiagramCatalog` describes diagrams independently of an engine. The canonical
key is **`model/family/profile`** (taxonomy X06): 12 semantic models, 122
family ids (130 placements), 294 semantic profiles, plus 3 accounting lanes
with 13 auxiliary placements, and 143 specimens. Bare profile ids are not
unique, so select by the full key.

```swift
import DiagramCatalog

let catalog = try Catalog.bundled()
let selector = ProfileSelector("fields/contour/sampled-contours")!
let specimen = catalog.specimens(for: selector).first!

let violations = catalog.validate(data: myData, context: myContext,
                                  parameters: myParameters, for: specimen)

catalog.selectors(realizableBy: "graphviz")    // profiles an engine may realise
catalog.engine(for: .vegaLite)?.id             // "vega-lite"

let theme = try DTCGResolver.candidate().resolve(context: ["theme": "midnight"])
let roles = try StyleBindings.candidate()
theme.color(roles.roleBindings["background"]!)
```

Every entry is a **design candidate**: no profile is admitted for runtime
yet, and no Liquid recipe projects a specimen onto an engine's native source
yet. That projection is the next layer.

| Path | Content |
| --- | --- |
| `catalog/unified-x06/` | Current taxonomy, model/family/profile indexes, engine scope |
| `catalog/specimens/` | 143 specimen YAML files, the source of truth |
| `catalog/ontology/`, `catalog/qualification/`, `catalog/sources/`, `catalog/unified-x04/`, `catalog/unified-x05/` | Discovery, qualification and earlier snapshots |
| `contracts/design/` | DTCG resolver, bindings, foundation tokens, palettes, fonts (the resolver and its themes ship in Swift-DesignTokens) |
| `schema/` | Specimen and taxonomy JSON Schemas |
| `docs/` | Design notes per wave, the [catalogue history](docs/catalog-history.md) and the [architecture](docs/architecture.md) |
| `evidence/` | Validation receipts |
| `tools/` | Python validators and the resource exporter |

After changing a YAML or TSV source, regenerate the bundled JSON and run the
validators (Python 3.12, `pip install -r requirements-catalog.txt`):

```sh
python3 tools/build_swift_resources.py
for tool in tools/validate_*.py tools/x07b_style_spike.py tools/design_resources_r0.py; do python3 "$tool"; done
```

## Projection

`DiagramProjection` closes the loop from the catalogue to the engines. A
caller names a specimen, passes data, context, parameters and a theme, and
picks an engine; a Liquid recipe writes that engine's native source.

```swift
import DiagramEngines
import DiagramProjection

let projector = try Projector.bundled()
let input = ProjectionInput(selector: ProfileSelector("keyed-measures/bar/grouped-column")!,
                            data: data, context: context, theme: ["theme": "midnight"])
let projection = try await projector.project(input, engine: "vega-lite")   // or "echarts", "plot"
let artwork = try await DiagramRegistry.standard().render(projection.request)
```

The steps are fixed: validate the payload against the specimen's schemas,
fill in parameter defaults, resolve the DTCG theme into style roles
(background, label colour and type, stroke, palette), render the recipe.
Nothing is projected from an invalid payload.

Recipes live in `Sources/DiagramProjection/Resources/Recipes/` as
`<specimen>.<engine>.liquid`. A recipe sees `data`, `context`, `parameters`
and `style`, and writes every value through the `to_json` filter; unknown
filters are errors. The first slice has one specimen
(`keyed-measures/bar/grouped-column`) for Vega-Lite, ECharts and Observable Plot.
