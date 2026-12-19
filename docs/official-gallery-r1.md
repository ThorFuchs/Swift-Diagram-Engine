# CATALOG-R1 — Official Gallery discovery

Date: 2026-12-15. Baseline: CATALOG-R0, commit
`55d9c72fc22db293deba0a044ffa85a02def6a75`.

## Result and provenance

The semantic draft covers each of the 221 card occurrences (220 distinct
notebook targets) in the ten sections of the [official Plot Gallery](https://observablehq.com/@observablehq/plot-gallery).
The live gallery's 221 preview anchors were enumerated in order, and their
actual href attributes captured. The R0 title ledger is retained unchanged.
PG-005 and PG-205 point to the same notebook.

The discovery ledger ([official-gallery-r1.tsv](../catalog/sources/official-gallery-r1.tsv))
is the authoritative R1 mapping of occurrence, original title, exact notebook
target, evidence level, disposition, target specimen/feature/hold and the
individual rationale. Every row has an explicit draft decision. It does **not**
assert that all 220 notebooks have been read.

Notebook navigation and visible original code inspection was attempted for
PG-001–085. Observable began returning HTTP 429; access attempts ceased.
32 unique targets yielded observable Plot API symbols and option names
(33 Gallery occurrences including the duplicate). The remaining 188 unique
targets have exact Gallery links but no retained code-level evidence.
A visible code-symbol observation is not a full notebook review: it does not
verify all cells, data files, licensing, imports, chart output or behavior.
Source extraction stores only factual API names, option keys and cell counts,
not upstream code or notebook data.

All mappings are **draft**. A notebook-level pass remains an open gate. The
semantic rationale and original specimens are hypotheses based on Gallery
metadata, visible code evidence where available, and the public Plot grammar.
In particular, domain examples and held entries must not be interpreted as
confirmed exact reproductions. The independent JS sketches are deliberately
not notebook reproductions and have not been executed against Plot.

## Classification decisions

The seven original primary data-shape groups and 41 proposed families remain.
New specifications are independently selectable if the semantic intent,
required normalized roles, constraints, or mathematical interpretation change.

- Horizontal absolute and proportion stacks share a future recipe group but
  separate selector identities. A percentage normalization changes the
  denominator and recommendation conditions.
- Ordinal period columns and true temporal interval columns differ in whether
  elapsed time is encoded as width/spacing.
- Signed differences, paired endpoint slopes, bands, gap policies, indexed
  series, and connected scatter trajectories each have their own contracts.
- Counts, density, cumulative fraction and variable-width mass are not
  interchangeable histogram heights.
- Circle area, symbol identity, nominal hue and a centered diverging hue
  are different meanings. Color styling alone is a feature.
- Tree and graph inputs remain structurally distinct. Prepared layouts are
  explicit boundary adapters, not hidden layout or graph inference.
- Projected screen-space density and real geographic density are distinct.
  No GeoPath, physical vector rotation, spherical Voronoi, or GeoTIFF
  compatibility is claimed; the native Geo engine retains its authority.
- Civil calendar arithmetic and recurrence belong to the native calendar
  engine; Plot can consume already prepared temporal coordinates.
- Faceting, axis styling, gradients, labels, crosshairs, and tips remain
  separate capabilities, not hundreds of duplicated specimens.

## Product boundaries and next gate

The catalog still does not include every imaginable chart family. In
particular, the composition family (pie/donut) and other unrepresented
families are not to be imputed from this Gallery. Other official example
pages remain for later independent discovery.

A held entry has no productized specimen yet, because a specific
semantic/geometry/derivation question is unresolved. Features are registered
as capabilities, not implementation claims. Native routing is a proposed
handoff to the already planned independent calendar/geo engines.

JSON Schemas constrain normalized roles and closed objects; cross-record
relationships and estimator validity remain prose constraints pending
executable validators. Original JS examples demonstrate one fixed
configuration, not a fully generic JSON-to-Liquid transform. In some cases,
notably ridgelines, graph layout, projected vectors/density, and geometry
adapters, the sketch sketches only the narrow supported carrier; exact
visualization semantics and API compatibility are a later qualification
gate. Style and transformation parameters remain proposals.

Run `python3 tools/validate_catalog.py` for the structural and syntax receipt.
No rendered appearance, runtime behavior, Swift binding or Liquid recipe
has been qualified or introduced.
