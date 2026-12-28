# Options that an engine draws, refuses or leaves out

Swift-Diagram-Catalog says what a diagram type can carry. An engine draws a member of
that contract, or the projection says that it doesn't. Nothing is dropped silently.

| Result | What happens |
|---|---|
| drawn | Another value makes another drawing. |
| refused | `ProjectionError.optionsNotDrawn` before anything is drawn. It names the member, the engine and the engines that draw it. The command line exits with 1. |
| noted | The drawing is right without it. `Projection.leftOut` and the command line list it. |
| partly drawn | Another value makes another drawing, and something of the member is still missing. It is listed like a noted one, and the message says what is missing. |
| unknown to the contract | A schema violation, or for a column of a document an entry in `unused`. |
| no route | `noRecipe` for an engine, `unknownSelector` for a type that this version doesn't have. |

Two files in `Sources/DiagramProjection/Resources` hold the facts:

- `known-options.json` has every member of the contracts for which the bundled recipes were
  written. `tools/record_options.py` generates it from a checkout of the catalogue. A member
  that a newer catalogue adds is refused until a recipe draws it and the file is renewed.
- `left-out-options.json` is written by hand and has the members of known contracts that a
  recipe leaves out, each with a reason. Who draws one removes its row, or marks it with `isPartial` while something
  of it is still missing.

Only bundled recipes are checked. A recipe of your own may read what it likes.

## Matrix

