# X06 — visualization portfolio and three-level semantic scope baseline

2026-12-16 · Design scope qualification, not implementation or production admission. X04 and X05 are frozen historical snapshots. X06 is the current additive classification.

## Semantic selection contract

A model chooses the primary relation in the input, not a Swift collection type, mark, engine, file format or visual resemblance. A family chooses the communicative/projection intent *within that model*. A profile chooses the bounded input contract, projection, invariants and explicit properties. A specimen instantiates a profile with concrete data and parameters; simple/advanced/showcase, colors, theme, orientation, locale, scale, frame, annotations, renderer and implementation status are orthogonal. No fourth semantic level is required.

The canonical key is `model/family/profile`. Both family and profile ID alone may be ambiguous. Preserve stable historical IDs and source identities. Do not select by an example title, raw mark, or engine. Engine proposals are many-to-many; a source reference is not proof of semantically equivalent execution.

| Model | Primary input / relation | Boundary |
|---|---|---|
| Keyed measures | Stable key and comparable measures, components, targets | No inferred continuity or sampling distribution |
| Sample populations | Raw observations or declared statistical summaries | Estimator, binning, population or uncertainty matters |
| Multivariate observations | Observation identity plus paired/multiple attribute roles | No continuity inferred from row order |
| Indexed series | Ordered index, intervals, or explicit sequence | Temporal analytical axes are not calendars |
| Indexed grids | Cell/axis keys and their values | A rendered grid is not necessarily a grid input |
| Role-structured | Typed slots and explicitly defined relations/constraints | Not every typed structure is an arbitrary graph |
| Trees | Roots, parent-child ancestry, unique membership as contracted | A general graph is not silently a tree |
| Graphs | Nodes, links, edge semantics and constraints | Layout algorithm is not a semantic type |
| Geography | WGS84 position, area, route and optionally joined data | Pure reference maps belong to Cartography; statistical overlays to analytical engines |
| Fields | Planar/sampled positions, functions, continuous or discrete field values | No projection to Earth assumed |
| Civil temporal structure | Civil dates, calendrical units, clock/astronomical event representations | No Gantt allocation, elapsed-time scale or astrology |
| Color design | Color identities, explicit paths, proportions, roles or derived color evidence | Color itself is the subject, not a chart encoding |

## Complete inventory and candidate status

- [Model index](../catalog/unified-x06/models.tsv): all 12 semantic models, plus 3 non-semantic accounting lanes.
- [Family index](../catalog/unified-x06/families.tsv): **122 distinct semantic family IDs, 130 scoped family placements**.
- [Profile index](../catalog/unified-x06/profiles.tsv): **294 semantic profile placements** (292 distinct bare IDs), plus 13 auxiliary placements. All 300 X05 placements preserved; seven additive candidates.
- [Taxonomy](../catalog/unified-x06/taxonomy.yaml): canonical machine-readable hierarchy, with purpose, data relation, carrier candidates, qualifications and boundary from the prior reviewed ontology.
- [Supplemental specimen index](../catalog/unified-x06/supplemental-specimens.tsv): 200 explicit new source references relative to X05; no generated media copied.
- [Source lock](../catalog/unified-x06/source-lock.json), [summary](../catalog/unified-x06/summary.json), [engine scope](../catalog/unified-x06/active-engine-scope.yaml).

The profile index preserves the X05 fields including historical evidence counts and links. The latter counts are source/fixture records, not necessarily distinct graphics or rendered artifacts. The current Color R1 contract, typed input and checks appear alongside the old records. For legacy profiles, their existing profile contract reference is authoritative, together with the family qualification and model selection boundary. Each profile row also carries the inherited model relation, contextual family intent and family qualification, so the complete hierarchy is independently queryable. An unqualified-source-candidate is explicitly an open individual contract; no shape-only equivalence or concrete Swift API is inferred. All 294 semantic placements remain candidate-not-admitted centrally. The summary explicitly counts 201 documented contract references and 93 open individual semantic source-candidate contracts; those open rows are a future contract-completion queue, not a scope omission.

## Collision and boundary review

The repeated family IDs below are retained with distinct model context. A common mark or layout primitive does not authorize exchanging inputs.

| Shared bare ID | Model-specific selection |
|---|---|
| bar | Keyed-category magnitude versus index-ordered change/period/season value |
| dot | Named-category comparison versus a population of samples with optional summary |
| unit | Equal-denomination composition versus individually counted observations |
| directional | Binned sample distribution at bearings versus indexed directional sequence/profile |
| model-diagnostic | Population density versus indexed model-curve discrimination (ROC) |
| scatter | Aggregated sample bins, paired observations, or indexed row/column bubble cells |
| tensor-heatmap | Ordered sequence of diverging values versus correlation cells of a declared grid |

