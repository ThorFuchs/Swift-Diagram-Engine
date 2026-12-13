# Handover, 13 December 2026

State of the engine portfolio work when it moved to a new project. Nothing was
reported upstream; no merges, pull requests or branch deletions were made by
this session.

## Contents of this folder

| Path | What it is |
| --- | --- |
| `upstream-issue-drafts/` | 49 ready-to-file issue drafts for third-party engines, not filed: G2 (11), @antv/component (1), @antv/expr (3), Vega-Lite (4), ECharts (1), Mermaid (14), PlantUML (13), graphviz-pure (2). Each repo's `Documentation/KNOWN-UPSTREAM-ISSUES.md` lists the same issues with reproductions. |
| `catalog-brief.md` | The shared brief for the example catalogues (layout, tiers, palette, validation). |
| `fix-brief.md` | The shared brief for the bug-fix pass. |
| `release-runbook.sh` | The owner's release runbook, by wave (run on a Mac with `gh`). |
| `scripts/` | Validation and generator scripts used for the catalogues: `validate.mjs` and `vl/`, `ec/`, `antv/` (Vega-Lite, ECharts, G2), `pucat/` and `plantuml-check.mjs` (PlantUML), `mmcat/` (Mermaid in Chrome/WebKit via Playwright), `kcat/` and `katex-check.cjs` (KaTeX), `gvcheck/` (Rust checker built from the Swift-GraphViz bridge), `typstcheck/` (Typst bridge compile check). They expect the engine repositories as sibling checkouts; paths in them point to the old container and need adjusting. |

## Repositories

| Repository | Branch | Head | CI at handover | Open items |
| --- | --- | --- | --- | --- |
| Swift-Diagram-Gallery | `claude/initial-app` | this commit | previous head `6dc9092` green (run 49139004815) | Follows the engines' `claude/example-catalog` branches; switch to `from:` versions after the releases; enable Swift-GraphViz and Swift-PlantUML in `Package.swift` after Swift-GraphViz 0.1.0. |
| Swift-GraphViz | `main` (PR #3 merged) | `b7f686b` | "Release bridge" succeeded, CI queued (run 49159171586) | Wave 1: `graphviz-bridge` then `graphviz-release` (0.1.0). |
| Swift-VectorKit | `claude/platform-floor` (PR #8) | `5bf7c62` | push run green (49153168545), PR run in progress (49159676920) | Wave 1: merge PR #8, `vectorkit` (0.2.0). |
| Swift-Highlight | `claude/diagram-grammars` (PR #23) | `ef08e4a` | push run green (49159148799), PR run in progress (49159153679) | Wave 1: merge PR #23, `highlight` (1.6.0: dot, plantuml, typst grammars; completion and hover from PR #24). |
| Swift-Mermaid | `claude/example-catalog` | `0e9ae47` | `60348c8` green (run 49134220605); `0e9ae47` only changes the contract text; CI runs on PR/dispatch only | Wave 2: merge (supersedes PR #6), `mermaid` (0.4.0). Fold the Unreleased changelog into 0.4.0 first. Venn label colours: documented, no host change (owner's decision). |
| Swift-KaTeX | `claude/example-catalog` | `5e1c42f` | `434433d` green; contract-only run cancelled | Wave 2: fold Unreleased into 0.7.0, merge, `katex`. |
| Swift-ECharts | `claude/example-catalog` | `62c407e` | green (run 49145474390) | Wave 2: fold Unreleased into 0.2.0, merge, `echarts`. |
| Swift-Vega-Lite | `claude/example-catalog` | `1fdb0f2` | green (run 49145470440) | Wave 2: changelog for 0.1.0, merge, `vegalite`. |
| Swift-AntV | `claude/example-catalog` | `c18daa5` | green (run 49145476081) | Wave 2: changelog for 0.1.0, merge, `antv`. |
| Swift-PlantUML | `claude/example-catalog` | `350df79` | queued (run 49162756301); previous `ad3a51e` failed (49159673602) | Fix in progress for a state leak after engine crashes ("Oversized drawings are rejected" got a Graphviz message after a crash test): commits `657c8db` (drop the context under its lock after any error, one size message), `cba2ac2`, `ad3a51e`, `350df79` (test deadlines, own engine for the suite). Confirm run 49162756301; wave 3 after Swift-GraphViz 0.1.0. |
| Swift-Typst | `claude/example-catalog` | `cb51d91` | Linux green; Apple jobs never ran (cancelled) | Wave 3: example catalogue (33 examples), bridge-v2.0.0 assets pinned from run 49109472381; Typst is not part of the gallery. Open PRs #6 and #7 belong to other sessions. |

## Known bugs fixed on the branches (tests included)

- Swift-AntV: inert `Image` (connector, badge), late G2 errors fail the render, theme reaches composite children, readable text marks in dark themes, unique SVG ids.
- Swift-Vega-Lite: rules, whiskers, ticks and the brush follow the dark theme's text colour.
- Swift-ECharts: `axisPointer.link` allowed; a top-level `color` palette survives `lockTheme`.
- Swift-PlantUML: unsupported diagram types and two engine crashes become parse errors with positions; fresh engine context after a crash (see open item).
- Swift-Mermaid: WebKit 0×0 `getBBox` workaround for empty measured lines (event modeling inline data, `<br/><br/>`).
- Swift-GraphViz: edges Graphviz leaves out of the SVG are reported as warnings.
- Engine package contract (all nine repositories): an inert `Image` is allowed.
