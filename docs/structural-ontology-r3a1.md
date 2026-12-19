# CATALOG-R3A.1 — structural ontology refinement

Baseline: `09b242f0cd2c0f964414573f1f799cdef3adb534` (R3A).
Decision: proposed Level 1 semantic model index with stable legacy registry
custody; not a migration or production admission. This is a staged alternative
to the old one-group-per-family indexing rule, not a new Rhoe Core type union.

## Structural carrier vs semantic model vs contract

A carrier tells us how values are represented or accessed, not the relationship
they express. The same N×2 numeric array can be a set of paired observations, a
response on an independent domain, or prepared cell records when explicit axis
roles are known. A rank-two labeled correlation matrix has meaningful axes,
unlike a two-column observation table. A list of rows does not determine a
Chart, and a rank-1 tensor does not necessarily mean a time/ordered series.

Separate these concerns:

1. **Structural carrier**: typed value, list, tuple, record, tensor, tree, graph,
   geographic geometry, function/sampling contract. Candidate adapters must
   explicitly bind roles; no implicit flattening, coercion or inference.
2. **Semantic data model** (new Level 1): the primary relationship and domain
   authority of the specimen.
3. **Chart family** (Level 2): stable visual-relation family; the same family
   may be indexed under more than one model when its concrete specimens differ.
4. **Specimen / profile** (Level 3): explicit data roles, cardinality, analytical
   contract, selection intent and adapter/engine boundaries.
5. **Normalized input and realization**: every historical specimen currently
   accepts List<Record>; that is a wire schema, not its underlying data model.
   A future framework profile can instead have a closed role-keyed record.
   Layout/presentation geometry, recipe and runtime remain separate.

Every existing specimen is bound to exactly one candidate primary model. The
original 109 specimens in records/ordered-series/tensors are individually
reviewed, plus the 34 in other groups to check collisions. All 143 are retained
byte-for-byte, as are all 60 family definitions and IDs and existing file paths.
The family index stores 68 model/family placements for 60 stable family IDs;
seven families span multiple models. No extra chart family IDs are created.

## Results

| Model | Previously 109 | All 143 |
|---|---:|---:|
| Values & Keyed Measures | 25 | 25 |
| Samples & Distributions | 30 | 30 |
| Paired & Multivariate Observations | 12 | 13 |
| Indexed Series & Intervals | 35 | 35 |
| Indexed Matrices & Grids | 5 | 5 |
| Semantic Records & Role-Structured Relations | 2 | 2 |
| Trees & Hierarchy | — | 6 |
| Graphs & Relational Networks | — | 4 |
| Places & Geography | — | 15 |
| Fields, Functions & Geometric Domains | — | 8 |
| Total | 109 | 143 |

Examples that required specimen-specific rather than family-level assignment:

- `bar`: ordinal-period-column has a meaningful period domain; the
  category bar includes arbitrary keys, even if sorted for display.
- `dot`: raw grouped strip observations are sample populations, while
  category dot/interval estimates are keyed measures.
- `scatter`: raw paired observations vs ordinal bubble matrix with two
  explicit cell axes vs rectangular-binned bubble as a prepared joint
  distribution. All three can use similar marks. Hexbin also expresses sample
  concentration; direction-bearing rose counts a cyclic distribution, whereas
  the directional profile describes an ordered response.
- `tensor-heatmap`: correlation matrix is a grid of pairwise dimensions,
  while diverging-value-stripes is a series encoded as color.
- `model-diagnostic`: prepared empirical/theoretical density is statistical
  distribution; ROC is an ordered threshold operating path.
- `unit`: waffle/isotype are keyed quantities; stacked observation dots
  express sample multiplicity. A waffle lattice is not a source matrix.
- `paired-displacement-arrows`: rebind from graphs to paired/multivariate
  observations because two matched states are not arbitrary graph incidence.
  Existing graph family, specimen ID and path remain unchanged during this wave.
- `upset-intersections`: rule-derived membership combinations, not a generic
  keyed bar or matrix; set names and count are data-defined. Existing UpSet
  draft does not require the complete powerset.
- `prepared-parallel-sets`: caller-declared ordered stages, category membership
  and complete weighted paths. Stage/path relationship is constitutive; no
  fixed domain-specific business perspectives.

The classification is a proposed semantic index and does not replace the
legacy `taxonomy.yaml` or alter historical source counts. In R3B, review
whether multiply indexed families should stay shared across models or be split
with stable compatibility aliases. Do not select solely on visual mark or
structural carrier.

