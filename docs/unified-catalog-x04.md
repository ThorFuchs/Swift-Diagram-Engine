# X04 — Unified visualization catalogue powerwave

2026-12-16 · **Catalogue reconciliation passed; all profile placements remain candidates.**
Base: X03A `53c5a4fcc02829ba124c7e92831de903a9cd1e17`.

## Read the catalogue

- [Current active engine scope](../catalog/unified-x04/active-engine-scope.yaml)
- [Three-level semantic taxonomy](../catalog/unified-x04/taxonomy.yaml)
- [Level 3 profile index: names, intent, contracts and evidence counts](../catalog/unified-x04/profiles.tsv)
- Per-engine concrete references: [Plot](../catalog/unified-x04/specimens-plot.tsv), [Vega-Lite](../catalog/unified-x04/specimens-vega-lite.tsv), [ECharts](../catalog/unified-x04/specimens-echarts.tsv), [AntV G2](../catalog/unified-x04/specimens-antv-g2.tsv), [Mermaid](../catalog/unified-x04/specimens-mermaid.tsv), [PlantUML](../catalog/unified-x04/specimens-plantuml.tsv), [Graphviz](../catalog/unified-x04/specimens-graphviz.tsv), [Temporal Graphics](../catalog/unified-x04/specimens-temporal-graphics.tsv).
- [Source lock](../catalog/unified-x04/source-lock.json), [summary](../catalog/unified-x04/summary.json), [role contract linkages](../catalog/unified-x04/role-contract-links.yaml), [validation receipt](../evidence/x04/validation.json).

This is an additive **engine-neutral index**. Level 1 is the primary relation and domain authority, not the carrier or renderer. Level 2 is a meaningful visualization family. Level 3 is an independently identifiable conceptual specimen profile. Every concrete source artifact has one primary placement and a unique engine-prefixed ID; engine-specific instances and variants are supporting references, not a fourth semantic level. Source tier, theme, renderer and layout options do not by themselves define new types. Exact input contracts and supported parameters remain profile/version and realization-specific. A shared conceptual name or Plot-neighbor reference is not proof of interchangeable normalized inputs or parameters. No X01 ledger, baseline Plot YAML, X02 contract or X03A historical evidence was changed.

## Source census

Six curated package inventories on their pinned main commits are in one-to-one **path and Git blob equality** with the independently pinned Gallery X01 example inventory. Each package has its README and catalog metadata plus the listed concrete examples. The package and Gallery copies count once. Unindexed package README snippets, tests and unrelated demo code are not counted as catalogue specimens. All 143 Plot schema drafts are carried over, including their existing primary bindings and stable identifiers.

| Engine | Curated specimens | Additional native reference images | Additional declared native fixture cases |
| --- | ---: | ---: | ---: |
| Plot | 143 | 0 | 0 |
| AntV G2 | 90 | 0 | 0 |
| ECharts | 78 | 0 | 0 |
| Vega-Lite | 63 | 0 | 0 |
| Mermaid | 96 | 0 | 0 |
| Graphviz | 45 | 0 | 0 |
| PlantUML | 72 | 0 | 0 |
| Temporal Graphics | 40 | 40 | 63 |
| Cartography | 0 | 0 | 0 |
| **Total** | **627** | **40** | **63** |

667 concrete source artifacts (including draft YAMLs and static designs); 63 generated case definitions, for 730 individually placed records. Neither a draft nor a static target is evidence of runtime support. The Temporal main commit contains all 31 R2 profile definitions and 40 A0 original design SVGs. Working branch `work/tg06-month-facets` at `776d93c6c77e572654cbf246319ef46fb83802c5` (see exact SHA in source lock) was checked separately: A0 and R2 files remain identical. Its 40 committed TG05 reviewed PNG reference IDs match the reference ledger exactly; the single additional PDF represents the German print case, not a separate profile or specimen. TG06 defines 60 named mode/theme combinations and three edge cases through an executable Swift generator. Both observed head CI runs were queued, so no generated TG06 SVGs or test results were claimed as observed. The 103 supplement rows point to their exact committed image or generator blob and existing R2 profile. We did not rerun or visually review those references in X04.

KaTeX / typesetting is removed from the **active** scope: the original 57 X01 source observations stay in historical evidence only. Penrose remains deferred; Story/Board projections remain outside. The standalone Cartography lane (D3 Geo, Natural Earth) is retained as planned, with no established source specimens or pinned dataset edition. Technical linkage and package status are inherited from X03A, not claimed anew.

## Active architecture (supersedes the X03A active-scope picture)

