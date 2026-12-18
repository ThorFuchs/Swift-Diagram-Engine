# X01 – Cross-engine gallery discovery (2026-12-15)

**Status: discovery/classification draft, not profile admission or render qualification.** This is an adjacent inventory, not an expansion of the 143 Plot specimens. Neither source repository is changed. No source example code or dataset is copied into this catalogue.

## Frozen source and complete accounting

The public Swift-Diagram-Gallery `main` contains only the initial repository files. Its example catalogue at [492d37fb](https://github.com/ThorFuchs/Swift-Diagram-Gallery/tree/492d37fb0cdd5763367a3e7177ce067f3cfba3b5/Sources/DiagramGallery/Resources/Examples) and the other development head `716a38f6874f6ae996769f6bb5348d7cfce789a9` have identical example subtree entries and blob identities: 515 files, of which 14 are catalogue/source metadata and 501 are examples. All seven catalogues, all 501 manifest-referenced source files, and their Git content identities were checked. Each inventory row has its source-relative path, blob SHA, tier, gallery family, proposed classification, manifest observation and a mechanically extracted source signature. The full source revision and manifest hashes are in [source-lock.json](../catalog/external/diagram-gallery/source-lock.json). The manifests describe intended content; signatures corroborate source structure, not rendered fidelity. The classification is a reviewable semantic first pass, not an exact-source-schema specification.

| Engine | Gallery types | Examples |
|---|---:|---:|
| AntV G2 | 30 | 90 |
| ECharts | 26 | 78 |
| Graphviz | 15 | 45 |
| KaTeX | 19 | 57 |
| Mermaid | 32 | 96 |
| PlantUML | 24 | 72 |
| Vega-Lite | 21 | 63 |
| **Total** | **167** | **501** |

All types have simple, advanced, and showcase entries; tier is not a new semantic type by itself. The 167 are engine catalogue sections, not distinct engine-independent types. The first-pass mapping uses candidate profile labels at mixed family/specimen granularity; no canonical family count follows.

| Primary model / sidecar disposition | Examples |
|---|---:|
| Keyed measures | 52 |
| Sample populations | 23 |
| Multivariate observations | 35 |
| Indexed series and intervals | 64 |
| Indexed grids | 18 |
| Role-structured | 40 |
| Trees | 53 |
| Graphs | 125 |
| Geography | 3 |
| Fields/geometric domain | 8 |
| Cross-model composition | 14 |
| Presentation technique | 7 |
| Outside scope | 59 |
| **Total** | **501** |

421 examples have primary bindings to the existing ten proposed models. The other 80 are accounted for separately; composition is a cross-cutting mechanism, not a new source model, and does not imply Story. 166 rows point to 54 same-model Plot profile neighbors by candidate label, **not** to exact equivalent schemas. They are semantic starting points for later profile comparison, not recipe interoperability claims. The 59 out-of-scope examples include 53 mathematical typesetting examples and six PlantUML wireframe/rich-document examples. KaTeX's three commutative diagrams are graph evidence; one purely typeset process chain is presentation evidence, not proof of a high-level semantic process renderer.

## Rhoe Graphics reconciliation

Frozen [Rhoe-Graphics main b2240e2e](https://github.com/ThorFuchs/Rhoe-Graphics/tree/b2240e2ec10d810aa9935a8ae4da8353ab9e0e61):

- [Record adapters](https://github.com/ThorFuchs/Rhoe-Graphics/blob/b2240e2ec10d810aa9935a8ae4da8353ab9e0e61/clusters/visualizations/record-adapters/discovery.md) records the historical "Schema-driven View" peer classification (SRC-0007/SRC-0097), and later schema-specific Record-to-View adapter terminology (SRC-0098:200–216, REL-0103 proposed). Public taxonomy/dispatch remain Q-0049/Q-0094/Q-0095, and implementation evidence is not implied.
- [Profile inventory](https://github.com/ThorFuchs/Rhoe-Graphics/blob/b2240e2ec10d810aa9935a8ae4da8353ab9e0e61/clusters/visualizations/record-adapters/profile-inventory.tsv) explicitly names Sequence, Venn, Railroad, Packet, Hypergraph, NaryGraph, SecurityMatrix, StoryMap, and historical Ansoff, SWOT, Porter, OperatingModel, ValueChain.
- [Boundary matrix](https://github.com/ThorFuchs/Rhoe-Graphics/blob/b2240e2ec10d810aa9935a8ae4da8353ab9e0e61/clusters/visualizations/record-adapters/boundary-matrix.tsv) distinguishes Ansoff's fixed framework from quantitative BCG, and domain-schema identity from the chosen Table/Diagram/Board implementation.
- [Board discovery](https://github.com/ThorFuchs/Rhoe-Graphics/blob/b2240e2ec10d810aa9935a8ae4da8353ab9e0e61/clusters/visualizations/board/discovery.md): DEC-0009 accepts Story as the semantic source; DEC-0015 selects local View. The historical solver work distinguishes hard versus preferred constraints and infeasible versus indeterminate versus execution failure. X01 adopts the user's explicit scope boundary: **Story-to-Board narrative projection is excluded.** A title, annotations, swimlanes, or a dashboard are not sufficient evidence for Story. A specialist chart can later be a child of a Board without becoming Board.

## Domain-specific role contracts: evidence and interpretation

A Record is a carrier, not the primary model. Every profile may have a schema; only some profiles have semantically constitutive domain roles. Use distinct dimensions: (1) primary semantic relation, (2) authority for role identities, (3) payload cardinality and assignment authority, (4) semantic layout constraints, (5) rendering/layout policy. A graph may be typed without becoming a fixed framework. A fixed-size coordinate system is not a fixed domain ontology.

| Gallery family | Evidence | X01 interpretation |
|---|---:|---|
| Cynefin (Mermaid) | 3 | Fixed domain identities (clear, complicated, complex, chaotic, confusion); lists and transitions variable. Simple example omits confusion: require explicit empty or an explicit source-adapter omission policy before normalizing. |
| Wardley (Mermaid) | 3 | Anchors/components, dependency links, semantic visibility/evolution axes, optional strategies/evolution/pipeline. Fixed axis semantics, not fixed count of components or fixed SWOT-like slots. |
| Venn (Mermaid) | 3 | Set identity and intersections, including weighted example. Keep region algebra and exact versus inclusive overlap representation explicit; no inference that weighted rendering is area-proportional or fully feasible. |
| Sequence (Mermaid, PlantUML) | 6 | Ordered interactions among caller-defined participants; messages, fragments and activation spans are semantic, not interchangeable with arbitrary Graph incidence. |
| Packet (Mermaid, PlantUML) | 6 | Field offsets/widths, order, row wrapping; variable fields, typed role contract. |
| Railroad/EBNF (Mermaid, PlantUML) | 6 | Grammar-expression structure, sequence, alternatives and optional/repeated components. |
| Regular expression (PlantUML) | 3 | Related grammar-expression projection; separate syntax/semantic profile candidate. |
| Kanban (Mermaid) | 3 | Caller-declared ordered workflow columns and cards; profile defines role types, not universal status names. Different from executive Story Board. |
| Journey (Mermaid) | 3 | Ordered sections/steps, score and actors, not an unrestricted Story. |
| Event modeling (Mermaid) | 3 | UI, command, event, read model, automation roles and ordered trace links. |
| Consistent-hashing ring (Graphviz) | 1 | Candidate specialised role contract for keys and ring positions; fixture is schematic evidence, not proof of an executable hashing algorithm. |
| **Total** | **40** | Separate role-structured observation count. |

In sidecar TSV, `framework-fixed` names intrinsic domain slots; `framework-fixed-axis` is a proposed finer distinction for intrinsic axes, not a change to the R3A.1 ontology; `rule-derived` refers to algebraically derived regions; `profile-typed-open` means fixed typed role vocabulary but caller-provided identities/multiplicities. `typed-relations` is an orthogonal qualifier for 100 additional Graph/Tree/Series observations; it does not migrate those sources into role-structured. `declared-domain` denotes caller-declared index domain. These sidecar values are draft review metadata, not admitted policy IDs.

### Consulting boundary examples

- **SWOT:** four intrinsic named semantic roles, variable list payload per role. No direct Gallery example. R3A.1 candidate remains separate.
- **Ansoff:** fixed market/product strategic role contract. No direct Gallery example. Rhoe precedent, candidate only.
- **BCG:** semantic axes market share/growth and derived assignments into four named strategy roles. Three Mermaid quadrant examples, one AntV scatter and one Vega-Lite point example provide generic quadrant mechanisms; none is a BCG matrix. Keep quantified BCG and schema-bound qualitative SWOT distinct.
- **Ishikawa:** three direct Mermaid fixtures; root effect and dependent cause hierarchy, variable categories; typed Tree, not fixed semantic domains merely because fishbone geometry is fixed. A six-M-specific profile could add fixed domain identities later.
- **Porter's Five Forces, Value Chain, Operating Model:** historical Rhoe candidates, no exact named instance established in Gallery. C4/architecture/ArchiMate, block and Wardley map fixtures are nearby techniques, not evidence of those exact domain schemas.
- **Security Matrix, Hypergraph, NaryGraph, StoryMap:** historical candidates; no direct exact fixture established. Do not equate any cell matrix, multi-edge graph, Kanban or title containing "story" with them.
- Other semantic families newly suggested by external observations include bounded value gauge, chord flow, radial hierarchy, Gantt, timing trace, control flow, network topology, UML classes, ER and architecture. The corresponding data contracts still require qualification.

## Semi-deterministic layout

For a future role-qualified profile contract, explicitly separate:

1. **Input schema and qualification:** closed/declared role domain, per-role payload and multiplicity, reference integrity, assignment (authored or derived), explicit emptiness.
2. **Intrinsic topology:** e.g. SWOT quadrant→role bijection, Venn membership regions, Wardley axis semantics, Sequence participant and event order.
3. **Hard layout constraints:** role-region ownership, non-overlap where required, containment, preserved causal/order/axis semantics, min size policy.
4. **Soft objectives:** space balance, label wrapping, stable ordering, preferred placement, edge routing/crossings, aesthetics. Choices constrained by semantic invariants.
5. **Available bounds and failure:** insufficient viewport is not semantic invalidity. Explicitly distinguish successful layout, overflow/reflow policy, infeasibility, bounded/indeterminate solve, execution error. This is a proposed profile decomposition, not an implementation or adoption of Board solver.

The same carrier can warrant different diagrams; the same renderer mechanism can realize several domain types. A generic quadrant renderer can be a lower-level target for SWOT, BCG, or effort/value without conflating their inputs. Domain role identity must not disappear during lowering. Story is a separate narrative semantic source; a dashboard or fixed structured framework does not become Story merely because it has text.

## Qualification limits

All file paths/blobs reconcile with the frozen source, and all 501 manifest rows have one disposition. Per-example classifier judgment and candidate profile granularity remain draft and reviewable. The source signature is not static extraction of an entire semantic schema. There was no renderer execution, visual validation, parser conformance, automatic engine support claim, or request to build Liquid recipes. No example source code or original dataset is imported. The separate Plot catalogue and R3A.1 ontology remain intact.