## Genuine schema-/record-driven profiles

**Domain cardinality and payload cardinality are independent.** A generic
bar takes a variable category domain; 2 and 2000 category keys both satisfy
the same contract, subject to declared specimen minimum and numeric/identity
constraints. Label legibility, collision, performance and output budgets
remain separate. A SWOT profile has exactly four specific perspectives. Each
of those is a required record slot, but its list of items can be empty, one
item or thousands. Missing role and known empty role are different values.

Examples of distinct domain authority:

| Profile | Domain role identities | Assignment / payload |
|---|---|---|
| Generic bar | Input-defined category identities | One comparable value per category |
| Ternary | Three caller-named components | Three constrained shares per observation |
| SWOT | Exactly strengths, weaknesses, opportunities, threats | Author-classified list per role, length 0..n |
| Growth/share | Exactly four named strategic regions | Rule-derived from paired measures and explicit threshold policy; 0..n items per region |
| Venn | Regions derived from the declared set membership algebra | Exact count per region; two or three supported sets in this candidate |
| UpSet | Exact combinations of caller-declared sets | Variable selected/observed combinations, completeness declared separately |
| Parallel Sets | Caller-declared stage identities and path roles | Variable weighted memberships with stage coverage |

Role identity authority and assignment authority are independent. Growth/share
has fixed named regions, but assignments follow two declared thresholds. Its
source projection is multivariate observations, its realized framework has
exact role identities. A generic quadrant scatter with two reference lines
has no guaranteed business framework meanings; a 2×2 heatmap may have
caller-selected row/column labels. Neither becomes SWOT or growth/share merely
because its geometry is four cells. Fixed field arity (OHLC, x/y, exactly
three simplex values) does not impose a named domain framework.

A future arbitrary framework requires a caller-owned role schema and explicit
placement/relationship constraints. It must not be inferred from just a
record's fields. The new class does not make all structured form/record content
into general Charts; Diagram/document-layout engines may own the realization.

### Three independent contract candidates (not additions to 143 Plot drafts)

- [SWOT Matrix](../catalog/ontology/profile-candidates/swot-matrix.yaml):
  closed four-key record containing lists of identified text entries. The
  selected orientation is an illustrative independent layout mapping; labels,
  content and localization are separate from role IDs. No content inference.
- [Growth–Share Portfolio Matrix](../catalog/ontology/profile-candidates/growth-share-matrix.yaml):
  fixed region IDs, explicit relative-share ratio and growth fraction/period,
  threshold and equality policy. Candidate accepts a normalized record of
  portfolios bucketed by role and independently checks assignments. It does
  not implement raw-source classification adapter or strategic recommendation.
  Conceptual reference: https://www.bcg.com/about/overview/our-history/growth-share-matrix.
- [Venn Exact Membership Regions](../catalog/ontology/profile-candidates/venn-membership-regions.yaml):
  schematic, labeled exclusive counts; exactly 3 regions for 2 sets or 7 for
  3 sets (union only). No missing region is silently zero; membership order
  is irrelevant and duplicate combinations invalid. No area-proportional
  geometry guarantee, no arbitrary numerical circle realization.

All examples use independent synthetic data and schema fragments. These
candidates are not proof of Plot-native support. No recipe, SVG/layout,
Swift adapter or rendering implementation has been authored.

## Verification and further qualification

`tools/validate_ontology_r3a1.py` checks the 143 exact legacy bindings, raw
normalized schema required roles, all 60 family IDs and 68 placements, original
109/42 scope, candidate schemas, role identities and example constraints.
Positive and negative cases include:
- Bar with 2 and 2000 data-defined category keys using existing JSON Schema and
  selected R3A cross-record predicate.
- Valid four-slot SWOT with 0, 1, 1000 and 2000 payload entries; missing or
  extra slots (including 3/7 slots) fail schema; known empty differs from null.
- Growth/share region identity, negative share rejection, threshold-equality
  branches, incorrect assignment and duplicate portfolio identity.
- Venn combination completeness (3/7), permutation of membership order,
  unknown/duplicate memberships, unsupported set count and negative count.

See [receipt](../evidence/catalog-r3a1-ontology.json). These are isolated
prototype checks. They do not prove truth of the assessed content, upstream
measurement or membership provenance, semantic suitability of all 143
specimens, layout realizability or practical display at large cardinality.
The classification is deliberately proposed, stable legacy IDs are preserved,
and full role/constraint and adapter qualification still belongs to R3B.
