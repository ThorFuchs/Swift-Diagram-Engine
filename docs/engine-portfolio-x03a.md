# X03A — Engine portfolio and realization architecture

2026-12-16 · **Architecture inventory, not production admission.**
[Machine-readable portfolio](../catalog/architecture/engine-portfolio-x03a.yaml) ·
[Pinned repository evidence](../catalog/architecture/engine-source-lock-x03a.json).
Base: X02 `0fadfb3fd4d04d2e80649bdfb5375250f1cd6b19`.

The architecture must enumerate all selected engines and specialist paths. AntV G2 and Apache ECharts were missing from the previous conceptual diagram, though both were already classified in X01. This checkpoint corrects the architecture, without changing the existing ten semantic models, 143 Plot specimens, seven X02 reference profiles, or 501 Gallery observations. It precedes the common profile/realization contract, rather than implementing that contract itself.

## Portfolio overview

```mermaid
flowchart TD
    S["Semantic source: data model, domain authority, schema"] --> P["Engine-independent Visualization Profile"]
    P --> Q["Qualification, normalization, topology and realization selection"]
    Q --> R["Existing language-based dispatch: Swift-Diagrams"]
    Q -.-> PL["Observable Plot: catalogue candidate"]
    Q -.-> T["Swift-Temporal-Graphics: calendar and clock"]
    Q -.-> C["Standalone Cartography: D3 Geo + Natural Earth"]
    Q -.-> K["KaTeX: adjacent notation path"]
    R --> V["Vega-Lite"]
    R --> E["ECharts"]
    R --> A["AntV G2"]
    R --> M["Mermaid"]
    R --> G["Graphviz"]
    R -.-> U["PlantUML: adapter not linked"]
    G -. "underlying dependency" .-> U
    V --> O["Engine-specific artwork"]
    E --> O
    A --> O
    M --> O
    G --> O
    U -.-> O
    PL -.-> O
    T -.-> O
    C -.-> O
    K -.-> O
    O --> B["Output: SVG, PDF, PNG or specialist contract"]
    O -.-> VK["Swift-VectorKit: downstream artwork service where used"]
    Z["Penrose: deliberately deferred"]
```

This is a target architecture and a snapshot of technical linkage, not an executed end-to-end pipeline. Dotted paths indicate specialist, candidate, conditional or optional connections, not an established common adapter API. Swift-Diagrams owns technical dispatch by language, not semantic profile selection. PlantUML's lower-level Graphviz dependency does not make PlantUML a currently linked Swift-Diagrams engine.

| Lane | Engine | Repository / programme state | X01 examples |
|---|---|---|---:|
| Quantitative | Observable Plot | Swift-Plot, catalogue-first candidate (143 specimens) | — |
| Quantitative | Vega-Lite | Swift-Vega-Lite, linked | 63 |
| Quantitative | Apache ECharts | Swift-ECharts, linked | 78 |
| Quantitative | AntV G2 | Swift-AntV, linked macOS/iOS | 90 |
| Relational / typed | Mermaid | Swift-Mermaid, linked | 96 |
| Relational / typed | PlantUML | Swift-PlantUML exists, conditional adapter not linked in pinned router | 72 |
| Relational / typed | Graphviz | Swift-GraphViz, linked macOS/iOS | 45 |
| Specialist | Temporal Graphics | Swift-Temporal-Graphics, bounded native implementation candidate | — |
| Specialist | Cartography | Standalone Swift-hosted engine planned, package/repository name not verified | — |
| Adjacent notation | KaTeX | Swift-KaTeX, separate math path | 57 |
| Deferred | Penrose | Swift-Penrose repository exists, explicitly parked | — |
| | **Total Gallery observations** | **7 Gallery engines** | **501** |

Seven existing Gallery engine packages, three additional visualization programme entries (Plot, Temporal, Cartography), and one intentionally deferred entry (Penrose) = eleven portfolio entries. KaTeX is included for portfolio completeness but is not a general chart engine.

### The already existing technical router

