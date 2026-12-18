# CATALOG-R3A — bounded discovery closure and semantic qualification entry

Baseline R2D: `c020dfbbd62d0b84480618759f86e622db6956b5`. Snapshot 2026-12-15.
Decision: close active broad discovery, with explicit deferrals; begin staged
semantic qualification. No source-exhaustiveness, implementation, or release
admission claim. All 143 specimen files preserved byte-for-byte; no stable IDs,
paths or recipe-group candidates changed.

## 1. Discovery closure gate

All 14 R0 source IDs are still in the registry of 37 entries. Every registry
entry is reconciled to the R2B/C/D evidence ledgers or classified as a reference
or reviewed collection container. Existing receipts inventory 221 original
gallery occurrences, 450 pinned API examples across 61 pages, and 611 R2B
target URLs. The R2C reconciliation covers all 611; these are different counting
units and must not be added as unique charts.

R3A additionally inspected the public index listings for:

- [Official Plot topics](https://observablehq.com/@observablehq/-/collection/plot):
  40 topic headings, mapped individually to pinned documentation pages.
  This is topical coverage, not a claim that the old notebook snippets equal
  the pinned documentation blocks.
- [Fil legacy Plot page 1](https://old.observablehq.com/collection/@fil/plot)
  and [page 2](https://old.observablehq.com/collection/@fil/plot?page=2):
  60 memberships, 30 per page, rather than only the 40 previously visible.
- [Fil legacy examples](https://old.observablehq.com/collection/@fil/plot-examples):
  28 memberships. Legacy/current listings have different snapshots and membership
  counts; title/slug matches are not verified URL or revision deduplication.

128 listing rows: 40 pinned-topic matches, 85 prior title/slug matches,
two previously unmatched feature candidates (conical gradient, count distinct)
and one domain hold (Project Gutenberg anniversary, linked body unavailable).
Target clicks for the unmatched titles and selected other topics were partially
unavailable. The two feature candidates are title-based, not verified bodies.

Selected indexed excerpts give additional confidence: custom function-mark SVG
is a renderer extension, repeated independent plots are composition/host policy,
and experimental beeswarm is a raw-observation collision arrangement. The
ARPANET excerpt reveals prepared nodes and links without arrowheads: a straight
undirected network is a potential separate selectable specimen within the existing
network family, or a directionality mode with an explicit data contract; do not
silently use the directed-network specimen. No new specimen admitted here.

No major original source category was left without **bounded** evidence.
Unresolved: 43 R2D hold occurrences across 31 distinct exact URL strings
(including duplicates across collections), plus the new Gutenberg hold.
Of the 43 occurrences, 26 are domain examples, 10 nested-inventory holds, five
potential semantic boundary occurrences, one native route-computation question,
and one historical API. The semantic candidates include non-Euclidean Voronoi,
CIELChab color-space and centered heatlane. Astronomical, spherical geometry,
3D and custom extensions also remain separate capability/routing questions.
Prior source-cell holds are preserved even where an excerpt supports one
composition. This is a risk-based stopping decision, not a literal complete
source reading. Reopen when a concrete encoding/metric/denominator/topology
is evidenced, not just another listing.

Machine-readable: [registry reconciliation](../catalog/qualification/source-coverage-r3a.tsv),
[additional listings](../catalog/qualification/additional-listing-check-r3a.tsv),
[deferred holds](../catalog/qualification/source-holds-r3a.tsv),
[spot checks](../catalog/qualification/source-spotchecks-r3a.yaml).

## 2. Ontology review

Retain seven primary semantic data groups. Treat semantic carrier and normalized
rendering input as distinct: a graph rendered as cells is still a graph; a
matrix flattened to rows is still a tensor if axes/rank are meaningful; a temporal
slot grid may be normalized records but needs a calendar/temporal contract.

A first-pass family review covers all 60 families, with selection meaning,
exclusions and qualification owner. A 143-row specimen overlay preserves
existing specimen-specific intent, first and remaining constraints, assigned
family decision and execution state; the constraints are inherited from draft
YAML, **not** independent proof of their validity. Every specimen remains draft.

- 53 families retain their current contract pending specimen qualification.
- Refine three umbrella definitions without ID changes: `histogram` now
  univariate distribution (binned frequency, cumulative/empirical CDF, raw ticks);
  `density` now distribution shape (raw sample layout, statistical density,
  composite summary); `financial` now ordered price movements (OHLC vs Renko).
  This is interim compatibility naming, not a final decision against splitting
  into finer families.
- Four family boundaries held for deliberate review: `heatmap-records`,
  `tensor-heatmap`, `raster-grid`, and `vector-arrows`. Five concrete
  specimens are explicitly flagged. A paired displacement is not graph
  incidence, even if its mark looks like a directed link. Decide migration and
  compatibility aliases before moving it.
- Bar/column orientation is ordinarily a parameter; horizontal-ranked-bar has
  an additional selection rationale (magnitude ranking and label legibility).
  Retain that specimen without inventing independent semantics for every
  orientation or color choice. Prepared OHLC vs event-based Renko, raw empirical
  CDF vs supplied cumulative fractions, and raw observation swarm vs KDE do
  have different data-authority contracts.

See [family review](../catalog/qualification/family-review-r3a.yaml) and
[specimen review](../catalog/qualification/specimen-review-r3a.tsv).

## 3. Qualification layers and first executable evidence

Run the original full structural validator on the exact R2D file contents and
R3A revised taxonomy. Validate metadata, positive and negative JSON Schema
fixtures, and JavaScript syntax independently of semantics. R3A overlay
validator checks all source/group/family/specimen references and counts.

Prototype cross-record predicates cover 15 specimens. Each positive fixture
passes data/context schemas and the selected semantic predicates. Forty
mutations independently pass data/context schemas but are rejected for the
expected semantic diagnostic. Examples:

- CDF cumulative fractions cannot decrease as threshold increases.
- OHLC range must contain open/close; Renko brick size/order/continuity are
  separately checked in the fixture's declared one-brick illustration.
- Sequence logo requires alphabet membership, unique symbol/position,
  contiguous positions and unit-sum mass per position.
- Sankey validates endpoint identity and cardinality, attachment, thickness,
  DAG acyclicity, interval overlap, internal flow balance and node extent.
- Raincloud tests sample identity, ordered density grid, trapezoid mass,
  same-sample triangular KDE and type-7 quantile consistency.
- Correlation matrix tests square axes, uniqueness, symmetry and diagonal,
  not positive semidefiniteness or source estimator provenance.
- Category/time heatmaps test key uniqueness, not calendar correctness or
  missing semantics; line, band, grouped bars, ranking-domain and simplex
  tests cover explicit order/bounds/identity/complete-grid/sum contracts.

This is qualification evidence for selected predicates, not general specimen
admission. Prototype uses an absolute 1e-9 tolerance for synthetic fixtures,
not a product choice; density integration grid/tail tolerance and frequency
normalization tolerance must be typed provider policy. Current examples still
store some context as free text, notably Renko brickSize and OHLC sessionOrder;
prototype parses their illustrative forms only. A typed, versioned semantic
predicate language/Swift host implementation is future work. No rendering,
visual accessibility, browser engine, Swift carrier or Liquid recipe tests
performed. No claim that a schema-valid dataset truthfully represents the
declared statistic or geometry.

## 4. Next qualification waves

1. **R3B — normalized input roles and context:** normalize typed units,
   denominators, axes and calendars; establish stable identity, missing/gap
   contracts; make input-role binding evidence independent of rendering
   carriers. Audit all 143 constraints, classify structural versus cross-record
   versus provenance/authority. Add per-specimen positive, schema-valid
   semantic negative and boundary cases; extend executable predicate
   coverage from the 15 pilots; preserve stable IDs and version schema changes.
2. **R3C — semantic selection and ontology ambiguity:** prepare recommendation
   / avoid conditions and precedence, especially orientation vs independent
   type, raw vs prepared, count vs density, graph vs pair, heatmap axes, CDF vs
   histogram. Test alternative admissible specimens and explicit rejection
   reasons; decide family split/migration and candidate undirected network.
3. **R3D — engine authority and qualification:** document statistical
   derivation, exact geometry/layout provider, Calendar/temporal and Geo engine
   boundaries against actual Graphics types; test native adapters, Plot
   v0.6.19 execution, deterministic output and accessible alternatives in
   separate steps. Neither sketch nor chart family implies engine availability.
4. Only after these gates, decide the first admitted catalog and author
   JSON-to-Liquid lowering/recipes separately. No recipe changes in R3A.
