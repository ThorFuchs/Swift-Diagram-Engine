# X02 — Seven role-structured reference contracts

2026-12-16 · **Bounded candidate qualification; no profile admission.**
Base: X01 (`690d40d63f06ff2eef73fff483e796e4dff992c7`).
[Registry and layout contracts](../catalog/qualification/role-contracts-x02/registry.yaml) ·
[Executable case receipt](../evidence/catalog-x02-role-contracts.json).

## Outcome and authority

The seven reference cases distinguish different sources of semantic structure even when their JSON carrier is a record. The original R3A.1 SWOT, growth/share, and Venn candidate files are referenced byte-for-byte; Cynefin, Wardley, Sequence, and Packet receive four new bounded, independent qualification contracts. They live alongside, not inside, the 143 Plot specimens or the three original ontology candidate files. The ten semantic models, 60 stable chart families, X01 classifications, and Gallery source files remain unchanged.

This is a proposed refinement of the **role-structured** selection boundary, not a new public schema language, a modification of Rhoe Graphics, or a decision to treat every typed Graph, Tree, or Chart as role-structured. The registry names two sidecar role-identity policies (`framework-fixed-axis`, `profile-typed-open`) in addition to the pre-existing fixed and derived region policies. They are candidate distinctions and not published taxonomy values.

The separate sources of authority are:

1. **Role identity**: who or what defines the domain and identities?
2. **Assignment**: who or what assigns each specific payload to its role or extent?
3. **Cardinality**: does the profile fix a role domain, derive it, or allow an open population or caller-declared index domain?
4. **Intrinsic topology and relations**: which relationships survive any lowering?
5. **Geometry and feasibility**: what is semantically hard, what can optimize, and what is merely a viewport/layout limitation?

| Reference | Role identity | Assignment | Variable dimension | Distinguishing semantic invariant |
|---|---|---|---|---|
| SWOT | Framework-fixed four slots | Author assessed | Entries per slot | Same four named perspectives even if empty; not a quantitative quadrant chart. |
| Cynefin | Framework-fixed five domains in this candidate | Author assessed | Situations and authored transitions | Distinct domain ownership and explicit transition endpoints; central confusion not inferred empty. |
| Growth–share | Framework-fixed four strategic slots | Threshold rule over quantitative observations | Observations per cell | Region derives from measured coordinates, comparability declarations and explicit tie policy; preserve both axes. |
| Venn | Membership algebra over caller-declared 2–3 set IDs | Explicit prepared exact counts | Region counts; set domain within qualified bounds | Exactly 3/7 unique nonempty membership subsets, unordered identities. |
| Wardley | Intrinsic visibility/evolution axes; open node identities | Author positions and relations | Nodes, links and optional forward evolution | Preserve both coordinate semantics and directed dependencies, not force layout. |
| Sequence | Profile-typed open participants/events/activations/fragments | Author ordered, recursively scoped | Participants, event and branch lists | Participant references and event precedence; branch activation balance, not arbitrary edge incidence. |
| Packet | Profile-typed open fields in declared bit domain | Author offsets/widths | Frame size, fields, row width | Partition exact frame interval; wrap field segments without changing semantic identity. |

The primary source of growth/share is multivariate observations, followed by a role-structured projection. Venn can be normalized from a set relation, but this wave specifically qualifies prepared counts and a test-only inclusive-to-exact inversion. Wardley contains graph-like dependencies and coordinate observations; Sequence contains ordered events with scoped alternatives; Packet contains interval positions and a role-specific coverage law. Their primary role-structured contract is not established by the visible mark or the JSON carrier alone.

## Source correspondence (not compatibility certification)

X01 source-lock pins 501 examples in seven engines. The registry records 21 direct **family-level** observations and five mechanism-only neighbors (generic quadrant charts). Their path and blob identities are checked against the unchanged X01 ledgers. Original synthetic examples and explicit candidate rules are authored independently:

