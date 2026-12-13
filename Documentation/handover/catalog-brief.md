# Example catalogue: shared brief for every engine repository

Goal: every engine repository of the Swift diagram family gets an official,
high-quality example catalogue. It is the single source of truth; the macOS
app Swift-Diagram-Gallery copies it at build time (it never fetches at
runtime). Users judge the packages by these examples, so they must be
beautiful, varied, correct and original.

## Where and how

- Folder: `Examples/Catalog/` at the repository root.
- Manifest: `Examples/Catalog/catalog.json` (2-space indented, UTF-8):

```json
{
  "schemaVersion": 1,
  "engine": "mermaid",
  "tiers": ["simple", "advanced", "showcase"],
  "types": [
    {
      "id": "flowchart",
      "title": "Flowchart",
      "symbol": "point.3.connected.trianglepath.dotted",
      "summary": "Steps and decisions connected by arrows.",
      "examples": [
        {
          "file": "flowchart/simple-morning-coffee.mmd",
          "tier": "simple",
          "title": "Morning coffee",
          "summary": "Four steps and one decision, in the default theme.",
          "features": ["decision", "edge labels"],
          "darkSafe": true
        }
      ]
    }
  ]
}
```

- One sub-folder per type (`<type-id>/`), files named `<tier>-<slug>.<ext>`.
- `types` cover **every diagram/chart/mark type the bundled engine version
  supports and our package allows** (check the package's rejection rules!).
  Order them from most common to most exotic. `symbol` is an SF Symbols 6
  name; `summary` is one sentence in plain English.
- Each type has **exactly one example per tier**, in this order:
  - **simple** — the smallest diagram that shows what the type is for; default
    theme/styling; 3–10 elements. A newcomer copies it as a starting point.
  - **advanced** — a realistic, medium-sized case using the type's important
    features (grouping, labels, notes, multiple series, scales, …).
  - **showcase** — the "wow" example: rich, polished, custom styled
    (theme variables, class styles, palettes, typography), something a person
    would proudly put in a document. Still readable, never cluttered.
- `features` lists the syntax features the example demonstrates (2–6 short
  phrases) so a reader can find "how do I do X".
- `darkSafe`: true when the example reads well with the package's dark
  option (no hard-coded dark text on a transparent background, no white
  labels on a transparent background, etc.). Prefer making examples dark-safe.
- Optional `size: [width, height]` for engines whose output size the caller
  chooses (ECharts, G2): the size the example is designed for. Default is
  760×480.

## Content rules

- Original work only. Do not copy or paraphrase examples from the upstream
  projects' documentation or galleries (mermaid.js.org, plantuml.com,
  graphviz.org, typst.app, katex.org, vega.github.io, echarts.apache.org,
  g2.antv.antgroup.com). Our own repos' existing examples (Apache-2.0, ours)
  may be reused, improved, or extended.
- Invented, plausible data and stories: products, teams, cities, science,
  travel, cooking, music, sports, open-source projects… Vary the domains
  across the catalogue. No real companies, brands, trademarks, real people,
  politics or anything sensitive.
- English, sentence case for titles.
- Offline only: no URLs that load anything, no includes of files, no images
  by URL, no web fonts. Respect the package's rejection rules (read its
  README, Documentation and the source/prelude that rejects input).
- Each file must be valid on its own and render without errors or warnings
  with the engine version this repository bundles.

## Shared visual language for showcase tiers

So the gallery feels like one product, showcase (and, where it helps, advanced)
examples draw from this palette unless the engine's own theme is the point:

| Name | Light | Dark-mode friendly |
| --- | --- | --- |
| Indigo | #4F46E5 | #818CF8 |
| Teal | #0D9488 | #2DD4BF |
| Coral | #F97362 | #FDA4AF |
| Amber | #F59E0B | #FCD34D |
| Violet | #8B5CF6 | #C4B5FD |
| Sky | #0EA5E9 | #7DD3FC |
| Rose | #E11D48 | #FB7185 |
| Slate (text) | #334155 | #E2E8F0 |
| Soft fills | #EEF2FF, #F0FDFA, #FFF1EE, #FFFBEB | — |

Use soft fills with a darker stroke of the same hue, generous spacing, clear
hierarchy. Showcase examples may also demonstrate the engine's built-in
themes (e.g. Mermaid `forest`/`neutral`/`base` with themeVariables, PlantUML
`!theme`, ECharts/G2 dark themes) — note that in `features`.

## Validation (required)

- Render every catalogue file with the engine **this repository bundles**,
  locally, before committing. Reuse or adapt the existing validation tools
  in `/tmp/claude-0/s/705305749224/scratchpad/` (validate.mjs for
  Vega-Lite/ECharts/G2, plantuml-check.mjs, gvcheck (graphviz-pure),
  katex-check.cjs, typstcheck (Typst bridge via cargo)) or the repository's
  own Node engine test. Put new helper scripts in that scratchpad (not in the
  repo) unless they belong in the repo as a test.
- Add a Swift test to the repository (e.g. `Tests/<Module>Tests/CatalogTests.swift`)
  that loads `Examples/Catalog/catalog.json` (via `#filePath`-relative path),
  checks the schema (every type has simple/advanced/showcase exactly once,
  files exist, every file is listed), and renders every example with the
  package's public API, asserting a non-empty PDF/SVG. It must run in the
  repository's existing macOS CI. If the repo has a Node engine test,
  also render the catalogue there (Linux CI) when that is simple to add.
- Add `Examples/Catalog/README.md`: what the catalogue is, the tiers, the
  manifest format, how to add an example, and that Swift-Diagram-Gallery
  copies it. Mention the catalogue in the main README and the CHANGELOG's
  Unreleased section.

## Git

- Work in the repository's local clone under /home/user (see your task for
  the path and the base branch). Create branch `claude/example-catalog` from
  the given base branch. Commit in logical steps; English commit messages;
  end every commit message with:

```
Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_018L75UpcpjF8MwV4AwD88cv
```

- Push with `git -c push.negotiate=true push -u origin claude/example-catalog`.
  Do not open pull requests, do not touch other branches, no tags.
- After pushing, find the CI run for your head commit with `gh api` (REST only)
  and report its URL; you need not wait for it to finish, but if you can wait
  (poll every ~60 s, at most ~40 min) and fix failures, do.

## Report

End with a concise report: types covered (and any supported type you left out,
with the reason), number of examples, how you validated (commands and pass
counts), the commit hashes, the CI run and its state, and anything the owner
should know (e.g. engine bugs found — describe them, don't silently work around
them in the engine).
