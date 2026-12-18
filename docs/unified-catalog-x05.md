# X05 — Cartography and Color Graphics in the unified catalogue

2026-12-16 · **Draft conceptual extension; no new renderer or source artifact admission.** X04 remains a frozen historical census and its validation unchanged. X05 supersedes the active classification read surface; preserve every X04 profile key, artifact count, evidence reference and all role-contract links.

- [Merged taxonomy](../catalog/unified-x05/taxonomy.yaml) · [merged profile index](../catalog/unified-x05/profiles.tsv) · [active scope](../catalog/unified-x05/active-engine-scope.yaml) · [summary](../catalog/unified-x05/summary.json)
- [Cartography recipe crosswalk](../catalog/unified-x05/cartography-recipes.tsv) · [declaration crosswalk](../catalog/unified-x05/cartography-declarations.tsv) · [Color profile inventory](../catalog/unified-x05/color-profiles.tsv) · [Color Graphics design](color-graphics-x05.md)
- [Source lock](../catalog/unified-x05/source-lock.json) · [X04 census](unified-catalog-x04.md)

## Semantic rules

The master remains model → family → semantic profile. A specimen recipe is a particular default combination, not automatically a new family or profile; a declaration is input evidence, not generated artwork. Do not inflate engine-independent counts by counting projections, themes, named countries, airports vs ports or light/dark layouts as separate mathematical relations. 

Cartography remains inside existing Geography → Reference / Geometry Map (map) family. Ten new pure-map profile placements and two already existing placements cover the SC-R2/3 source. All 27 S01–S27 recipes have a primary placement; S28 is explicitly outside. All 15 SC-R3 JSON declaration records have a primary placement, including the code-only point/path example (existing geographic-route-line). E.g. city/airport/port/peak profiles are recipes for existing geographic-point-map; orthographic, Pacific-centered and polar reference views specialize layered-reference-map; hydrography and selected-area silhouette have distinct geographic intent; inset is a related multi-frame geography projection. Statistical regional choropleths, density, magnitude symbols, geographic fields, flows and tessellation retain their existing semantic placements and statistical engine responsibilities. Swift-Cartography is a native Swift architecture candidate using D3 Geo only as differential reference, selected offline 50m/10m build products, not a bundled JS runtime, thematic statistics module or qualified renderer.

Color Graphics introduces twelfth model **color-design** with eight candidate family IDs, ten profiles: eight recovered from Rhoe COL1 plus semantic role board and theme comparison matrix. Color as data is not encoding. A brand chart using explicit Material/Carbon role schema and supplied bindings belongs here, not to an arbitrary Story/Board engine. Color frameworks are inputs, not separate renderer/profile per vendor. No new repo created, no production module binding. See [Color Graphics design](color-graphics-x05.md).

## Counts (evidence categories kept separate)

| Metric | X04 | X05 |
| --- | ---: | ---: |
| Semantic models | 11 | 12 |
| Stable/candidate family IDs | 109 | 117 |
| Semantic model-family placements | 117 | 125 |
| Semantic profile placements | 267 | 287 |
| Total profile placements including auxiliary lanes | 280 | 300 |
| Existing source/fixture records | 730 | 730 |
| Existing concrete source artifacts | 667 | 667 |
| Cartography design recipes | 0 | 27 |
| Cartography illustrative declarations | 0 | 15 |
| Color design profiles | 0 | 10 |
| Newly rendered artifacts | 0 | 0 |

Merged profiles.tsv retains all X04 columns (artifact_count and engines still describe X04 evidence); appended candidate_engines / cartography_recipe_refs / cartography_declaration_refs / color_design_refs expose conceptual evidence without pretending new renders or engine support. New rows have artifact_count=0, no existing engine evidence. X04 source manifest and exact original evidence ledgers remain authoritative and unchanged. X05 source lock pins SC-R3 and Rhoe COL1 documents; Color's synthetic example has no executed parser or renderer. Validate via bounded metadata consistency checks; source, wire, semantics, rendering, rights and engine integration remain distinct gates.