Two repeated bare profile IDs require an explicit contextual selector:
- `keyed-measures/dot/point-interval-estimate`: named-category value plus prepared bounds; `sample-populations/estimate-interval/point-interval-estimate`: statistical estimate with estimator, population, interval semantics and units. Bounds alone do not prove uncertainty.
- `keyed-measures/polar-area/directional-frequency-rose`: prepared direction-indexed weights; `sample-populations/directional/directional-frequency-rose`: a declared sample distribution or explicitly contracted frequencies with bearing/bin semantics. Do not infer sample provenance from a prepared total.

Important near-neighbors, not aliases:
- Scatter matrix is paired observations, not a source matrix; a numeric heatmap encodes values, direct-color grid directly displays actual colors.
- A hierarchy whose rectangles are area-weighted is a tree; an area-weighted partition without ancestor relation is keyed composition; a Sankey with arbitrary edges and values is a graph, unless its typed role contract selects another lane.
- Geography takes geographic coordinates; a planar field does not. Geographic route line/point map can have pure reference realizations, but valued route, choropleth, density and proportional symbol require analytic semantics and independent chart contracts. Cartography projection and layer choice are parameters; the 27 recipes are not 27 new profiles. Natural Earth 1:50m and 1:10m are cartographic dataset scales, not meter accuracy or user downloads; compile-selected resource variants remain the adopted SC-R3 plan.
- Calendar grids and fiscal views are civil temporal structures; Gantt, analytical time-series and elapsed interval schedules retain separate indexed-series/relational contracts. Fiscal start month and naming policy change the calendar context, not the profile ID.
- Hue wheel/spectrum are explicit color coordinate projections, not physical directional distributions or wavelength spectra. Image-derived palette records color identity plus derivation, not merely a generic histogram. Color-proportion strip uses actual color identities and explicit shares; an arbitrary category stacked bar does not. Contrast matrix is direct pairs and context, not accessibility certification.
- Graph labels and styles, coordinated multi-view compositions, dual axes, metric typography, document typesetting and wireframes remain separately tracked accounting lanes. Fonts, icons and flags are possible visual ingredients, not independent engine families.

## Engine/source reconciliation

10 active engine scopes in three lanes:
1. Quantitative: Plot (catalogue candidate), Vega-Lite, ECharts, AntV G2.
2. Relational and typed: Mermaid, PlantUML, Graphviz.
3. Native specialists: Temporal Graphics, Cartography, Color Graphics.

Six external package main heads equal the X04 exact source pins; 444 curated records across those six plus 143 Plot and 40 Temporal Atlas entries = 627 curated baseline records. X04 separately records 40 committed native reference artifacts and 63 defined TG06 cases, for 730 total. Do not reinterpret source entries as rendered results. Historical 730 records retained verbatim; frozen X04 fixture/source classification and reference identities remain authoritative. Swift-Diagrams manifest now links PlantUML conditionally for macOS+iOS alongside AntV and Graphviz; technical language routing is not semantic selection. Swift-VectorKit is downstream infrastructure; Gallery is a playground, not authoritative runtime coverage.

Cartography SC-R3 remains 27 recipes, 15 illustrative declarations, 11 recipe-linked profile placements plus one separate declaration-linked route placement; no execution or dataset admission. Color CG-R1 is now pinned to the real standalone package repository: 12 scoped families and 15 profiles with 45 illustrative input declarations, 15 each tier, and 3 synthetic raster input fixtures. Five profile additions preserve all prior profile keys. No production quantizer, contrast execution, color fidelity, external catalog redistribution or output rendering admitted.

Temporal: the 31 main R2 profiles remain intact, including four day/week profiles exercised by TG07 on the parallel branch. TG08 adds fiscal variants of quarter/half-year/year — not new profiles. Astro R2 adds exactly two profile placements in one astronomical-calendar family, with 14 deterministic native review-candidate definitions. The parallel work branch is a read-only pin; its source docs describe native qualification, but this pass did not inspect the generated artifact corpus, build it, rasterize it, or promote visual goldens. No astrology/ephemeris engine added. The 91 TG07 + 50 TG08 + 14 Astro R2 definitions are separately indexed; historic TG06 63 cases are not counted twice. CG-R1's 45 declarations supersede the source of the ten X05 concept profiles, not prior rendered evidence.

The user-defined scope excludes independent icons/flags/fonts, math typesetting, Penrose (deferred), and Story/Board. This is a stable design baseline, not a freeze on future individual profiles. Future changes require additive source pin, review of selection boundary, validated qualified key, explicit migration if needed, a specimen/case census, and a distinct implementation admission gate.

## Qualification gate

Run `python3 tools/validate_unified_x06.py` (PyYAML). It checks hierarchy/index bijection, uniqueness, model/family/profile and evidence arithmetic, exact X05 row inheritance, engine references, supplemental case census and accounting status. The historical source/fixture census is carried forward, not re-executed. Individual profile executability, typed API closure and interoperability are separate future work.
