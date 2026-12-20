# Catalogue history (from Swift-Plot)

This index was the README of the Swift-Plot catalogue branch (PR #13, commit `c92ea41`) before the catalogue moved to VizDocs. Paths are unchanged; links are relative to `docs/`.

Catalog-first exploration of Observable Plot as a Swift visualization engine.
This repository currently contains a semantic catalog, not a Swift package or a
rendering runtime. All catalog decisions are draft.

## Start here

- [Catalog design](catalog-design.md): data group → family → specimen; semantic selection and split rules.
- [Taxonomy](../catalog/taxonomy.yaml): 7 primary data-shape groups and 60 proposed chart families.
- [Official Gallery intake](../catalog/sources/plot-gallery.tsv): 221 observed gallery card occurrences, ten sections, provisional family triage.
- [Official Gallery discovery R1](official-gallery-r1.md): all 221 exact target links and per-card decisions; partial notebook-code evidence.
- [R1 review ledger](../catalog/sources/official-gallery-r1.tsv): dispositions, evidence levels, target IDs and rationales.
- [Capabilities and holds](../catalog/sources/official-gallery-features.yaml): cross-cutting features, unresolved candidates and native routing.
- [Extended discovery R2](extended-discovery-r2.md): 603 additional evidence occurrences, including 450 pinned API examples; 26 new specimens.
- [R2 review ledger](../catalog/sources/extended-discovery-r2.tsv): source-specific evidence, overlap links and semantic dispositions.
- [Deep discovery R2B](deep-discovery-r2b.md): 611 linked source targets, all 1,008 evidence occurrences individually classified, 14 new draft specimens; live review partially rate limited.
- [R2B target ledger](../catalog/sources/deep-target-review-r2b.tsv) and [occurrence ledger](../catalog/sources/deep-occurrence-review-r2b.tsv).
- [Deep discovery R2C](deep-discovery-r2c.md): 449 index searches, 611 target reconciliation rows, all 72 prior hold occurrences and 71 adjacent D3 occurrences revisited; 15 additional draft specimens.
- [R2C search attempts](../catalog/sources/deep-search-attempts-r2c.tsv), [target reconciliation](../catalog/sources/deep-target-reconciliation-r2c.tsv) and [semantic closure](../catalog/sources/deep-occurrence-closure-r2c.tsv).
- [Final discovery and taxonomy consolidation R2D](final-discovery-r2d.md): 26 prior holds, 85 observed collection memberships, 28 identifiable nested compositions, 2 new families and 3 additional draft specimens; bounded review, source holds remain.
- [R2D evidence ledger](../catalog/sources/final-discovery-r2d.tsv).
- [R3A qualification entry](qualification-r3a.md): bounded discovery closure, complete family/specimen review overlay and first selected cross-record predicate qualification.
- [R3A.1 structural ontology refinement](structural-ontology-r3a1.md): ten proposed semantic data models, all 143 stable specimen bindings, separate named-role framework candidates.
- [Source registry](../catalog/sources/registry.yaml): staged discovery of all identified source collections.
- [Specimens](../catalog/specimens/): 143 independently authored, schema-governed draft specimens (17 R0 + 68 R1 + 26 R2 + 14 R2B + 15 R2C + 3 R2D).
- [Rhoe-Graphics alignment](rhoe-alignment.md): prior profile evidence and unresolved boundaries.
- [Discovery plan](discovery-plan.md): systematic source review and completion gates.

Each specimen defines semantic intent, admissible normalized data and context,
constraints, parameter JSON Schema, upstream inspiration links and an original
synthetic example. Plot API sketches are illustrative, not Liquid recipes or
runtime-qualified implementations.

## Verify the catalog

In a Python environment with PyYAML and jsonschema:

```sh
python3 -m pip install -r requirements-catalog.txt
python3 tools/validate_catalog.py
python3 tools/validate_qualification_r3a.py
python3 tools/qualify_semantics_r3a.py
python3 tools/validate_ontology_r3a1.py
```

With Node available, the validator additionally syntax-checks the fixed
JavaScript snippets without executing Plot. It does not render them or certify
analytical correctness. See the [discovery plan](discovery-plan.md) for
later stages.

The R3A qualification scripts check the review overlay and selected semantic predicates only, not a full admission engine.

The repository uses Apache-2.0. Upstream notebook titles and links are
bibliographic references; no notebooks, upstream data, chart images or example
programs are vendored as part of this catalog.

### X01 cross-engine gallery discovery

[Separate cross-engine inventory and Rhoe Graphics reconciliation](cross-engine-gallery-x01.md): 501 example observations from seven engines, all source-pinned, with a primary semantic classification or explicit scope disposition. This does not admit any new Plot specimen or Story/Board projection.

### X02 seven role-structured reference contracts

[Bounded role-contract qualification](role-contract-qualification-x02.md):
three unchanged R3A.1 contracts, four additional sidecar candidates, 146 executable cases, 21 direct Gallery family observations and five mechanism-only neighbors. The 143 Plot specimens remain unchanged. Run `python3 tools/validate_role_contracts_x02.py`. No production admission, renderer, source adapter or layout solver is implied.

### X03A engine portfolio checkpoint

[Engine portfolio and realization architecture](engine-portfolio-x03a.md):
all seven Gallery engine packages, Plot, native Temporal Graphics, planned standalone Cartography (D3 Geo + Natural Earth), and explicitly deferred Penrose. Swift-Diagrams and Swift-VectorKit are separate infrastructure. Run `python3 tools/validate_engine_portfolio_x03a.py`.

### X04 unified visualization catalogue

[Unified catalogue powerwave](unified-catalog-x04.md) · [active scope](../catalog/unified-x04/active-engine-scope.yaml) · [three-level taxonomy](../catalog/unified-x04/taxonomy.yaml) · [profile index](../catalog/unified-x04/profiles.tsv).

11 candidate semantic models, 109 family IDs, 267 conceptual semantic profile
placements and 730 source/fixture records (627 curated + 40 committed native
references + 63 source-defined native cases). All six existing package catalogues
were matched path-for-path and blob-for-blob to X01. KaTeX/typesetting and Penrose
are outside active scope; their historical evidence remains unchanged. Cartography
is planned and has no current specimens. Run `python3 tools/validate_unified_x04.py`.
This does not admit any engine or external profile data contract.

### X05 cartography and color graphics extension (historical snapshot)

[Unified X05 extension](unified-catalog-x05.md) · [merged taxonomy](../catalog/unified-x05/taxonomy.yaml) · [merged profile index](../catalog/unified-x05/profiles.tsv) · [active scope](../catalog/unified-x05/active-engine-scope.yaml) · [Color Graphics design](color-graphics-x05.md).

12 semantic models, 117 family IDs and 287 semantic profiles. The 730 X04 source/fixture records remain unchanged; X05 adds a source-pinned crosswalk of 27 Cartography design recipes and 15 illustrative declarations, plus ten Color-native profiles (eight prior Rhoe candidates and two semantic-role extensions). No new rendered specimens, engine binding, catalog resource admission or runtime qualification. X04 remains the frozen evidence census. Run `python3 tools/validate_unified_x05.py` for metadata consistency.

### X06 unified visualization scope baseline (current design catalogue)

[Scope and semantic qualification](unified-catalog-x06.md) · [taxonomy](../catalog/unified-x06/taxonomy.yaml) · [models](../catalog/unified-x06/models.tsv) · [families](../catalog/unified-x06/families.tsv) · [profiles](../catalog/unified-x06/profiles.tsv) · [engine scope](../catalog/unified-x06/active-engine-scope.yaml) · [supplemental specimens](../catalog/unified-x06/supplemental-specimens.tsv).

10 engine scopes, 12 semantic models, 122 distinct family IDs (130 scoped placements), 294 semantic profiles and 13 auxiliary placements. All 730 historical source/fixture records are preserved; 200 supplemental source-defined references track Color R1 and the Temporal parallel branch without claiming rendered admission. Stable qualified selector: model/family/profile. Icons, flags, fonts and other non-visualization asset libraries are out of scope. Run `python3 tools/validate_unified_x06.py` for metadata checks; no new runtime, build or render qualification.

### Typography W1 overlay (additive to X06)

[Overlay](../catalog/typography-w1) · [source lock](../catalog/typography-w1/source-lock.json).

One semantic model (`type-design`), two families and two profiles, `typography.geometry.glyph-anatomy` and `typography.repertoire.glyph-grid`, realized by the `typography-graphics` engine (Swift-Typography-Graphics, language `typography`). The specimens carry the adapter's own data and properties schemas; the exact face (ref, sha256, faceIndex) and scalars are data, document style is not part of the request. The `icons-flags-fonts` exclusion is narrowed to font inventories in the generated engine scope. `tools/build_swift_resources.py` appends the overlay; run `python3 tools/validate_typography_w1.py`. Rendering is tested in Swift, not by the validator.