The [Swift-Diagrams manifest](https://github.com/ThorFuchs/Swift-Diagrams/blob/b76e7f9e9803ba01e045f86613c3eefa580e2a5d/Package.swift) declares an engine-free `Diagrams` product and a `DiagramEngines` product. Five dependencies and corresponding products are active: Mermaid, Vega-Lite, ECharts, AntV and Graphviz. AntV and Graphviz link on macOS and iOS only. PlantUML's dependency and product are commented out; its README describes a conditional adapter. This is a manifest observation, not a build, release or runtime check, and may change independently of X03A.

[Swift-VectorKit](https://github.com/ThorFuchs/Swift-VectorKit/blob/c4a69f099668cadad52739f976a98a89240d49c2/README.md) provides downstream SVG-to-PDF/PNG realization where applicable, not a semantic/diagram engine. Not every engine uses the same host or output path. The Gallery is the reference/demo app, not the technical router. Its frozen manifest is older than the router snapshot and must not be used to infer current linkage.

An additional repository, RhoeDiagram (README calls it RhoeCharts), describes a native Mermaid implementation. It is not part of this selected portfolio and is not observed as linked in the pinned Swift-Diagrams manifest. No deprecation, deletion or promotion decision follows. Rhoe Graphics remains the semantic architecture source.

## Dedicated temporal visualization

[Swift-Temporal-Graphics](https://github.com/ThorFuchs/Swift-Temporal-Graphics/blob/edc2ccc6071d157a34eea07179a3b8511c3f4f0f/README.md) has a distinct native architecture and a [31-profile R2 catalogue](https://github.com/ThorFuchs/Swift-Temporal-Graphics/blob/edc2ccc6071d157a34eea07179a3b8511c3f4f0f/Catalogue/R2/profiles.yaml) with 40 original design-atlas SVG specimens. The [TG04 native first slice](https://github.com/ThorFuchs/Swift-Temporal-Graphics/blob/edc2ccc6071d157a34eea07179a3b8511c3f4f0f/Design/TG04-Native-Foundation.md) consists of month-grid and month-folio, with native temporal core, explicit Foundation.Calendar bridge, scene geometry and passive SVG.

- Calendar profiles: day, week, month, quarter, half-year, year, multi-period and radial/calendar-matrix/agenda views.
- Four clock design profiles: day-cycle, analog, digital and world. They are **design profiles**, not yet claimed implemented and qualified.
- A civil calendar, interval, instant and duration are not interchangeable. Calendar identity, zone/locale, precision and supplied content must remain explicit.
- Display-only static document graphics; no live clock, interactive scheduling, capacity planning, timesheets or Gantt in this native scope. Other engines can realize qualified timeline or Gantt profiles independently.

## Dedicated cartography

The agreed separate programme uses native Swift orchestration with [d3-geo](https://d3js.org/d3-geo) for spherical geographic algorithms and [Natural Earth](https://www.naturalearthdata.com/downloads/) for curated basemap data. d3-geo's [path generator](https://d3js.org/d3-geo/path) maps geometry to projected paths; Natural Earth is the data source, not a geometry or rendering engine. The publisher's [terms](https://www.naturalearthdata.com/about/terms-of-use/) place its raster/vector datasets in the public domain. Available scale families are 1:110m, 1:50m and 1:10m. No data edition or hash has been selected/downloaded in X03A.

Proposed boundary:

- Authoritative sphere-referenced Place/GeoPath and explicit coordinate/domain contracts, not permanently projected paths.
- Version-pinned local Natural Earth data; feature identity, boundary policy, dataset edition/resolution and provenance tracked separately from visualization profile.
- Explicit projection, fit, clipping, longitude wrapping, antimeridian and polygon winding/geometry qualification before path output. Avoid assuming arbitrary source GeoJSON is immediately compatible with every spherical geometry convention.
- Static vector maps with layers, boundaries, place labels, point/region/route overlay and thematic encodings. No online map, tile, satellite or navigation service.
- Choose output projection and scale for the use case; cartographic accuracy and label feasibility are independently qualified. Plot/Vega-Lite/ECharts map capabilities remain possible alternative realizations for narrowly qualified profiles; they do not replace the standalone programme.

The package name and repository are deliberately unset; no exact cartography repository was verified in this bounded discovery. D3 Geo is the proposed kernel, not a claim that the cartography engine is implemented or wholly native Swift.

## Consequences for X03 profile design

A profile must declare its semantic source, intent, qualification, role/topology and normalized input without depending on an engine name. A separate, versioned realization capability must state engine identity, admitted profile version, adapter, supported platform/output, unsupported inputs, and verification evidence. Do not select by repository existence, Gallery count, language routing or shared visual marks. A single profile may have multiple qualified realizations, or none yet. Story/Board and deferred Penrose remain out of active admission.

Validation: `python3 tools/validate_engine_portfolio_x03a.py` checks the eleven identities, complete seven-engine Gallery mapping, 501 rows, five active links, PlantUML boundary, temporal evidence scope, planned cartography, deferred Penrose, infrastructure separation and unchanged Plot counts. The source-pinned snapshot is not a continuous remote health check. None of the repository files in the other packages was modified.