*Catalogue 1.5.0* means `main` with the released packages. *Next candidate* means the catalogue at
[`e74cd78`](https://github.com/ThorFuchs/Swift-Diagram-Catalog/commit/e74cd78) with pull requests
#101, #102, #104 and #105. #101 was taken back in #111
and is back since Chart Graphics 0.8.0. An option that a contract doesn't have is marked —, and a
document that uses it gets a finding all the same.

Version 0.13.0 takes catalogue 1.6.0 without the argument diagrams and points in words. It refuses their options, and
naming one of their types is an error. For everything else the column *Next candidate* holds. A data table that had
no room went missing without a word in 0.13.0. Since then the chart grows, or, in a chosen size, rendering fails
with a size that has room.

`projection.others` and `presentation.othersNote` came after 0.13.0, for 22 types. Every backend draws the gathered rows; the
note is drawn by Swift-Chart-Graphics, and `Projection.othersNote` has its text for the other backends.

| Type | Option | Backend | Catalogue 1.5.0 | Next candidate |
|---|---|---|---|---|
| `role-structured/argument/equal-points` | `data/*/icon` | composition-graphics | refused | drawn |
| `role-structured/argument/equal-points` | `data/*/figure`, `context/ranked` | composition-graphics | — | drawn |
| `role-structured/argument/argument-steps` | `data/*/icon` | composition-graphics | refused | drawn |
| `role-structured/argument/argument-steps` | `context/currentStep`, `targetStep`, `turnStep`, `data/*/details` | composition-graphics | — | drawn |
| `role-structured/argument/strategy-house` | `data/*/details`, `parameters/arrangement` | composition-graphics | — | drawn |
| `role-structured/outline/grouped-points` | `data/*/stressed`, `context/numbered` | composition-graphics | no route | drawn |
| `indexed-grids/indexed-table/typed-data-table` | `context/columns/*/display`, `maximum` | composition-graphics | drawn | drawn (#101) |
| `indexed-grids/indexed-table/typed-data-table` | `context/columns/*/display`, `maximum` | plot | refused | refused |
| `indexed-grids/heatmap-records/categorical-heatmap` | `parameters/showCellLabels` | echarts, vega-lite, plot | — | — (drawn from catalogue 1.8.0 on) |
| `indexed-grids/heatmap-records/categorical-heatmap` | `parameters/showCellLabels` | chart-graphics | — | — (refused from catalogue 1.8.0 on) |
| `graphs/workflow/control-flow` | `context/groups`, `context/nodes/*/group` | mermaid, graphviz | — | refused |
| `graphs/workflow/control-flow` | `context/groups`, `context/nodes/*/group` | graph-graphics | — | refused |
| `keyed-measures/bar/grouped-column` | `annotations`: `change`, `valueLine` | chart-graphics | drawn | drawn (#101) |
| `keyed-measures/bar/grouped-column` | `annotations`: `change`, `valueLine` | vega-lite, echarts, plot | refused (`additionNotDrawn`) | refused (`additionNotDrawn`) |
| `keyed-measures/bar/grouped-column` | `presentation.valueBreak` | chart-graphics | drawn | drawn (#101) |
| `keyed-measures/bar/grouped-column` | `presentation.valueBreak` | vega-lite, echarts, plot | refused (`additionNotDrawn`) | refused (`additionNotDrawn`) |
| `keyed-measures/bar/grouped-column` | `presentation.dataTable`, with and without `total` | chart-graphics | — | drawn (#102) |
| `keyed-measures/bar/grouped-column` | `presentation.dataTable`, with and without `total` | vega-lite, echarts, plot | — | refused (`additionNotDrawn`) |
| `indexed-series/timeline/ordered-event-timeline` | `data/*/section` | chart-graphics | noted; drawn after 0.13.0 | noted; drawn after 0.13.0 |
| `geography/symbol-map/proportional-symbol-map` | `parameters/symbolOpacity` | cartography | noted | noted |
| `geography/*` | `context/outlines` | cartography | noted; partly drawn after 0.13.0 | noted; partly drawn after 0.13.0 |
| `graphs/network/directed-network`, `trees/tree/indented-tree`, `trees/tree/tidy-tree` | `parameters/width`, `height` | graph-graphics | noted | noted |

**After 0.13.0** ([#129](https://github.com/ThorFuchs/Swift-Diagram-Engine/issues/129)) two rows changed. Both tables of the evidence are
older; the [control groups](ProfileCoverage.md#control-groups) in [`evidence/coverage`](../evidence/coverage/README.md) have the drawings before and after.

- Swift-Chart-Graphics reads the timeline as the contract has it: the periods stand on the axis, and each section has a heading over its periods.
- Swift-Cartography gets the borders of `context.outlines` as lines of the author, one for each ring, holes included. They lie above its own land and
  coasts, and above data that fills areas, as its coasts do. **The inside isn't filled and `place` isn't shown**, so `Projection.leftOut` still names the
  member. Author inputs of Swift-Cartography 0.7 are points and open paths; a filled outline needs areas there first. Observable Plot fills them.

Every other optional member of every type on every engine is in the evidence:
[catalogue 1.5.0](../evidence/options/catalog-1.5.0.tsv) and
[next candidate](../evidence/options/catalog-e74cd78.tsv). `undrawn` there is what a recipe does
**without** the check. The tests require that each of these rows is refused or noted, with two exceptions that
lose nothing: the `regions` of a tile map are only checked, and a plain box of Mermaid has round
corners in the rounded look anyway. `unprobed` means that the example gives nothing to vary.

The options of arguments and points in words marked `drawn` in the last column came with the change for the argument
diagrams of catalogue 1.6.0. Its evidence is [catalogue 1.6.0](../evidence/options/catalog-1.6.0.tsv). The parameters of a
diagram in `composition.message-figure` belong to the diagram's own type, and its own projection checks them.

Every type of catalogue 1.6.0 has a route. The twelve graph types are drawn by Graph Graphics with every member of
their contracts ([Docs/GraphAdapter.md](GraphAdapter.md#types-with-a-layout-of-their-own)).

## As built, 2026-12-26

This table describes the check before #104 was merged. With #104, the twelve outline types and the icons of points and
steps are drawn too; the evidence for catalogue 1.5.0 above includes them.

| | Released packages | Next candidate |
|---|---|---|
| Engine | this change on 0.12.0, main `dc75d9d`; macOS: on `d8412d3` | this change, #101 `dd84ae71`, #102 `dd628080`, #104 `28eb04c0` and #105 `4cc9ebaf`, merged locally |
| Catalogue | 1.5.0, 360 types | `e74cd78`, 383 types |
| Chart Graphics | 0.7.0 | `62c9d1ba` |
| Composition Graphics | 0.10.0 on Linux, 0.11.0 on macOS | 0.10.0 on Linux, 0.11.0 on macOS |
| Others in both | Mermaid 0.5.0, ECharts 0.4.0, Vega-Lite 0.3.0, AntV 0.3.0, GraphViz 0.3.0, PlantUML 0.3.0, Plot 0.2.0, Temporal 0.6.1, Color Graphics 0.2.0, Typography Graphics 0.4.0, Cartography 0.7.0, Graph Graphics 0.4.0, DiagramKit 0.3.5 | the same |
| Registry | `DiagramRuntime.standard()` | the same |
| Linux, Swift 6.4.2 | 374 tests passed: contracts, rules, native sources and diagnostics. The renderers aren't linked there. | 410 tests passed, the same scope |
| macOS 27.3, Xcode 27.2 | 424 tests passed on `bbdd0ac`, and the Gallery builds. All 29 option cases are refused or named as unused. | 9 option tests passed: 8 cases drawn, 21 refused |
| PDF and SVG with an option | none, because nothing is drawn | PDF from Chart Graphics: arrow with −60 %, line “Ziel”, broken column, data table with and without total. PDF and SVG from Composition Graphics: filled circles. The icon case came out as the neutral sign, see below. |

Risks that remain:

- An unknown icon name, such as `leaf`, gives a neutral sign. `Projection.openQuestions` reports it with the kind
  `unknownIcon`. The names come from Swift-Composition-Graphics (`tools/build_icon_names.py`); a version with other icons
  needs a new list, and `IconNamesTests` fails when a listed name is gone.
- Missing pictures and arrangements that the renderer changes aren't reported, because `DiagramArtwork` has no place for
  its notes.
- Between a catalogue release and the engine that draws it, a document with a new field is refused. That is
  intended, and an app has to show the error.
- `undrawn` is found by comparing sources. A renderer that takes a member and ignores it shows up only in
  `OptionRenderingTests`, which cover the options named in this matrix except the ones that are noted.

## Repeat the evidence

```bash
OPTION_EVIDENCE=$PWD/options.tsv swift test --filter OptionCoverageTests
OPTION_DRAWINGS=$PWD/drawings swift test --filter OptionRenderingTests   # macOS: PDF, and SVG where an engine has it
```

The first compares the native sources, on Linux too. The second renders each of the options above
with and without the option, reads the words back from the PDF and SVG, compares the pages, and
checks that the engine that was asked for drew them.