- **Cynefin (3 Mermaid)**: simple source explicitly lists four domains; advanced/showcase include confusion and transitions. The normalized candidate requires all five, including known-empty arrays. An omitted fifth slot must be rejected or handled by an explicit future source-adapter policy, not silently mapped to empty.
- **Wardley (3 Mermaid)**: source shows anchors, components, two axes, directed dependencies, strategies, evolution, pipeline and annotations. Candidate explicitly declares ordered stage breaks rather than assuming universal numerical locations; one forward evolution per component is a first-profile decision. Pipelines, annotations and reverse/alternative evolution scenarios held.
- **Venn (3 Mermaid)**: evidence includes schematic labeled overlap and a weighted example, but the upstream weight convention is not established as exclusive or inclusive. No exact count conversion is inferred; qualitative region text and proportional geometry are distinct candidate profiles.
- **Sequence (6 Mermaid/PlantUML)**: message/activation/alt/opt/loop structures appear. The bounded profile covers those elements plus notes, supports nested branch lists, and deliberately requires branch-neutral activation state. It does not claim coverage of parallel, critical/option, explicit timing, create/destroy, all notes/DSL constructs or unbalanced branch continuations.
- **Packet (6 Mermaid/PlantUML)**: examples use ranges and widths with different row widths. Our normalized zero-based half-open intervals are an independent candidate convention; conversion from inclusive endpoints or width syntax is future adapter work. Full explicit frame coverage, no overlays or variable field widths in this profile. No decoder or byte-order interpretation.
- **SWOT and growth/share**: original R3A.1 synthetic candidates; no direct Gallery instance. The growth/share mechanism-neighbor links are not BCG evidence. The Rhoe Graphics historical Record-adapter inventory and boundary matrix are already pinned by X01; no change to that repository or its open architectural naming/dispatch decisions.

## Executable qualification

Run:

```sh
python3 tools/validate_role_contracts_x02.py
```

The test-only Python harness verifies the original profile blobs, proposed profiles, evidence linkage, Draft 2020-12 structural contracts, selected semantic predicates, and narrow reference functions. The checked-in JSON receipt is generated from this script.

| Outcome | Cases |
|---|---:|
| Positive normalized inputs | 28 |
| Structural rejection | 17 |
| Schema-valid semantic rejection | 41 |
| Reference transformation/partition witnesses | 13 |
| Reference transformation rejection | 5 |
| Cross-profile structural rejection | 42 |
| **Total** | **146** |

The 42 cross-profile controls test every ordered pair of distinct original example data+context among the seven. They establish those fixtures are not silently admitted as another profile, not that schemas are mathematically disjoint for every possible input, and not that an automatic selector can always infer intended semantics.

Highlighted counterexamples:

- SWOT and Cynefin: fixed role domain with 2,000 payload entries; reject missing role, extra role, or duplicate entry ID across slots. Cynefin allows explicitly authored multi-domain cycles rather than inventing a transition policy.
- Growth/share: classify exactly on both thresholds under both equality choices; four immediately adjacent representable float combinations produce all four strategic cells. Zero share and negative growth are valid. Reject wrong assignments, duplicate raw IDs and nonfinite values. The test witness takes a raw observation list and preserves distinct identity, values and all four explicit slots.
- Venn: full exact domain for both supported set counts, order-insensitive membership keys, and exact-to-inclusive-to-exact round trip. A three-set inclusive lattice with each pairwise intersection <= its marginal set size can still yield a negative exclusive membership region; reject it. Unspecified count convention is a rejection, not a guess. No floating or geometric area calculation.
- Wardley: declared axis meanings and strict increasing stage bounds; equality belongs to the next stage. Reject dangling dependency endpoints, duplicate identities/pairs, nonfinite/out-of-range coordinates and invalid evolution references. Cycles are allowed in this bounded dependency contract; provider must be a component.
- Sequence: self-message, empty ordered event list, empty alternative, balanced nested loop accepted. Reject dangling references, wrong branch count, non-LIFO close, unclosed activation, reuse across alternatives, or closing an inherited activation within a branch. A branch returns to its entry stack, not a linearized trace of all alternatives.
- Packet: one field, 2,000 fields, unsorted input; reject negative offsets, gaps, overlaps, past-end or duplicate field identity. Integer row wrapping at 1, 7, 16, 32, 64 bits per row is verified to reconstruct every exact interval with the same identity and length, irrespective of input order.

## Layout and productization boundary

The registry documents per-profile semantic hard constraints and soft objectives. Slot identity, quantitative coordinates, graph endpoint references, event precedence or bit offsets must never be altered simply to make the view fit. Actual region placement, text measurement, routing, collisions, viewport feasibility, overflow/reflow, and solver state remain separate. The packet row-interval witness is not a physical layout solver. Positive cases with 2,000 entries verify semantic eligibility, not legibility, latency or memory limits.

No renderer was executed. No general source adapter, automatic selector, Liquid recipe, layout optimizer, engine DSL parser, or production profile is implemented/admitted. Story-to-Board is explicitly excluded. No actual renderer-specific Gallery input was accepted by a source adapter. Future qualification should use source-owned data conversion contracts, exact preservation checks, original render fixtures, and separate layout feasibility/negative cases before any admission.

Next proposed step: build a common profile admission envelope (explicit profile ID, version, semantic qualification, hard topology, normalization/realization distinction, render capabilities/failure), then expand the adjacent candidates to typed ER/UML, Railroad/grammar, Kanban and other frameworks using the same structured gates rather than expanding the Plot specimen set indiscriminately.
