# As built · raw and projected paths

Status 2026-12-19 · checkpoint of [ADR 0001](Architecture.md) · evidence from
CI run [50521831071](https://github.com/ThorFuchs/Swift-Diagram-Engine/actions/runs/50521831071)
on commit `4193afd1`.

Both reference paths run in clients: a raw Mermaid source and the
`keyed-measures/bar/grouped-column` specimen go through one `DiagramRuntime`
and one `DiagramRegistry`. This note records what exists, not what is planned.
It changes only when a boundary changes.

## Target graph

Arrows are target dependencies as `swift package dump-package` reports them.
Brackets are the platforms a dependency is linked on.

```mermaid
flowchart BT
    DK["DiagramKit 0.3.0<br/>(Swift-DiagramKit)"] --> DT["DesignTokens 0.2.1"]
    D["Diagrams"] --> DK
    R["DiagramRuntime"] --> D
    V["DiagramViews<br/>(SwiftUI only)"] --> R
    C["DiagramCatalog"] --> D
    C --> DT
    P["DiagramProjection"] --> C
    P --> L["Liquid 3.0.1"]
    P --> CK["ColorKit 0.1.1"]
    E["DiagramEngines"] --> R
    E --> M["Mermaid · ECharts · VegaLite · CompositionDiagrams<br/>[macOS, iOS, visionOS]"]
    E --> RB["AntV · GraphViz · PlantUML · Plot<br/>[macOS, iOS]"]
    CLI["diagram-engine"] --> E
    CLI --> P
```

| Target | Depends on |
|---|---|
| `Diagrams` | DiagramKit |
| `DiagramRuntime` | Diagrams |
| `DiagramViews` | DiagramRuntime (compiles to nothing without SwiftUI) |
| `DiagramCatalog` | Diagrams, DesignTokens |
| `DiagramProjection` | Diagrams, DiagramCatalog, ColorKit, Liquid |
| `DiagramEngines` | Diagrams, DiagramRuntime, Mermaid/ECharts/VegaLite/CompositionDiagrams [Apple], AntV/GraphViz/PlantUML/Plot [macOS, iOS] |
| `DiagramEngineCLI` | DiagramRuntime, DiagramEngines, DiagramProjection, DiagramCatalog |
| `DiagramEngineTests` | the above and Swift-JSON `JSON` (exact-input probes) |

The resolution graph is wider than the target graph. `Examples/CoreClient`
links only `Diagrams` and `DiagramRuntime` and compiles DiagramKit,
DesignTokens, Typography, Fonts and Color, but SwiftPM resolves all 16
packages of the manifest: 88 MB of checkouts and 79 MB of binary artifacts
(VectorKit and GraphViz bridges), measured on Linux. A minimal client is
minimal in what it links, not in what it downloads.

> The revisions and the DesignTokens edges in this note are those of the first
> build (2026-12-19). [StylesMigration.md](StylesMigration.md) has the current ones.

## Resolved revisions

Identical in the engine package and in the baseline client, apart from
Swift-JSON, which the baseline graph also resolves (through Swift-AntV, Swift-ECharts and Swift-Vega-Lite)
but does not link.

| Package | Version | Revision |
|---|---|---|
| swift-diagrams (baseline only) | — | `8a766534ba3a` |
| swift-diagramkit | 0.3.0 | `7ea94f9776be` |
| swift-designtokens | 0.2.1 | `19b8b755a479` |
| swift-color | 0.1.1 | `ecd39842dc2a` |
| swift-typography | 0.1.1 | `cfbc18fd9682` |
| swift-fonts | 0.2.0 | `d7ea8b18820b` |
| swift-liquid | 3.0.1 | `c06f2bed6aee` |
| swift-json | 1.14.0 | `6fd0cd1f9fb5` |
| swift-mermaid | 0.4.1 | `475e5ccf4c6f` |
| swift-plantuml | 0.1.0 | `d5514474bc9b` |
| swift-graphviz | 0.1.0 | `60376d9aff14` |
| swift-vega-lite | 0.1.1 | `0a521eb9443f` |
| swift-echarts | 0.2.1 | `8f13575ecfa7` |
| swift-antv | 0.1.1 | `866c2281720f` |
| swift-plot | 0.1.0 | `5e8097baf025` |
| swift-composition-graphics | 0.1.0 | `03b768729635` |
| swift-vectorkit | 0.3.0 | `065deab6431f` |

Toolchains: macOS 27.0.1, Xcode 27.2, Swift 6.4.2 (swiftlang-6.4.2.1.9);
Linux Ubuntu 24.04, Swift 6.4.2 release tarball.

## Trace: raw source

`DiagramRequest(language: .mermaid, source: "flowchart LR\n  A --> B")`

1. `DiagramRuntime.render` looks up the descriptor in the injected registry.
   None: `DiagramRenderError(.unavailable(language, reason))` with the request
   unchanged. The reason comes from `BackendCapability`: `notLinked` (known,
   not registered), `unsupportedPlatform` (not built here) or `notRegistered`.
2. Key = request + engine version `mermaid-12.3.0+swift-mermaid.2` + resource
   identity. Cache hit returns at once.
3. Miss: a flight starts, or the caller joins the flight for an equal key.
   At most two renders run at once.
4. `DiagramRegistry.render` creates `MermaidDiagramEngine` on first use;
   Swift-Mermaid draws in offscreen WebKit.
5. Artwork 360 × 64 pt, PDF 5,311 B, SVG 11,775 B, cached. The baseline
   client (Swift-Diagrams `8a766534`, `DiagramRegistry.standard()` directly)
   draws the same request at the same engine version, 360 × 64 pt, PDF 5,311 B.

PlantUML `@startuml / Alice -> Bob: Light / @enduml`: 104 × 118 pt, SVG
contains all three labels.

## Trace: projected data

`ProjectionInput(selector: "keyed-measures/bar/grouped-column", data, context, parameters, theme: ["theme": t])`

1. `Catalog.specimens(for:)` → specimen `grouped-column`;
   `RecipeBook` → `grouped-column.<engine>.liquid`.
2. `Catalog.validate` against data, context and parameter schemas. Missing,
   null and empty are three violations with paths: `data[0]: missing required
   property value`, `data[0].value: expected number, got null`,
   `data[0].category: must have at least 1 characters`. Nothing is projected
   from an invalid payload.
3. Parameter defaults (`width` 640, `height` 360, `grid`, `showLegend`).
4. `DTCGResolver` resolves the theme; `StyleRoles` reads background, label,
   stroke, area, font and palette roles, or throws for a missing role.
5. Liquid with `to_json` renders the native source. The request carries
   `appearance` from background luminance and `chartSize` from the parameters.
6. Checked before rendering: language, appearance, size, the source parses
   as one JSON document (Swift-JSON), labels, palette and background present.
7. The same runtime and registry as the raw path.

| Backend | editorial | midnight |
|---|---|---|
| Vega-Lite 6.5.0 | 640 × 360 pt, PDF 10,786 B, SVG 10,425 B | 640 × 360 pt, PDF 10,788 B, SVG 10,446 B |
| ECharts 6.1.0 | 640 × 360 pt, PDF 7,689 B, SVG 6,427 B | 640 × 360 pt, PDF 7,692 B, SVG 6,430 B |
| Observable Plot 0.6.19 | 640 × **398** pt, PDF 11,022 B, SVG 4,840 B | 640 × **398** pt, PDF 11,023 B, SVG 4,840 B |

Every SVG contains `North` and `Partner` and the theme's first palette
colour. A theme change projects a different source, so it misses the cache;
the repeated request hits it.

## Capability matrix

Declared in `DiagramRegistry.standardCapabilities`, checked against the
linked descriptors and against a drawn sample per backend on macOS.

| Language | Package | Outputs | Dark | macOS | iOS | visionOS | Linux | Engine version (macOS) |
|---|---|---|---|---|---|---|---|---|
| mermaid | Swift-Mermaid | PDF, SVG | yes | tested | built | built | unsupported | mermaid-12.3.0+swift-mermaid.2 |
| plantuml | Swift-PlantUML | PDF, SVG | yes | tested | built | unsupported | unsupported | plantuml-1.2026.10+graphviz-…+swift-plantuml.1 |
| graphviz | Swift-GraphViz | PDF, SVG | no | tested | built | unsupported | unsupported | graphviz-graphviz 16.1.0 (graphviz-pure 1.2.0)+swift-diagrams.1 |
| vega-lite | Swift-Vega-Lite | PDF, SVG | yes | tested | built | built | unsupported | vega-lite-6.5.0+vega-6.4.0+swift-vega-lite.4 |
| echarts | Swift-ECharts | PDF, SVG | yes | tested | built | built | unsupported | echarts-6.1.0+swift-echarts.3 |
| g2 | Swift-AntV | PDF, SVG | yes | tested | built | unsupported | unsupported | g2-5.4.8+g-6.3.3+swift-antv.1 |
| observable-plot | Swift-Plot | PDF, SVG | yes | tested | built | unsupported | unsupported | plot-0.6.19+swift-plot.1 |
| widget | Swift-Composition-Graphics | PDF, SVG | yes | tested | built | built | unsupported | composition-graphics-0.1.0 |
| composition | Swift-Composition-Graphics | PDF, SVG | yes | tested | built | built | unsupported | composition-graphics-0.1.0 |

*Tested*: drawn in `swift test` on macOS. *Built*: the package compiles for
the simulator (`xcodebuild build`), nothing ran. *Unsupported*: the manifest
does not link the backend on that platform. Linux builds and tests the core,
catalogue, projection, runtime and CLI; every backend reports itself as
`unsupportedPlatform` there.

## Runtime contract

`Tests/DiagramRuntimeTests` with a scripted backend, on macOS and Linux:
cache hit on repeated input; miss on appearance or resource identity; equal
requests share one render; cancelling one of two subscribers returns
`CancellationError` to it alone while the other gets the artwork from the same
render; cancelling all stops the render; a `DiagramSlot` rejects the result of
an older request; parse errors are cached with their position, engine
failures are not; the cache stays within count and byte limits; concurrency
is bounded. `Examples/CoreClient` exercises the runtime from an external
package without SwiftUI or any backend.

## Evidence

| Check | macOS | Linux |
|---|---|---|
| `swift test` | 52 tests, 0 failures | 40 tests, 0 failures (backend tests compiled out) |
| `diagram-engine capabilities` | 9 linked | 9 unavailable, `unsupportedPlatform` |
| `diagram-engine render flow.mmd --format svg` | SVG written | — |
| `diagram-engine project … --engine vega-lite --theme midnight` | PDF written | — |
| unregistered language | exit 3 | — |
| `Examples/CoreClient` | own engine draws; Mermaid → `notRegistered`, source kept | built and run locally |
| `Examples/StandardClient`, run from a copy outside the checkout with `.build` moved away | 7 artworks; resources load from 14 copied bundles | 7 × `unsupportedPlatform` |
| `Examples/BaselineClient` (Swift-Diagrams `8a766534`) | Mermaid identical to the candidate | — |
| iOS and visionOS simulator builds | succeeded | — |
| catalogue resources and validators | — | succeeded |

Commands are in [.github/workflows/ci.yml](../.github/workflows/ci.yml); the
run uploads them as `evidence-apple` and `evidence-linux`.

## Observed gaps

1. **Exact numbers.** `9007199254740993` becomes `9007199254740992` and
   `0.10000000000000000001` becomes `0.1` before validation, because the
   catalogue reads payloads as Swift-DesignTokens' `JSONValue` (Double). The
   projected source carries the rounded value without a diagnostic. Swift-JSON
   1.14 keeps both exactly (`originalLexeme`, `doubleValue(policy: .exact)`
   throws). Identifiers sent as schema-typed strings survive the whole path.
   Pinned by the `gap…` probes in `ExactInputProbeTests`.
2. **Distinct UTF-8 keys.** Precomposed and decomposed `é` collapse into one
   key in `JSONValue` (a Swift dictionary); Swift-JSON keeps two members.
3. **Requested size.** Observable Plot draws 640 × 398 pt for a requested
   640 × 360 pt: the legend is added outside the plot height.
4. **Style on raw sources.** A raw request has no style field; tokens reach a
   backend only inside a projected source, and the adapters lock the theme to
   the request's appearance.
5. **Resolution weight.** See the target graph: a core-only client downloads
   every backend's binaries.
6. **Engine version label.** The Graphviz adapter reports
   `+swift-diagrams.1`, the old package name. Renaming it changes cache keys.
7. **Runtime on device.** iOS and visionOS are built, not run.

### Since the checkpoint

- Gap 1 and 2 have an exact entry point: `ExactProjectionInput` reads data,
  context and parameters with Swift-JSON, and `Projector.project(_:engine:)`
  throws `ExactPayloadError` naming every field that would round or merge
  (`data[0].value: 9007199254740993 has no exact binary floating-point
  value`), unless a `PrecisionPolicy` allows rounding at that path. The CLI
  reads payload files this way. The `JSONValue` entry point is unchanged.
- Gap 3: the Plot recipe subtracts Swift-Plot's one-row legend (38 pt) from
  the requested height; the projected-path test now requires 640 × 360 pt on
  every backend.
- Gap 6: the Graphviz adapter reports `+swift-diagram-engine.1`; persisted
  caches keyed by the old label miss once.
- The runtime takes an optional `renderTimeout`; a render past it fails as a
  transient backend failure and is never cached.
- Document style (Atlas check-in, 2026-12-19): the six style mappings of
  Swift-Diagrams PR 17 live in `DiagramEngines` (`StyleInjection`,
  `DiagramStyleMapping`). `DiagramRequest.style` is a field of
  Swift-DiagramKit (0.3.1, a compatible addition; 0.4.0 would not resolve
  next to the `0.3.0..<0.4.0` pins of Swift-Plot and
  Swift-Composition-Graphics). The style is part of the request, so it is
  part of `DiagramRenderKey` without a `resources` entry.
- `DiagramStyle(roles:)` maps the projection's DTCG roles onto the document
  style; `Projector.documentStyle(theme:)` serves raw sources, and projected
  requests carry the same style. Values `DiagramStyle.validate()` would reject
  are dropped, not thrown. Plot and the composition engines ignore
  `style`; the Plot recipe already writes the theme into its source.
- Font sizes follow the [X07B reference units](../contracts/design/x07b/bindings.json).
  `StyleRoles.fontSize` and the Vega-Lite, ECharts and Plot recipes use CSS px.
  `DiagramStyle(roles:)` converts 16 px to 12 pt before validating against
  DiagramKit's 200 pt limit. Passing 12 pt directly gives the same result.
  Graphviz uses points. Mermaid takes CSS px (200 px maximum). PlantUML
  takes whole SVG units for `defaultFontSize`, rounded to the nearest pixel
  with a minimum of one. Its parser reads 10.5 as 105. Device scale and
  output frame dimensions are independent of this conversion.
- Recipes (round 2): `RecipeBook.bundled()` reads every
  `<specimen>.<engine>.liquid` in `Resources/Recipes`. Seven more specimens
  project onto Vega-Lite, ECharts and Plot: stacked-absolute-column,
  vertical-category-column, horizontal-ranked-bar, numeric-multiseries-line,
  zero-baseline-area, categorical-heatmap, and radial-part-to-whole (Vega-Lite
  and ECharts only; Plot has no arc mark). Ranking is done in the recipe, so
  every engine gets the same explicit category list; equal values keep the
  declared order. Rows whose category is missing from `categoryOrder` are left
  out. Heatmaps ramp from the stroke role to the first palette color (the
  candidate themes set `areaFill` to the first palette color). Plot's ramp
  legend takes 55 pt, which the heatmap recipe subtracts. The CLI takes
  `--allow-rounding <path,...>`; without it the catalogue example of
  radial-part-to-whole (`innerRadius` 0.35) is refused as inexact.
  Checked on Linux by projection tests and by rendering every projected
  source with the pinned upstream versions (vega 6.4.0, vega-lite 6.5.0,
  echarts 6.1.0, Swift-Plot's engine script): all 640 × 360 pt.

- Renderer releases: Mermaid 0.4.2, ECharts 0.3.0, Vega-Lite 0.2.0, AntV
  0.2.0 and PlantUML 0.2.0. ECharts and Vega-Lite draw without WebKit (PDF
  through VectorKit on every platform); AntV and PlantUML run on
  DiagramKitWeb; PlantUML and AntV SVG attribute order changed, drawings did
  not.

- Swift-Temporal-Graphics 0.1.0 registers `temporal` (`*.temporal.json`)
  on macOS and iOS: calendars and clocks drawn with CoreText, text as glyph
  outlines, PDF and SVG, light and dark. 0.2.0 adds the profiles
  `calendar.sheet-month` (admits highlight) and `calendar.sheet-year`
  (structure only) with an optional `sheet` object; the engine version is
  `temporal-graphics-0.2.0`, and Linux still lays out only.

- Swift-Color-Graphics 0.1.0 registers `color` (`*.color.json`) on macOS
  and iOS: swatches, palettes, contrast and theme matrices, hue wheels and
  colour-vision previews on Swift-Color, PDF and SVG. It does not draw dark
  (swatch colours are never restyled) and ignores the request's style; the
  chart size replaces the source's frame.

- Swift-Cartography 0.4.0 (registered first with 0.2.0) draws `map` (`*.map.json`) on macOS and iOS:
  maps from presets and MapRequest JSON over the bundled Natural Earth 1:50m
  pack, PDF and SVG. No dark drawing and no request style (themes come from
  the document); the document's frame wins over the chart size. Since 0.3.0
  areas from GeoJSON or author input must be topologically simple:
  self-intersecting or wrongly nested areas fail as invalid input. 0.4.0
  renames the packs to `natural-earth-v5.1.2-{standard-50m,detail-10m}-r2`
  (part of `engineVersion`, so cached maps miss once) and draws highlighted
  features in front within their own layer instead of on top of all layers.

- Swift-Chart-Graphics and Swift-Graph-Graphics have adapters but no release,
  and this package's manifest takes released versions only. The adapters and
  their registrations are compiled only with the condition `NATIVE_GRAPHICS`.
  `Scripts/CI/native-candidate.py DESTINATION` writes a copy whose manifest
  names fixed revisions; CI builds and tests that copy on Linux and Apple.
  A normal build is the same as before: the catalogue lists both engines
  without a language, and their types keep the route `unreleased`.
  - `swift-charts` (`*.chart.json`) draws the 134 qualified charts on macOS and
    iOS. The source is `{selector, data, context, parameters, theme}` in the
    form of the catalogue's contracts; unknown fields are an error. PDF only.
    `theme` is `standard`, `editorial` or `midnight`; the request's style is not
    applied. More than three categories in colour are an error. The engine
    version contains the system version, because Swift Charts belongs to it.
  - `graph` (`*.graph.json`) draws indented, tidy and radial trees and mind maps
    from rows with a parent or with a path. PDF and SVG, with the document
    style. A drawing is as large as its tree. Networks and control flow are
    left out: they need the Graphviz layout, which that package does not
    offer in a release yet.
  - `Projector.bundled()` gets one recipe per contract that hands the checked
    payload over unchanged: 103 charts and 4 trees draw from a document. Three
    charts have a contract but no recipe: the adapter takes no images for the
    image scatter, and the package has other fields for the ordered event
    timeline and the state timing traces. The other 28 charts have no contract
    here yet and draw from raw source.
  - To activate them, once Swift-Styles (with `diagram-v1`), Swift-Chart-Graphics
    and Swift-Graph-Graphics have releases: move the lines the script adds into
    `Package.swift` with versions, remove the condition, and let
    `tools/build_swift_resources.py` give the rows of
    `catalog/realizations/unreleased.tsv` the routes `recipe` (with a contract)
    and `native`.

- Data-first selection (pilot: grouped-column and stacked-absolute-column).
  `Projector.select(_:among:support:)` takes one `Dataset` (exact Swift-JSON
  data and context, role bindings, `DataQualifications`, `PrecisionPolicy`
  exact by default) and returns every specimen with separate fields for
  suitability (`suitable`, `needsInformation`, `unsuitable`), violations,
  missing facts, recipe availability and local rendering per route
  (`renderable` with engine version and outputs, or `sourceOnly` with the
  reason). `Catalog.checkSemantics` holds the rules both selection and
  `Projector.project` apply: one value per category and segment pair
  (`data[6]` duplicates `data[0]`), no gaps (a gap is not a measured zero),
  categories and segments from the declared order, and for the stack
  non-negative components and confirmed additivity. Additivity is a fact the
  caller states; the context schema stays closed. Nothing is summed and no
  zero is inserted. Specimens without rules report `schemaOnly`.
  `Projection.defaultedParameters` names the parameters taken from the
  schema defaults. The ECharts grouped recipe sets `min: 0` only when no
  value is negative. The CLI gains `select`, and `project --data` no longer
  fills missing parts from the example.
  Observed on Linux: 24 selection tests, 12 sources (2 profiles × 3 recipes ×
  2 themes) from one dataset; macOS draws them in CI (Dataset client step).

- Swift-Liquid 4 and Swift-JSON 2 (issue 17). `DiagramProjection` hands Liquid
  the encoded bytes (`LiquidValue(parsing:)`). Two number rules apply in
  sequence and stay separate. The catalogue's `JSONValue` stores a Double, so
  `9007199254740993` and `0.10000000000000000001` round there, and
  `ExactProjectionInput` reports the field before anything is projected. The
  Liquid parser then reads a number without fraction or exponent as `Int64`
  and refuses a larger one with its JSON Pointer; there is no global fallback
  to the nearest Double. Every dependency range is open up to the next major
  version.

## Shared contract decisions needed

- **Exact payload value** (Swift-DiagramKit / Swift-DesignTokens owners, and
  Swift-Liquid for numbers past `Int64`): whether the catalogue and projection
  move to Swift-JSON's `JSON` here, and how a recipe writes an exact number
  (lexeme pass-through in `to_json`, or a Liquid number type). The engine can
  adopt Swift-JSON locally without a cross-repository change; Liquid's
  `LiquidValue(parsing:)` refuses integers outside `Int64` and turns all
  decimals into Double.
- **Capabilities in the contract** (Swift-DiagramKit): `BackendCapability`
  and the unavailable/invalid distinction live in `DiagramRuntime` today
  because `DiagramError.unsupportedLanguage` cannot say why.
- **Typed style capabilities** ([Swift-Diagrams#8](https://github.com/ThorFuchs/Swift-Diagrams/issues/8)):
  drawing styles and Paint overrides. The resolved document style
  (`DiagramStyle`) is settled; named diagram roles (axis, legend, palette,
  background) are requested in Swift-DesignTokens CT-D01.

Not touched here: releases, downstream pins, retirement of Swift-Diagrams and
writes to other repositories.
