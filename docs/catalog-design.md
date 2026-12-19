# Catalog architecture — CATALOG-R0

Status: draft, 2026-12-15. Catalog-first; no runtime, Liquid recipe, renderer,
automatic chart selector or new Rhoe Core type is admitted in R0.

## Three semantic levels

1. **Data group**: the primary semantic shape of the source and what that shape
   can express. The source carrier is not inferred from visual appearance.
2. **Chart family**: the generic visual relationship (e.g. Bar, Scatter, Line).
   The family specifies its visual purpose, encoded relationships and qualifying
   constraints independently of any library.
3. **Specimen**: an independently named, selectable semantic chart profile with a
   precise normalization boundary, example and parameter contract. Specimens
   can share a future recipe group without having the same semantic identity.

A specimen belongs to exactly one family and a family to one primary group.
This taxonomy is an editorial and dispatch index, not a closed type algebra.
Alternative semantic carriers and explicit preparations may be admitted in
future revisions. For example, a heatmap of categorical records has a different
source contract from a Tensor heatmap; a sampled field can originate in a
Tensor but its interpretation and sampling provenance are explicit.

All levels carry descriptions of what is being communicated, not merely the
marks used by a particular engine. Future automatic chart selection should
first check source eligibility, semantic purpose and mandatory constraints;
then rank matching specimens by advantages and contraindications. It must not
select on gallery labels, silent heuristics or implementation availability alone.
Availability and runtime qualification are separately recorded.

## Family, specimen, parameter, feature

| Decision | Create or retain |
| --- | --- |
| New primary visual relationship or incompatible fundamental semantics | Family |
| New analytical question, meaning of encoding or materially different data/qualification contract | Separate specimen, even if a common recipe can realize it |
| Same analytical meaning and data contract with merely visual choices | Parameter |
| Orthogonal annotation, axis, legend, facet, interaction or theme | Cross-cutting feature |
| Domain-specific example, brand, or arbitrary data story | Source fixture, not automatically a new specimen |

A variant must justify its identity. The split is not determined by the
number of JavaScript functions. Preserve a reason for a split or merge in later
admission review.

### Decision examples (draft)

- Horizontal Ranked Bar and Vertical Category Column have different intended
  reading and ordering defaults. They therefore have independent specimen IDs,
  with the shared `bar.single` recipe candidate. Orientation alone is not
  automatically a new specimen.
- Absolute Stacked Column and 100% Stacked Column differ in encoded quantity:
  absolute additive components versus conditional share. Distinct specimens,
  common `bar.stacked` recipe candidate.
- Diverging Bar encodes sign relative to a meaningful zero, and requires signed
  deviations. It is not simply a differently colored positive bar.
- Raw Sample Histogram versus Prepared Frequency Histogram have materially
  different qualification and data derivation boundaries.
- Scatterplot versus Proportional Area Bubble have distinct semantic channels
  and data constraints; size and color palette are not equivalent.
- A color scheme, marker visibility, margins, a tooltip or label rotation is
  normally a parameter or cross-cutting feature; avoid catalog explosion.
- Grouped multi-series line and a single line can share a rendering primitive
  while their series identity and constraints give them distinct specimens.
- Pie/Donut is retained as a semantic family candidate, independently of whether
  Plot supports it adequately. No implementation availability is claimed.

## Data shape and normalized wire contract

Each specimen has an `input.sourceShape`, `input.dataSchema` and
`input.contextSchema`. The latter two are JSON Schema Draft 2020-12 fragments
for canonical role-named JSON input after a future explicit adapter. The
semantic shape is not the storage format: e.g., a Rhoe Dictionary can later
map to canonical records using an explicit adapter with key/order provenance.
The current specimen schemas accept the concrete normalized data structures
only. They are intentionally strict about required roles and unknown properties.
Never silently coerce numeric strings, dates, units, keys, ranks or identities.

Structural JSON Schema validates shape, field presence and simple domains.
Cross-row uniqueness, order/monotonicity, unit compatibility, relationships,
geometry and missingness policies are additional semantic obligations
documented in `input.constraints`; they are not claimed to be executable yet.
A specimen also states a derivation boundary. If grouping, binning, fitting,
normalizing, stacking or sampling is needed, it must be explicit and qualified
in a later wave. A demonstration of a Plot mark or transform is not admission
of a hidden data preparation rule.

`parameters.schema` contains proposed semantic or presentation controls
at specimen granularity. JSON Schema defaults are annotations, not executed
default insertion. Controls that change the meaning of the visual encoding
belong to a new specimen, not an unrestricted enum.

## Authoring and provenance

IDs are stable kebab-case; family IDs global within this draft catalog. Specimen
files are stored at `catalog/specimens/<group>/<family>/<specimen-id>.yaml`.
R0 uses schema version 0.1.0, English machine-readable IDs and English
semantic descriptions for eventual API and internationalization.

Upstream examples are references. Keep their source title, locator and reading
status. Use independently invented fixtures and original fixed Plot
invocations. Do not copy upstream notebook source, datasets, images or custom
code. Clearly separate library version, example syntax validity, runtime
execution and visual acceptance. No arbitrary user-supplied JavaScript is
needed. Future recipes should consume schema-validated data as data, and only
project-owned code should define executable Plot operations.

## Future layers (not part of R0)

- semantic contract and exact data adapters (Swift-JSON / Content Collections)
- trusted Swift-Liquid recipe materialization
- deterministic local Plot runtime and SVG output
- visualization/result host contract and VectorKit integration
- evidence-based automatic selection with ranked purpose/shape matching

No transformation implementation, executable Liquid, runtime bundling,
Swift source, or export behavior is introduced in this phase.

An optional specimen `inspiration.notebookUrl` is a separately located
illustrative notebook with a matching example or chart family; it may be a
community fork. It is not necessarily the exact target of the corresponding
gallery card. Exact target verification is tracked at the intake-occurrence
level in the next wave. Official API documentation links contain additional
rendered examples.
