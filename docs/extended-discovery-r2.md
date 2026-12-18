# CATALOG-R2 — extended example discovery

Snapshot: 2026-12-15. Baseline: R1 commit `ae0714827752a0b66c9256ecba39bbd91e2ec0ad`.
R2 preserves the 221 official Gallery occurrence records and all 85 existing
specimens. No previous draft is promoted to accepted. These are discovery
decisions, not a finished production catalog.

## Source custody

| Source | Evidence rows |
|---|---:|
| Plot v0.6.19 mark documentation (30 pages) | 232 |
| Plot v0.6.19 transform documentation (15 pages) | 92 |
| Plot v0.6.19 feature documentation (14 pages) | 117 |
| Plot v0.6.19 interaction documentation (2 pages) | 9 |
| Observable Plot Examples collection (visible indexed targets) | 40 |
| Observable Notebook Kit gallery (visible indexed targets) | 71 |
| Observable Notebooks 2.0 migrated collection (visible indexed targets) | 28 |
| Jo Wood scatter and line notebook indexed excerpts | 8 |
| Jo Wood legacy radial notebook indexed excerpts | 4 |
| Adjacent D3 waterfall example excerpt | 1 |
| Related legacy relationship matrix excerpt | 1 |
| **Total** | **603** |

The 61 pinned documentation pages contain 450 explicit plot example blocks,
402 with notebook links and 48 inline blocks; the pinned tag and individual
source blobs, counts and paths are in the [documentation manifest](../catalog/sources/plot-docs-v0.6.19.yaml).
Source block locators, API symbol names and option keys (not copied code) are
in the [ledger](../catalog/sources/extended-discovery-r2.tsv). One source
notebook can appear in more than one example or collection. Across R2 there are
542 linked non-excerpt occurrences and 463 distinct normalized exact target
URLs; 172 R2 rows share a target URL with R1, and 79 non-excerpt R2 rows point
to an earlier R2 target. Matching URLs do not establish revision identity.
Rows are evidence occurrences, not counts of distinct charts. A visible
collection target or an indexed source excerpt does not certify full notebook
review. Notebook Kit is largely D3-category or mixed; adjacent examples are
not proof of native Plot support.

## Dispositions

| Decision | Rows |
|---|---:|
| Existing specimen candidate | 293 |
| New specimen candidate | 37 |
| Feature or parameter | 162 |
| Native engine route | 5 |
| Hold for a missing contract/evidence | 35 |
| Adjacent D3 | 71 |

Adjacent D3 rows retain a separate semantic disposition. Semantic selection
uses source data shape, comparison goal, visual relationship, constraints and
derivation boundary rather than a mark function or title. Shared recipes may
serve multiple specimens with different semantic intent. For example, centered
and wiggle streamgraphs have different baseline goals; marker symbols, axis
formatting and faceting remain capabilities. Pie and donut share a single
part-to-whole contract with hole size as a parameter. Rose area requires a
separate area-proportional radius contract, not the radar family's radial
position encoding. UpSet needs aligned intersection counts and membership
rather than an ordinary bar chart. Set intersections and polar area therefore
add two draft families, for 43 families and seven primary shape groups.

## 26 new specimens

Read the YAML files under [catalog/specimens](../catalog/specimens).
New specimens use metadata schema 0.2.0 with source occurrence references
rather than mandatory R0 Gallery references; the 0.1.0 contracts are unchanged.

- Ordered and cumulative: overlapping area, centered streamgraph, horizon,
  cumulative sum, sampled function, rank bump, waterfall contributions.
- Statistical and relational: point interval, category range, relative
  frequency histogram, bivariate hexbin, grouped hexbin overlap, weighted
  density contours, convex hull, regression interval scatter, quadrant
  reference scatter, overlapping category bars, categorical field raster.
- Spatial: geographic spikes, route lines, bivariate region choropleth.
- Composition and graph: radial part-to-whole, concentric ring composition,
  radial rose area, weighted adjacency matrix, UpSet intersections.

Every specimen has semantic purpose, recommendation/exclusion, closed
normalized input, context schema, parameters, constraints, source evidence,
original synthetic data and independently authored illustrative JavaScript.
Some compositions require caller-prepared geometry, statistics or host layout
(e.g. radial paths via identity geo, D3-adjacent waterfall using interval
rectangles, UpSet aligned coordinated Plot instances). No built-in Plot pie,
UpSet or waterfall mark is asserted. Bivariate legend, accessibility,
layout, output determinism and performance remain qualification items.

## Qualification

The structural validator reports 111 metadata, 333 positive input/context/
parameter validations, 333 negative fixture validations and 111 JavaScript
syntax checks. All 43 families have a draft specimen. See
[evidence](../evidence/catalog-r2-validation.json). Neither semantic constraints
nor Plot execution are tested; Swift bindings, Liquid recipes, rendering and
runtime qualification are deliberately not authored. Notebook code, images
and datasets are not vendored.

## Remaining discovery and closure

- Inspect the remaining 188 distinct R1 target notebooks without direct
  code-symbol evidence.
- Enumerate individual charts in each of the six Jo Wood 2.0 galleries.
  All notebook pages were located, but full dynamically rendered examples were
  unavailable through the indexed view; only explicit scatter, line and legacy
  radial excerpts are counted.
- Review nested notebooks and provenance/engine dependencies for the registered
  collections. Additional Fil collection leads are registered, not counted.
- Resolve graph layouts, scalar/geographic field preparation and other holds.
- Compare role contracts to Rhoe Graphics/Core and qualify the semantic split,
  then later implement and runtime-qualify recipes.

The bounded documentation and visible collection inventories are accounted for,
but the extended source universe and notebook content review are not exhausted.