```mermaid
flowchart TB
    A["L1 · Semantic data model"] --> B["L2 · Visualization family"]
    B --> C["L3 · Conceptual specimen profile"]
    C --> Q["Explicit versioned contract and capability qualification"]
    Q --> E["Choose qualified realization"]
    E --> NUM["Quantitative charts"]
    E --> REL["Relational and typed diagrams"]
    E --> SPEC["Specialist engines"]
    NUM --> P["Observable Plot · catalogue candidate"]
    NUM --> VL["Vega-Lite"]
    NUM --> EC["Apache ECharts"]
    NUM --> AV["AntV G2"]
    REL --> M["Mermaid"]
    REL --> U["PlantUML · conditional adapter"]
    REL --> G["Graphviz"]
    SPEC --> T["Temporal Graphics · native candidate"]
    SPEC --> GEO["Cartography · planned: D3 Geo + Natural Earth"]
```

Swift-Diagrams remains a technical router for its linked engines, not the semantic selector; Swift-VectorKit is downstream artwork infrastructure. The picture conveys the intended selection architecture, not proof that the qualified dispatcher or every arrow is implemented. No KaTeX or Penrose in the active set.

## Semantic inventory

| Model | Unique family placements | Conceptual profiles | Concrete records (incl. fixture definitions) |
| --- | ---: | ---: | ---: |
| keyed-measures | 11 | 32 | 77 |
| sample-populations | 14 | 37 | 53 |
| multivariate-observations | 7 | 17 | 47 |
| indexed-series | 19 | 48 | 99 |
| indexed-grids | 7 | 9 | 23 |
| role-structured | 12 | 14 | 42 |
| trees | 8 | 15 | 59 |
| graphs | 14 | 38 | 126 |
| geography | 8 | 15 | 18 |
| fields | 8 | 11 | 17 |
| civil-temporal-structure | 9 | 31 | 143 |
| **Total** | **117** | **267** | **704** |

109 stable family IDs across 117 model-family placements (60 inherited and 49 proposed additions), 267 profile placements. 84 profiles have evidence in more than one engine, including 53 in Plot and another engine; these are semantic neighborhoods, not proven cross-renderer substitutes.

The other 26 examples are fully accounted in three distinct **non-model lanes**: 14 cross-model compositions (child contracts remain separate), six renderer presentation-techniques, and six PlantUML outside-scope document/UI examples. They occupy 13 auxiliary profile placements. A full catalogue census is therefore not a claim that every demo is an independently meaningful data model or chart. Indexed cell-specific views may themselves have typed compound contents, e.g. ECharts' district/season composition matrix; this is distinguished from free panel arrangement.

## New model candidate: civil-temporal-structure

Calendars and clocks can project the domain itself, without any measurement dependent variable or supplied duration series. A month has calendar-derived shape, not an arbitrary number of key-value records. Civil time is not elapsed time. The primary authority is the civil calendar/clock domain and reference context, including week and period rules, time precision, locale and zone as applicable. Existing numeric calendar heatmaps in statistical chart engines retain indexed grid/series semantics if their primary relation is measured values over a domain. A Gantt chart remains an interval-series task schedule, not a civil-calendar view merely because its labels contain dates. The native calendar-schedule family has a civil anchoring contract, not optimization or allocation. Themes and structure/highlight/annotation/content modes belong to the same appropriate R2 profile. The previous ten models remain byte-for-byte unchanged in R3A.1 and semantically unchanged in this overlay.

## Qualification decisions and limitations

- Existing family IDs are reused for matching relations; new families make typed architectural diagrams, workflows, state machines, UML, ER, sequence, packet, Venn, Cynefin, Wardley, Kanban, planar regions, gauges, interval estimates and other genuine visualization distinctions discoverable. Venn and the inherited set-intersection family represent related membership algebra but materially different geometric/layout contracts; X02's exact count contract is narrower still.
- Shape and identity are not inferred from syntax: C4 container/deployment/context each retain their own profile within Architecture, generic quadrant scatter is not a named framework, and prepared boxplot summaries are not raw sample arrays.
- Three individually recorded reclassifications refine X01: the AntV Cartesian ferry route is a planar path rather than paired-state displacement; two area-dominant faceted series are attached to Area rather than a generic Line family. These are explicit provisional decisions, not edits to X01 evidence.
- X02 bounded predicates remain applicable only to their normalized reference contracts. Direct conceptual Gallery linkage is provided for Venn, Cynefin, Wardley, Sequence and Packet. SWOT and growth-share are qualified reference candidates without direct source artifacts; no invented engine specimens or counts. Story/Board, free-form prose and typesetting are not merged into this taxonomy.
- All profile selection, exact external input data/parameter schemas, adapters, Liquid recipes, rendering constraints, optimization and cross-engine interchangeability require subsequent qualification. No source programs or example data are copied in X04, no upstream or engine repository is modified, and no new renderer is executed or admitted.

Run:

```sh
python3 tools/validate_unified_x04.py
```

The check enforces primary placement bijection, no excluded engine leakage, exact Plot path/blob and semantic preservation, all source-pinned package/Gallery example matches, complete temporal Atlas/native fixture census, all profile and family references, X02 boundary links and counts. It validates metadata relationships—not visual results, semantic correctness for all possible data, or GitHub source availability at a later date. Re-pin source trees for a new census.
