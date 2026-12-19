# CATALOG-R2B — deep discovery

Snapshot 2026-12-15. Baseline R2 commit
`e14ebfe2e19cfcd97899b99975a0576a7d55a6c1`. Scope is draft catalog discovery
only. R1/R2 source ledgers, pinned documentation manifest, original specimens
and qualification receipts are immutable. R2B creates additive evidence and
decision overlays, without rewriting historical claims.

## Evidence sweep

Every one of 559 exact normalized prior target URLs (including source registry
pages) was individually requested through the public web index. 446 yielded
dynamic notebook shells; 44 yielded indexed pages with no detected Plot/D3
call; 67 yielded indexed Plot or D3 code excerpts; two were inaccessible.
An excerpt is not full notebook review. 450 documentation example blocks
remain pinned evidence independent of whether the linked notebook could be
opened. Every prior 221+603 occurrence has an individual overlay decision.

### Live notebook sweep

The originally frozen official Gallery's 221 ordered links were recovered
from the live accessible frame. Exact URL sequence FNV-1a checksum 43659e64
matches the frozen R1 URL order. Of 140 live navigation attempts, 112 exposed
Plot API call symbols (one observed redirect), two exposed no code with
redirects, and 26 failed. A browser navigation report identified HTTP 429; the
remaining 81 were not attempted in the browser in this wave. The 112 rows are
evidence of visible code cells, not execution or revision qualification.
The earlier web-index sweep covers all 221 links regardless of browser state.

The [Jo Wood 2026 collection](https://observablehq.com/@jwolondon/-/collection/plot-gallery-2026)
contains exactly six linked notebooks in its observed live listing. Their
visible code editor cells were individually classified:

| Notebook | Cells | Plot calls or imported Q-Q helper |
|---|---:|---:|
| Scatter and Strip | 19 | 19 |
| Bar | 20 | 19 |
| Line | 16 | 13 |
| Area | 14 | 10 |
| Distribution | 26 | 16 |
| Radial | 17 | 11 |
| Total | 112 | 88 |

24 support cells are not counted as Plot examples. A cell can contain multiple
marks, compositions or helper calls, and hidden cells or dynamically changing
outputs may exist. Cells and headings are not interchangeable with distinct
charts; no exhaustive notebook source/revision claim is made.

Two Fil collections were recovered in their live listing order:
[Fil’s plots](https://observablehq.com/@fil/-/collection/plot-examples) (32)
and [Plot](https://observablehq.com/@fil/-/collection/plot) (40).
72 membership occurrences represent 58 exact target URLs. Each target was
individually opened in the browser; 56 exposed visible code editors and
45 exposed Plot API call symbols. Two yielded headings without visible code.
Membership occurrences and shared URLs remain distinct. Code evidence is
attached to the target, not double counted as separate technical evidence.

## Source and decision artifacts

- [Deep target review](../catalog/sources/deep-target-review-r2b.tsv):
  611 exact URL rows (559 previously registered, 51 newly encountered Fil
  targets, one Jo Wood collection). Includes web-index state, live status,
  prior references, inherited source evidence, and occurrence links.
- [Deep occurrence review](../catalog/sources/deep-occurrence-review-r2b.tsv):
  1,008 rows, 824 carried-forward individually classified R1/R2 occurrences
  and 184 new cell/member occurrences (112 + 72). These are not distinct
  chart counts. Original classifications remain visible in their frozen
  ledgers. Reclassified holds and draft associations are not admissions.
- [Feature, hold and helper registry](../catalog/sources/deep-capabilities-r2b.yaml):
  every non-specimen decision with occurrence IDs; adjacent D3 is separate.
- [Source registry](../catalog/sources/registry.yaml) and
  [coverage](../catalog/coverage.yaml).
- [Qualification receipt](../evidence/catalog-r2b-validation.json).

## New draft contracts

14 new YAMLs, 125 total. Five new families (48 total, seven unchanged data
groups): stem-and-leaf; model-diagnostic; uncertainty-frame; ternary;
directional. No previous specimen is changed.

* Distribution: empirical CDF (distinct from pre-binned cumulative
  distribution), rectangular binned bubble, stem and leaf, image beeswarm.
* Diagnostics: empirical/theoretical density, ROC, residual over time.
* Ordered data: Renko price bricks, seasonal cycle, category change arrow.
* Uncertainty: hypothetical outcome swarm.
* Cyclic/compositional: ternary scatter, directional frequency rose and
  directional radial profile.

A classifier threshold sweep, KDE estimation, price brick generation,
directional binning, probabilistic draws, and layouts are deliberate
derivation boundaries rather than unstated Plot capabilities. ROC is based
on adjacent code evidence and a separately authored line composition; no
built-in ROC, ternary or Renko function is asserted. An animation frame
contract is not the same as a fully rendered animation. Radial compass
geometry, accessible labels, and reduced-motion behavior are future
qualification work.

The new specimens are original draft data/context/parameters contracts and
original synthetic sketches. We recorded only factual API calls, source
links, counts and our own semantic descriptions rather than copying source
notebook programs, images or data.

## Outstanding source work / R2C

Resume the 81 unattempted and 26 failed R1 browser navigations once ordinary
access is available; verify the two no-code redirects. Continue review of
indexed-shell-only sources, nested collections and hidden code. For shared
targets, preserve distinct surrounding examples and do not claim identical
source revision. 72 hold occurrences remain, many in repeated sources;
review layout/derivation contracts (e.g. scatterplot matrix, hierarchical
packing, graph layout, stereo histogram, astronomical model). Resolve
cross-engine native calendar/cartographic route decisions. This is a draft
semantic atlas, not production coverage.

Validate structural contracts, negative controls and JavaScript syntax as
before. Semantic predicates, Plot execution, performance, responsive layout,
typographic access and rendering qualification are not performed; neither
Swift nor Liquid recipes are produced by R2B.
