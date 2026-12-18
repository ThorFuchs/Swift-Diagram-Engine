# R2C — Search-index recovery, focused second look and semantic consolidation

Status: draft discovery; no runtime, Liquid recipe, Swift engine or analytical qualification.

## Wave C1 — target-specific search

The previous R2B baseline contains 611 distinct linked targets and 1,008 evidence occurrences.
C1 searched all 396 targets matching the frozen R2B scope rule: a hold was attached, or live evidence
was not one of R1-code, fil-code, jo-visible-cells and the open state was dynamic shell, unavailable,
or indexed page without engine code. The other 215 targets retain their prior evidence; we did not
search them again. All 611 targets are reconciled in the target overlay.

| Search attempt disposition | C1 | C2 |
|---|---:|---:|
| Same-path indexed API symbol(s) | 85 | 12 |
| Same-path result without API symbols | 20 | 4 |
| Related result only | 159 | 37 |
| No parsed result | 132 | 0 |
| Total | 396 | 53 |

C2 retries 38 unresolved hold-target searches using semantic title rather than slug and adds
15 companion source queries. Both C1 and C2 use public search results, not a bypass of notebook
rate limits. The search ledger records query, returned URLs, symbol names and evidence state,
not upstream notebook code. A same-path match means the decoded path matched on the same host
(or observablehq.com / old.observablehq.com alias); arbitrary forks and other hosts are related
evidence. Query strings, fragments, version suffixes where absent from search results, revisions,
full cells and symbol ownership within a search excerpt are **not** certified. “No parsed result”
means no parsable result section in the returned response, not a claim that the notebook is absent.

Across the 611 reconciled targets, 91 have same-path symbol-bearing indexed excerpts, 19 have
same-path results without symbols, 163 have related results only, 123 have no parsed result,
and 215 were not re-queried. These counts refer to targets and search evidence, not unique charts
or fully read notebooks. Pinned R2 documentation and verified R2B live observations remain separate.

## Wave C2 — targeted interpretation

Key findings:

- The official pinned line and transform blocks disambiguate a geographic line with a variable
  segment attribute and traffic observations with a group median. The traffic example is not a
  temporal profile despite its name.
- Fil's indexed scatterplot matrix uses pairwise facets, variable-specific normalization and optional
  diagonal distributions. Our initial specimen is explicitly numeric and off-diagonal; mixed-type
  automatic selection and diagonal histograms are future composition choices.
- The statistical collection exposes at least two concrete additional compositions: a sample strip
  with range/mean and a grouped maximum bar. Both are individually recorded. Full cell enumeration
  remains open. The Our World In Data notebook is an indexed count-by-year-and-tag stacked bar:
  not a catalog of distinct OWID charts.
- Skies Plot combines group magnitude with unit dots representing a subset. Its random placement
  is not a measured coordinate. Our independently designed fixture uses deterministic placement.
- The map Voronoi example must not be interpreted as spherical nearest-site regions. Pinned
  v0.6.19 source inspection confirms position projection before planar Delaunay and frame clipping.
  See [source audit](../evidence/catalog-r2c-upstream-source-audit.json). True spherical-distance
  cells remain an explicit Geo engine concern.
- The moon calendar is a composite of temporal slots and an astronomical model/custom glyph,
  not a built-in Plot chart. The train schedule's stem-and-leaf analogy is a timetable, not a
  numeric radix decomposition. Typography and decorative examples remain outside chart admission.
- Treemap, circle packing, icicle, parallel sets and seating-layout examples are adjacent layout
  evidence. The new draft contracts explicitly accept prepared geometry; they do not assert
  that Observable Plot supplies these layouts natively.

## Wave C3 — semantic closure

All 72 R2B hold occurrences were reconsidered individually, as were all 71 adjacent-D3
occurrences. Those dispositions overlay, never overwrite, earlier frozen ledgers. In addition
two PSR waveform occurrences were corrected to ordered-signal rather than density semantics, and
nine companion-source evidence occurrences were registered. There are 154 explicit
review rows in the overlay. Disposition counts for the prior **72 hold occurrences**:

| Decision | Count |
|---|---:|
| New draft specimen mapping | 26 |
| Existing specimen mapping | 2 |
| Feature/derivation policy | 5 |
| Native engine route | 7 |
| Out of scope (nonquantitative / simulation) | 6 |
| Explicit remaining hold | 26 |

The 26 remaining hold occurrences are not 26 necessarily distinct chart types.
A single specimen can have many independent evidence occurrences. The 15 new
specimen IDs (10 additional families) are:

| Specimen | Distinction / engine boundary |
|---|---|
| geographic-bounding-boxes | Geographic coverage extent, not exact region shape |
| geographic-valued-route | Ordered route plus scalar segment attribute |
| projected-voronoi-map | Projected Euclidean nearest sites, not geodesic distance |
| geographic-grid-contours | Scalar field threshold topology, not event density |
| geographic-grid-raster | Geographic continuous scalar samples, not planar raster |
| grouped-strip-with-summary | Raw observations plus explicit median/summary |
| scatterplot-matrix | Pairwise variables sharing per-variable domains |
| ordered-signal-ridgeline | Common-unit offset signal profiles, not density estimates |
| prepared-treemap | External hierarchy rectangle layout, Plot rect |
| prepared-circle-packing | External hierarchy circle layout, Plot dots |
| prepared-icicle | External depth/interval hierarchy layout, Plot rect |
| prepared-parallel-sets | External conserved categorical path bands, Plot areas |
| prepared-semicircular-seat-map | External seat allocation, one dot per unit |
| ranked-bar-sequence | Host temporal frame selection and transitions, static Plot frame |
| count-proportion-unit-strip | Group widths plus individual subset dots |

New schemas are closed-role structural drafts. The geometry/aggregation contracts
describe invariants without pretending executable analytical validation exists.
Prepared geometry sketches are intentionally expressed as normalized record fixtures,
not implementations of the upstream layout algorithms. No source notebook, dataset,
image, or cell code is copied. The only copied bibliographic facts are titles, links,
API symbol names and pin identifiers. Every fixture and JavaScript sketch is independently authored.

## Next qualification gates

Before implementation: review unresolved domain cells and full nested source inventories with
direct source access (without bypassing limits), settle metric-specific spherical geometry,
format-specific CRS and missing raster handling, and independent visual goal of custom
stereohistogram, projected 3D and centered heatlane. Separate host admission, preparation,
layout and Plot renderer obligations. Verify per-family semantics, accessibility including
motion-reduced frames, geometry, runtime and eventual JSON-to-Liquid lowering in independent waves.

See [coverage](../catalog/coverage.yaml), [C1/C2 attempt ledger](../catalog/sources/deep-search-attempts-r2c.tsv),
[all-target reconciliation](../catalog/sources/deep-target-reconciliation-r2c.tsv),
[occurrence closure](../catalog/sources/deep-occurrence-closure-r2c.tsv), and
[validation](../evidence/catalog-r2c-validation.json). Prior discovery files and specimen YAMLs
are intentionally unchanged.
