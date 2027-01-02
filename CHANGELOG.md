# Changelog

## Unreleased

- **Native charts are drawn without Swift Charts.** They come from the scene of Swift-Chart-Graphics, as SVG and as a PDF made from it. The
  drawing no longer depends on the version of the system. **Changed look:** columns and bars have the measures of Swift Charts on
  macOS 27, values stand at the bars, and names at the ends of lines replace the legend.
- **Changed choice:** a diagram document without an engine is now drawn by our own charts first, because they deliver SVG too.
  Observable Plot, Vega-Lite and ECharts follow where a type has no native chart. A style with the notebook look goes to an engine that has it.
- **`DiagramArtwork.scene`** holds the drawing with its elements for native charts and graphs, also through a diagram document. Show it with
  `DiagramSceneView(scene, fonts: .catalogue)` for selection, texts at the pointer and menus. On Linux,
  `ChartGraphicsSource.scene(size:)` gives the scene and its SVG.
- **`DiagramView` can select.** `DiagramView(request, runtime:, fonts: .catalogue, selection: $selected)` shows native charts and graphs with
  selection, texts at the pointer, a menu that copies, and one element for each mark for VoiceOver. Without `fonts` it draws an image as before.
- `DiagramStyle.values` and `DiagramStyle.grid` place the values of bars and choose the grid of native charts.
- A `swift-charts` source takes `interaction` with texts for the pointer.
- The engine is called "Chart Graphics" in lists. Its language stays `swift-charts`.
- Needs Swift-DiagramKit 0.4.1, Swift-Typography 0.4, Swift-Chart-Graphics 0.11 and Swift-Graph-Graphics 0.6.

## 0.17.0 — 2026-12-29

- **The command line is called `dgc`**, like `jnc`, `lqc`, `mdc` and `mtc`. `diagram-engine` stays as its second name. It now follows the
  same contract: `help <command>`, `--version`, `completions` for bash, zsh and fish, `capabilities --json` with commands, options, exit
  statuses and languages, `-o`, and `--diagnostics json` with one object per message.
- **New commands.** `dgc check` reports every problem of a diagram and writes nothing. It also checks a diagram document where nothing draws
  it, such as on Linux. `dgc types [text]` finds the diagram types of the catalogue by name, by another name or by purpose.
- `render` and `check` take a `.json` file that no other language claims for a diagram document.
- **Changed exit statuses of the command line.** A file that can't be read or written ends with 7 instead of 1, a source that is too long
  with 6 instead of 1, and an engine without a recipe or without SVG with 3 instead of 1 or 2. An option that a command doesn't have
  is an error; before, it was ignored. A PDF or PNG is no longer written to a terminal, and a file is written completely or not at all.
- **Finished programs** for macOS and Linux can be built with `Scripts/CLI/package_cli.py`; see [CLI-PROGRAMS](Docs/CLI-PROGRAMS.md).

## 0.16.0 — 2026-12-29

- **Diagram documents are a language of their own, `diagram`.** `DiagramRuntime.standard()` draws a `DiagramDocument` like a
  Mermaid source, so a Markdown block with the word `diagram` can hold the JSON. It computes `prepare`, chooses an engine that
  draws all of the document here, SVG before PDF alone, and takes the request's style and appearance unless the document
  names a theme or profile. A mistake names its place in the document, such as `source.columns.region.order`. New are
  `DiagramDocumentEngine`, `Projector.project(_:for:appearance:style:)`, `NoRendererError` and
  `ProjectionInput.documentStyle`. On the command line `project <document>` no longer needs `--engine`.
  `DiagramEngines` now links `DiagramPreparation` and what it needs. Lists of `standardRegistrations` have one more entry.
- **An SVG can carry the source of its diagram**, in SVG's element `metadata` with a namespace of its own. Every viewer shows the
  drawing, and `EmbeddedSource(svg:)` gives an editor the source back, unchanged. `DiagramArtwork.svg(embedding:)` adds it, and
  `EmbeddedSource.markdownBlock(_:)` makes the SVG a block of raw HTML for Markdown. It is never added unasked, because
  the source holds all data, also what the drawing doesn't show. On the command line: `--embed-source` and `diagram-engine source`.

## 0.15.0 — 2026-12-28

- **Design tokens come from Swift-Style-Engine 2.0**, the new name of Swift-Styles. Imports and drawings stay the same. If
  another package still asks for Swift-Styles, that one has to be 1.3.0 or newer. Xcode needs to be 27 or newer while both
  names are in one project.
- **Numbers in the cells of a heatmap.** With `"showCellLabels": true`, `categorical-heatmap` writes each value into its cell in ECharts, Vega-Lite and
  Observable Plot, dark or light, whichever can be read better on its colour. Numbers get smaller in small cells, down to 8 px. Without room
  for that, the projection fails and names a size that is enough. Swift-Chart-Graphics doesn't draw them yet, so the option is refused there.
  Without the option every drawing stays the same. Needs Swift-Diagram-Catalog 1.8.
- **The notebook look**: wavering lines, hatched areas and handwriting, in Mermaid, PlantUML, Vega-Lite, ECharts, AntV G2
  and Observable Plot. Set `DiagramStyle.look` of a request, write `"look": "notebook"` next to the theme of a projection or
  document, or give `--look notebook` on the command line. Before, only Observable Plot took it from the style. An engine
  without the look draws as usual, and `Projection.leftOut` says so. The default stays `normal`, with the same drawings.
  `ProjectionError` has the new case `unknownLook`. Needs Swift-DiagramKit 0.3.6, Swift-Mermaid 0.5.1, Swift-PlantUML,
  Swift-Vega-Lite and Swift-AntV 0.3, Swift-ECharts 0.4 and Swift-Plot 0.2.
- **Rings of Vega-Lite show all their parts on Apple platforms.** Parts named in the legend could be missing from the PDF
  and from images made of it, or have their light gradient on a part of their area only. Core Graphics drops the
  transparency of shapes around the origin, so the white that gave them their gradient covered them. Sectors now get
  opaque gradients. In a source of your own whose colour scale doesn't list `domain` and `range`, they stay plain.
- **The unit above a column chart is whole in ECharts.** In `vertical-category-column`, `grouped-column` and
  `stacked-absolute-column` it was centred on the axis, so the edge of the drawing cut off a long one. It now starts at the
  axis, and stands below the legend where the two would meet. Without a legend, a chart leaves room for it at the top.
- **A cancelled projection stays cancelled.** When the task of `Projector.project` was cancelled while its recipe
  rendered, the projection threw `ProjectionError.template("CancellationError()")`. It now throws `CancellationError`, as it
  already did when the cancellation came earlier. Other render failures are still `ProjectionError.template`.

## 0.14.0 — 2026-12-28

- **Points in words are drawn natively.** Twelve new types of Swift-Diagram-Catalog 1.5 show lists and hierarchies the way
  slides do: `level-pyramid`, `core-rings`, `four-fields`, `grouped-points`, `pros-and-cons`, `hub-and-spokes`,
  `described-cycle`, `people-cards`, `described-milestones`, `quotes`, `organization-chart` and `nested-blocks`.
  Swift-Composition-Graphics 0.9 draws them, as high as their text. Rules check orders, the number of groups, and the
  parents, assistants and level names of a hierarchy.
- `equal-points` and `argument-steps` draw the optional `icon` of each point.
- **An unknown icon is reported.** Where the renderer has no icon of the given name and draws a neutral sign,
  `Projection.openQuestions` names the row, with the new kind `unknownIcon`. The command line prints it.
- **The catalogue of argument diagrams is complete.** Ten more types show how a line of thought is built: `statement-matrix`,
  `shifts`, `lane-roadmap`, `portfolio-map`, `linked-statements`, `reasons-and-conclusion`, `choice-grid`, `driver-tree`,
  `question-tree` and `steps-and-support`. The pillars of a house and the steps of a way can have details, a house can stand in
  layers or rows, equal points can have a large figure or be ranked, steps can go through a valley and name where one
  stands, and grouped points can be numbered or stressed.
- **A message with its diagrams**, `composition.message-figure`: one to four diagrams of any type of the catalogue with numbers,
  remarks and quotes beside or below them. Each diagram is checked by the contract of its own type, with paths such as
  `data[0].diagram.data[2].value`, and is drawn as wide as it is shown. `Projector.nestedEngines` says which engine
  draws what. The request brings them along (`NestedDiagrams`), so it can be cached and stored like any other.
- Swift-Composition-Graphics from 0.11.0. With these types every type of Swift-Diagram-Catalog 1.6.0 is drawn.
- **A data table no longer goes missing.** Where a chart had no room for it, the chart was drawn without it, and nobody
  was told. A chart whose document or request names no size now becomes as large as its table needs. In a chosen size
  that has no room, rendering throws `DiagramError.invalidOptions`, which names a size that has.
- Swift-Diagram-Catalog from 1.7.0 and Swift-Chart-Graphics from 0.9.0. Long names break at syllables, names beside a chart
  take up to four lines where there is room, and a bar with a break in its axis has its number once beside a data table.
- **Updates on a Mac**: the repository held `Docs/Architecture.md` and `docs/architecture.md`. A Mac volume keeps only
  one of the two, so SwiftPM took the checkout for changed and could refuse to move to another version. The second file
  is now `docs/catalog-architecture.md`. Leaving one of the versions 0.4.0 to 0.13.0 can still need `swift package reset` once.
- **Small members gathered into “Other”**: `projection.others` keeps the largest members of a role and adds up the rest, from a number of
  members on that the document sets or, with `"auto"`, the type recommends. `presentation.othersNote` writes below the
  drawing what was gathered, each entry with its number. 22 types of pies, columns, bars, dots and areas take it. The
  gathered member comes last and is grey. `Projector.prepare(_:)` computes it, only for values that are declared additive, so it works
  with every engine. Swift-Chart-Graphics draws the note, and `Projection.othersNote` has its text for the others.
- **What was tested of each diagram type**, as JSON: `tools/profile_coverage.py` runs every type on every engine that draws it and
  exports each step from the contract to the decoded file, with the engine that was asked for and the one that answered,
  options that were refused, and the reason. It compares two revisions as well. Test cases that differ in one fact or field are linked, and
  a case that declares values additive has to say why. See [Docs/ProfileCoverage.md](Docs/ProfileCoverage.md).
- **Changed look: timelines have their sections** with Swift-Chart-Graphics. The periods of `ordered-event-timeline` stand on the axis instead of in front of
  each event, and a heading spans the periods of a section. Before, `Projection.leftOut` named the sections.
- **Changed look: maps have the borders of `context.outlines`** with Swift-Cartography, for the 14 types that take them. They are lines
  above the land of the map data. Their inside isn't filled, so `Projection.leftOut` still names the member and says that it is partly drawn.

## 0.13.0 — 2026-12-27

- **Arrows between data points**: `annotations` in a diagram document hold arrows with the change from one mark to
  another, named by the values of its columns. In percent, absolute, both or per year; right-angled or straight; above
  the marks or from middle to middle. Ten types of columns, bars, waterfalls and lines take them.
- **Lines at a value**: an annotation of the kind `valueLine` draws the mean, the median or a target across the plot,
  for the same ten types.
- **Waterfalls with parts**: rows with the same `step` and a `part` each are the pieces of one step.
- **A break in the value axis** for outliers: `presentation.valueBreak` with `from` and `to`, or `auto`. Eight types of
  columns, bars and waterfalls take it. Without it no axis is ever cut.
- **A data table at the marks**: `presentation.dataTable`, `true` or with `total` and further `columns` of the source.
  38 types of Swift-Chart-Graphics take it. The total can be switched on where the values are declared additive.
- **Filled circles in tables**: `display` and `maximum` of a column in `typed-data-table`, drawn by
  Swift-Composition-Graphics.
- `Specimen.Parameters.accepts` lists what a type takes. An engine that can't draw an arrow or a break refuses
  the document with `ProjectionError.additionNotDrawn`, which names the engines that can.
- **Changed look:** native charts have the finer drawing of Swift-Chart-Graphics 0.8 in both profiles, with values at the marks
  and quiet axes. `diagram-v1` keeps its colours, corners and font.
- **Five more charts are drawn natively**: `combined-period-series` (columns, lines and areas on one scale or two),
  `grouped-area-bubble`, `pareto-column`, `price-with-volume` and `high-low-close` of Swift-Diagram-Catalog 1.6, by
  Swift-Chart-Graphics 0.8. Rules check their rows, such as that a high is the highest price of its row, that a
  scale with columns starts at zero, and that the category for the rest of a Pareto chart has a row.
- **A host can choose the layout of control flows**: `GraphGraphicsDiagramEngine.registration(flowLayout:)` takes any
  `GraphLayoutProvider` of Swift-Graph-Graphics, such as its optional Graphviz layout. This package links none, and
  `DiagramRegistry.standard()` draws natively as before. A provider that fails or lacks a feature is an error; nothing
  takes its place. `GraphGraphicsDiagramEngine.artwork(of:style:)` draws a scene that the host has placed itself.
- **Networks with given positions** (`graphs/network/prepared-directed-network`) draw the labels of their links, which were
  left out before. A label lies beside its line, and a line between two others is interrupted for its label. A declared node
  that no link names has no position and is refused; it was put at the origin.
- `graph` sources refuse `direction`, `showLevels` and `nodeRadius` for networks that don't use them, and `directed: false` for
  directed ones. They were read and ignored. Documents of the catalogue can't contain them.
- A cancelled `graph` drawing stops after its layout.
- **Twelve more trees and networks are drawn natively**: `bipartite-network`, `bundled-network`, `causal-loop`, `concept-map`,
  `neural-network`, `ring-network`, `valued-network`, `data-lineage`, `bow-tie`, `fault-tree`, `decision-tree` and
  `family-tree` of Swift-Diagram-Catalog 1.6, placed by the layouts of Swift-Graph-Graphics 0.5. Rules check their rows, such as
  that the probabilities after a chance add up to 1. The probabilities of a fault tree and the
  expected values of a decision tree are computed. [What the adapter does](Docs/GraphAdapter.md#types-with-a-layout-of-their-own).
- **An option that an engine can't draw is no longer dropped silently.** The projection refuses it with the new
  `ProjectionError.optionsNotDrawn` and names the engines that draw it, or lists it in the new `Projection.leftOut` where
  the drawing is right without it. This holds for a newer catalogue too: a member that the recipes don't know is
  refused. With Swift-Diagram-Catalog 1.6.0 it concerns the new options of `equal-points`, `argument-steps`,
  `strategy-house` and `grouped-points`, `groups` of `control-flow`, and in Observable Plot `display` and `maximum` of
  `typed-data-table`. Version 0.12.0 takes that catalogue too and drops them. `Projector.undrawnOptions(_:engine:)` asks
  beforehand. **Source-breaking**
  for a `switch` over `ProjectionError` without `default`. [All options and engines](Docs/Options.md).
- A document names columns in `unused` that only its rows have, not just the declared ones.
- Swift-Diagram-Catalog from 1.6.0, Swift-Chart-Graphics from 0.8.0 and Swift-Composition-Graphics from 0.10.0.

## 0.12.0 — 2026-12-26

- **Argument graphics are drawn natively.** Three new types of Swift-Diagram-Catalog 1.4 show what a statement rests on:
  `strategy-house`, `equal-points` and `argument-steps`, as arrows, stairs, a pyramid or rows. Swift-Composition-Graphics
  draws them from the same rows, as high as their text. Rules check the parts of a house, the order of steps and
  that a short wording has a full one.
- **Documents compute before they draw.** The new optional part `prepare` of a `DiagramDocument` is a pipeline of
  Swift-Pivot that turns raw rows into the rows a diagram type needs, such as the bins of a histogram. The new module
  `DiagramPreparation` computes it with `Projector.prepare(_:)`, keeps units and additivity, and leads from every
  drawn row back to its source rows. Other modules don't link Swift-Pivot. `diagram-engine project` does so
  by itself.
- **Second forms** of four types, as parameters of Swift-Diagram-Catalog 1.3 and drawn by Swift-Chart-Graphics 0.6:
  `orientation` for grouped columns and numeric lines, `mark` for overlapping histograms and `mirrored` for
  period columns. Grouped columns run horizontally in Vega-Lite, ECharts and Observable Plot too.
  A mirrored column with a value below zero is refused with a suggestion.
- Swift-Styles is accepted up to 2.0.0, so an app can move to Swift-Styles 1.0 with this package.
- **A document style reaches native charts**: `DiagramRequest.style` sets the background, text, lines, accent, palette
  and font of Swift-Chart-Graphics, the gradients and patterns of categories, and the corners, gaps and line width of
  marks. Colours that stand for a number are mixed from the accent and stay plain. A `theme` in the source wins, and
  charts without a style draw as before. Tokens of your own reach charts this way too.
- **A document style reaches maps, compositions, widgets, calendars and graphs too**, with its gradients and patterns:
  - Maps draw land, water, names, borders, classes and scales in the colours of the style, and follow a theme. Before,
    they had light colours of their own in every theme. The recipes of maps write no fixed colours any more.
  - Compositions and widgets take the colours of any style, and its font when it is Source Sans 3 or Inter. In the
    classic profile they now have the colours of the theme; the rounded look stays as it was.
  - Graphs draw the `fillStyle` of the parts `node` and `group`, and take colours and border of `group` and the colour of
    `edgeLabel`.
  - Colour and typeface specimens draw their sheet in the colours of the style. The swatches and faces stay.
  - `ThemedSource.reach(of:)` is `.documentStyle` for maps, compositions, widgets, colours and typefaces.
- **Gradients and patterns reach the script engines and Graphviz.** ECharts, Vega-Lite, AntV G2 and Observable Plot
  draw the `fills` of the palette on the areas of categories and single measures. Graphviz and PlantUML draw the
  `fillStyle` of the parts `node` and `group`. What stands for a number stays plain, and so do lines, points and text.
  - The four chart engines also take the corners, gaps and light gradient in `DiagramStyle.marks`.
  - Observable Plot takes background, text and palette from a style that has fills or marks, where the source sets none.
    It is registered through the new `PlotStyleEngine`.
  - Mermaid keeps plain colours. A style without fills and marks draws as before.
- PDFs of ECharts, Vega-Lite, Observable Plot and Graphviz use the font of a style, also one outside the common system
  families, when it is installed or registered. Before, only the SVG named it and the PDF had the system font.
- **Graphs have a finer drawing**: tighter spacing, long names in several lines, rounded bends, groups as pale areas
  without a border, and quiet names of groups and links.
  - The owner of a step and the address of a network stand in a quiet second line. The address of a machine on one
    network stands in its box instead of at the link. `GraphGraphicsSource.Node.detail` holds them; before, they were
    part of `label`.
  - A process without a `direction` turns when it would be wider than 616 points and the other way is narrower.
- The gallery shows a type in the drawing of our own renderer first, if there is one. Before, Swift-Plot came first.
- `standardCapabilities` says what each engine takes from a document style and what it leaves out. For charts, maps, colours
  and typefaces it still said that they ignore one.
- Swift-DiagramKit from 0.3.5, Swift-Color from 0.2.1, Swift-Cartography from 0.7.0, Swift-Composition-Graphics from
  0.9.0, Swift-Temporal-Graphics from 0.6.1, Swift-Graph-Graphics from 0.4.0, Swift-Color-Graphics from 0.2.0 and
  Swift-Typography-Graphics from 0.4.0. Maps, calendars, compositions, colours and typefaces have the new finish of these versions.

## 0.11.0 — 2026-12-25

- **Three new types** of Swift-Diagram-Catalog 1.2:
  - `indexed-series/bar/period-column-with-line`: an amount per period as columns and a
    rate with its own unit as a line, each on its own scale. Drawn by Vega-Lite.
  - `indexed-series/timeline/dated-event-timeline`: events at their true place in time,
    in lanes and with a size if they have them. Every label looks for a free place.
    Drawn by Observable Plot.
  - `geography/geo-vector/geographic-flow-map`: how much moves between places, as arrows
    whose width is the amount. Drawn by Observable Plot.
- **18 more types are drawn natively.** Swift-Cartography draws 13 maps from their
  documents: regions by one or two values, density, hexagons, grids as cells or
  contours, extents, Voronoi cells, valued routes, arrows, distances from a center,
  spikes and proportional symbols. Swift-Composition-Graphics draws the typed and the
  hierarchical table, Swift-Graph-Graphics the network topology, the process chain
  and the control flow, where the outline of a step shows its role.
  They come before the script engines, so a document without an engine takes them where
  they run. `GraphGraphicsSource.Layout` has the new cases `networkTopology`,
  `processChain` and `controlFlow`: a `switch` over all of them needs those.
- **Kanban boards, swimlanes, Gantt charts and user journeys are drawn natively.** Swift-Composition-Graphics
  draws the board, the chart and the journey from the rows of a document, Swift-Graph-Graphics the lanes.
  They come before Mermaid and PlantUML. `GraphGraphicsSource.Layout` has the new case `swimlaneProcess`.
- Own tokens reach calendars and clocks as document style. Before, a theme with a
  similar name was written into the document and won over them.
- Swift-Diagram-Catalog from 1.2.0, Swift-Cartography from 0.5.0, also for the examples of
  the gallery, Swift-Composition-Graphics from 0.6.0 and Swift-Graph-Graphics from 0.3.0.
- Recipes have the filter `event_layout`, which places events and their labels on a time axis.
- **Types by question and common name.** `Catalog.questions` lists what a reader may want
  to show, such as a share or a change, `Catalog.selectors(answering:)` the types for it,
  and `Catalog.commonNames` what people call a type, such as "pie chart". The Diagram
  Gallery lists the types by question too and finds them by those names.
- Five examples of columns with a line in the gallery now belong to their new type.

## 0.10.0 — 2026-12-25

- `diagram-engine project <type>` without `--data` draws examples with decimals such
  as 14.2 again. Numbers in files of your own are still read exactly.
- Swift-Chart-Graphics draws the image scatter too. The pictures are the ones in the
  context of the document, so all 130 charts of the package are linked now.
- **The types of Swift-Diagram-Catalog 1.0.** There are 342 instead of 352: ten were
  the same chart twice and are one type now, six moved to the family where they belong,
  and four lost `prepared-` or a similar word in their name. An earlier key still leads
  to the type of today, in documents, in `Catalog` and in `Projector`;
  `Catalog.forwards` lists them and `Catalog.current(_:)` resolves one.
- **Data instead of drawings.** Many types took finished geometry: corners of a treemap,
  seats with their places, cells of a waffle chart. They now take the data, and the
  drawing works the rest out. Orders are lists, thresholds are numbers, and trees are
  rows of `node`, `parent` and `value` everywhere. A document with the earlier columns
  is refused, and the message names the column. The
  [forwards of the catalogue](https://github.com/ThorFuchs/Swift-Diagram-Catalog/blob/main/Sources/DiagramProfiles/Catalog/forwards.json)
  say what changed for each renamed type.
- The streamgraph has the parameter `baseline` (`wiggle` or `center`), the grouped
  hexagons have `count` (`each` or `majority`). Areas and lines break where `y` is null.
- `GraphGraphicsSource.Layout` has the case `directedNetwork`: a thing stands behind
  those that lead to it, and only a link that closes a circle runs back. A network
  with given positions is still read under its earlier key.
- `Specimen.id` is always the profile id. `group-interval-estimate` and
  `direction-bin-rose` are `point-interval-estimate` and `directional-frequency-rose`.
- In ECharts, the name of the vertical axis no longer leaves the drawing when the
  numbers beside it are short.
- Calendars, clocks, widgets and compositions take the rounded look too. Calendars
  draw the themes `rounded` and `rounded-midnight`, compositions a second look of
  Swift-Composition-Graphics when the request has a style of the rounded profile.
  The classic profile, a calendar that names its own `theme`, and raw sources
  without a theme draw as before. A host with its own pictures registers
  `CompositionLookEngine.registrations(options:)` in place of the registrations of
  `CompositionDiagramEngine`, so that both looks get them.
- Swift-Diagram-Catalog from 1.0.0, Swift-Chart-Graphics from 0.5.0,
  Swift-Composition-Graphics from 0.5.0 and Swift-Temporal-Graphics from 0.4.0.
- Swift-Graph-Graphics draws prepared, circular, force, clustered, radial and
  rank-constrained networks and work breakdowns from their documents.
  `GraphGraphicsSource` has `links`, and its `Layout` has seven new cases: a
  `switch` over all of them needs those.
- Row labels in Observable Plot keep their room in every script. A name that would
  take more than two thirds of the drawing is an error that says how wide the
  drawing has to be; it was cut before.
- The names and purposes of the types come from Swift-Diagram-Catalog, like their
  contracts. This package holds no copy any more.
- Swift-Chart-Graphics draws gauges, progress rings and radial hierarchies from
  their documents. Its gauge doesn't draw the zones and says so; ECharts does.
- The grid map in Observable Plot follows `step`. It had a line every 10 degrees
  whatever the step.
- In Observable Plot, the name of the horizontal axis of lines and areas no longer
  runs into the last numbers, and the first number of a heatmap's legend is whole.
  A heatmap in Vega-Lite has the same colours as in Plot, without a hint of
  purple in the middle, and the whole name of its unit.
- Finding a type's specimen or recipe no longer goes through the whole catalogue.
  Judging data for every type takes a fraction of the time.

## 0.9.0 — 2026-12-25

- **A new default look.** Themes now draw with rounded marks, small gaps, light
  gradients, softly filled nodes and the system colours that Apple publishes. The
  values come from the profile `diagram-rounded-v1` of Swift-Styles, for charts of
  Swift-Chart-Graphics, ECharts, Vega-Lite, AntV G2 and Observable Plot and for
  nodes of Swift-Graph-Graphics, Mermaid, PlantUML and Graphviz. The old look
  stays: `Projector.bundled(profile: .v1)`, `"profile": "diagram-v1"` next to the
  theme, or `--profile diagram-v1`. It now names Source Sans 3, the font of that
  profile, instead of Liberation Sans. [Both looks and their limits](Docs/Looks.md).
- `StyleRoles` has the shape of marks and nodes, `Projector.roles(theme:)` reads
  the roles of a theme, and `ProjectionError` has the new case `unknownProfile`.
  A `switch` over all cases needs it.
- Swift-Chart-Graphics from 0.3.0, Swift-Graph-Graphics from 0.2.0 and Swift-Styles
  from 0.2.1. On macOS the package links the pack with Inter, about 18 MB.
- 22 more diagram types take data: grammars and regular expressions as railroad
  tracks, event models, data records, architectures, component networks, networks
  with kinds of links, process chains, gauges, progress rings, tiles, tables with
  typed or nested columns, hash rings, weighted Venn diagrams, sunbursts, packed
  circles, chords, weighted routes, plans with regions, and a regression with its
  marginal distributions. `liquid-fill-gauge` is the first recipe for AntV G2.
- 10 reference maps take data: land outlines, political, physical, hydrographic
  and layered maps of a window, outlines and locators of countries by their ISO
  code, named parallels and meridians, and distances from a centre.
- 29 cards, boards and compositions take data: single numbers with a baseline,
  goal, range or course, comparisons, facts, states, quotations and remarks,
  figures, collections of cards, dashboards, small multiples and freeform
  layouts. They are the first recipes for Swift-Composition-Graphics, which
  follows the light or dark appearance of the theme. The app hands over the
  pictures of figures.
- 23 drawings of typefaces take data: font cards, alphabets, pangrams, numerals,
  comparisons of faces and families, waterfalls, type scales, Unicode blocks,
  coverage, outlines, proportions, spacing, kerning, OpenType features, variable
  axes, named instances and emoji. The data name the exact font file. Nine of them
  need font data that the app prepares; their contracts say which.
- `image-scatter` and `image-beeswarm` take data. Their pictures are part of the
  document, as PNG, JPEG or WebP files in base64; an address is refused.
- The last 23 calendars and clocks take data: weeks across months and years,
  years as matrices and wheels, periods with marks or text, hours of a day or a
  week, agendas, timetables, clocks, and astronomical calendars. Every one of the
  352 diagram types now has a JSON definition and draws from it.
- Four new diagram types, each with a contract, checked rules and a recipe:
  `criteria-rating-matrix` (options rated on criteria in named steps, as filled
  circles, traffic lights or text), `responsibility-assignment-matrix` (RACI) and
  `process-cycle` with ECharts, and `sensitivity-tornado` with Vega-Lite. The
  catalogue has 352 types; their contracts are those of Swift-Diagram-Catalog.
- The data of all 352 diagram types is checked beyond its schema. The last 104,
  among them heatmaps, scatterplots, lines, areas, histograms and trees, stated
  their conditions only as text. A finding names the row and says what to do, for
  example about a second value for one cell, an x that goes back, bins with a gap
  or a node outside its parent. Data that breaks a condition is no longer
  projected. Stacked and part-to-whole types ask whether the values add up, as
  stacked columns did before.
- `Specimen.Input.judgements` lists what no program can check, as sentences for
  the person who has the data, such as "The series are disjoint parts of one
  total."
- An overlay of the catalogue can add families and profiles to a model of the
  frozen X06 classification. The files of X06 stay unchanged.
- Swift-Temporal-Graphics 0.3.0.
- Fixed: a group, series or segment named like a CSS colour, such as `Red`, was
  drawn by Observable Plot in that colour instead of its colour in the legend.
- Fixed: rows that repeat a number as their key, such as a letter twice at one
  position of a sequence logo, are reported.
- Fixed: `binding.requiredRoles` of `raincloud-distribution`, `prepared-sankey` and
  `prepared-parallel-sets` named columns that their data don't have.
- The contracts of the diagram types (schemas, constraints, roles, semantics and
  examples) come from Swift-Diagram-Catalog 0.1 and are written only there. All
  352 are the same as before, and `Catalog` and `Specimen` keep their API.
- Recipes have the filters `walk`, `bins`, `decimals`, `pack`, `geo_window`,
  `geo_country`, `geo_distances` and `geo_circle`.

## 0.8.0 — 2026-12-24

- Mermaid, PlantUML and Graphviz read `DiagramStyle.parts` of DiagramKit 0.3.3:
  fonts, colors, lines and corners for nodes, edges, edge labels, groups, notes,
  the title, the legend and axes, as far as each language allows. The source
  still wins, text stays readable on every fill, and a style without parts draws
  as before. `Docs/DiagramParts.md` has the table.
- `DiagramDocument`: one diagram as a versioned JSON document that separates the
  data (columns, dimensions, measures, units, rows), the projection (diagram
  type, roles, options), the presentation (size, legend, grid) and the style
  (theme). It names no engine; `Projector.project(_:engine:)` draws the same
  document with each. The JSON Schema is `schema/diagram-document-1.schema.json`.
  The existing inputs stay valid and draw the same.
- The catalogue says what every data field and parameter of its 241 specimens
  means: `Specimen.Input.roles` (`DataRole` with kind, scale, unit and order) and
  `Specimen.Parameters.options` and `presentation`.
- `PrecisionPolicy.everyDigit` accepts a decimal that reads back unchanged, such
  as 0.1. Documents use it; the default of the other inputs stays `exact`.
- `diagram-engine document` writes the example of a diagram type as a document,
  and `diagram-engine project` takes one.
- `Catalog.realizations(of:)` says which engines draw a diagram type today and
  how: by recipe, from the engine's own input, as a gallery example, or in a
  package without a release. `Catalog.examples(of:)` finds the gallery's 1,084
  examples by type. `docs/type-coverage.md` shows both as tables.
- The catalogue covers the whole portfolio: a composition model with 29
  profiles, all 25 typography profiles, and records for Composition, Chart and
  Graph Graphics. 348 diagram types in all. `Profile.name` is the id as words.
- Diagram Gallery and documentation site: a second way in, by diagram type. Each
  type shows every engine's drawing, its data roles, options and presentation.
- 25 more diagram types take data: the 15 colour types and the 10 calendars have
  a contract and a recipe. Colours and dates come as plain rows, such as `{"name": "Ocean Blue", "color": "#1F5287"}` or
  `{"date": "2026-12-24", "text": "Concert"}`. A calendar takes the document's
  theme; colours are data and look the same in every theme.
- Every rule of these 25 types is checked before a projection, with new kinds of
  `SemanticDiagnostic`: a date outside the period or one that doesn't exist,
  shares above the whole, gradient stops out of order, names without a row, and
  others. `Catalog.checkSemantics` takes the view's parameters for rules that
  relate settings to the data. `DataRole.Kind` has a new case `color`.
- A histogram draws from supplied bins with Vega-Lite, ECharts and Observable
  Plot (`prebinned-frequency`). The bars stand between the edges of their bins on a numeric axis. Bins that overlap, leave a
  gap or differ in width are refused, because their counts don't compare.
- Recipes can turn `#RRGGBB` into components with the `srgb` filter.
- Seven types of order and structure take data: control flow, state transition,
  sequence, entity relationship, UML class, mindmap and work breakdown, with
  Mermaid, PlantUML and Graphviz (15 recipes). The rows are links, messages,
  members or nodes with their parent. Their rules are checked, with the new
  kinds `cycle` and `unreachable`.
- Twenty more take data (23 recipes): force, circular, radial, clustered and
  rank-constrained networks, network topology, radial node tree, packed
  containment, cause and effect, swimlanes, use cases, requirements, C4 context
  and containers, component interfaces, deployment, objects, user journey,
  kanban and packet layout.
- Sixteen more take data (17 recipes): Gantt schedule, two timelines, state
  timing, commit history, C4 deployment, ArchiMate, block layout, agent
  workflow, Chen's entity relationship, port networks, linked data structures,
  Cynefin, Wardley map, Venn diagram and tournament bracket.
- Recipes for text languages have the filters `mermaid_text`, `mermaid_c4_text`,
  `plantuml_text` and `dot_string`, which keep names from being read as syntax, and `alias`,
  `endpoints` and `outline` for ids, links and trees.
- Fourteen maps take data (16 recipes): regions coloured by one value or by two
  classes, points, routes, routes with values, spikes, circles, arrows, density
  contours, hexagons, boxes, grids as cells or contours, and nearest-site areas.
  Observable Plot draws all of them; Swift-Cartography draws points and routes
  over Natural Earth's coasts and borders. Shapes come as GeoJSON on WGS 84 and
  `context.outlines` adds land below the data: nothing is looked up. A map frames
  its data, also across the 180th meridian, or shows the world, in an equal-area,
  equirectangular or orthographic projection.
- The rules of maps are checked: rings that are open, cross themselves or cross
  the 180th meridian, holes outside their shape, missing cells of a grid, route
  points that repeat or lie opposite each other, and others.
- Sixteen statistical types take data, drawn by Observable Plot: beeswarm, two
  density contours, four hexbins, stem and leaf, hypothetical outcomes, two
  regressions, streamgraph, horizon chart, sampled contours, Delaunay neighbours
  and Voronoi areas. Their rules are checked too: a line needs two values of x, a
  stream every layer at every x, folds have to reach the largest deviation, and
  distances need one unit for x and y.
- Six types that need a layout of their own take plain data: Sankey diagrams (drawn
  by ECharts), parallel sets, UpSet matrices, rainclouds, scatterplot matrices and
  sequence logos. They no longer ask for prepared coordinates, densities or
  quartiles. New rules: a flow has no way back and is conserved in the middle, a
  path keeps its weight, combinations are complete and distinct, and the shares at
  a position add up to one.
- Recipes have the filters `density`, `quantile` and `letter`, which outlines a
  capital letter to fill a box.
- Recipes for maps have the filters `geo_frame`, `geo_features`, `geo_boxes`,
  `geo_cells`, `geo_extent`, `mix` and `sqrt`.
- `Engine.language` is set for Composition, Temporal, Colour and Cartography.
- Swift-Chart-Graphics 0.1 (`swift-charts`, 133 chart types) and
  Swift-Graph-Graphics 0.1 (`graph`: indented, tidy and radial trees, mind maps)
  are linked on macOS and iOS. All of these charts and trees draw from a document;
  with the maps and the statistical types, 239 types do. Swift-Styles 0.1.1 is
  required: Swift-Chart-Graphics takes exactly that version.
- 28 types that only Swift-Chart-Graphics draws have a contract now, among them
  prepared box plots and violins, forest plots, mean and forecast bands, faceted
  charts, funnels, radial seasonal bars, a seat grid, positioned networks and
  routes, and tile grid maps. Their rules are
  checked before a projection.
- `Specimen.selector` may name a profile whose id differs from the specimen's:
  `group-interval-estimate` and `direction-bin-rose` are the second placements of
  `point-interval-estimate` and `directional-frequency-rose`.

## 0.7.0 — 2026-12-23

- Requires Swift-Liquid 4 (4.0.2 or later) and Swift-JSON 2, so a host can use
  `DiagramProjection` next to other packages on Liquid 4, such as
  Swift-Content-Collections (#17). An app that uses Swift-JSON or Swift-Liquid
  itself moves to the new major version with this update. `ExactProjectionInput`,
  `Dataset` and the precision rules behave as before, and the new versions
  change no projected source.
- Every dependency range is open up to the next major version (`from:`)
  instead of the next minor version, so new releases of the engines arrive
  without a release of this package.
- A raw Vega-Lite specification keeps the colours and font of its own
  top-level `config` and `background` under a document style, as `DiagramStyle`
  describes it; the style fills in the rest. Before, the style replaced them.
  `VegaLiteDiagramEngine(lockTheme: true)` draws as before. Projected
  specimens, requests without a style and other specifications draw the same.
  A host that stores artwork across launches discards what it stored for such
  specifications.
- Swift-Composition-Graphics 0.3.x (from 0.2.x). Composition requests and
  widgets draw pictures that the host hands over, and freeform compositions draw
  their real geometry. SVG text keeps its measured width in viewers without the
  fonts, and some theme colours have more contrast, so drawings differ from
  0.6.0. The standard registration has no pictures; a host registers
  `CompositionDiagramEngine.registrations(options:)` with its own. The API of
  this package does not change, but a package that pins
  Swift-Composition-Graphics 0.2 itself has to move to 0.3.
- Diagram Gallery and documentation site: all 87 Composition originals instead
  of 54, 1,084 examples in all.
- Recipes can use `style.gridColor` and `style.fontStack`.
- The Observable Plot recipes for the categorical heatmap and the ranked bar
  leave room for long row labels, which lost their first letters before. Drawings
  with short labels stay the same.

## 0.6.0 — 2026-12-23

- `DesignTokens` comes from Swift-Styles 0.1.x (trait `FontResolution`) instead
  of Swift-DesignTokens. `DiagramCatalog` re-exports it as before; no public
  declaration and no drawing changes. Needs Swift-DiagramKit 0.3.2 and
  Swift-Composition-Graphics 0.2.x. A package graph can't contain both token
  packages, so a host that links Swift-DesignTokens itself moves to
  Swift-Styles with this update; see [Docs/StylesMigration.md](https://github.com/ThorFuchs/Swift-Diagram-Engine/blob/0.6.0/Docs/StylesMigration.md).

## 0.5.0 — 2026-12-22

- Swift-Typography-Graphics 0.3.x (from 0.2.x): 16 of its 25 profiles draw with
  the bundled fonts (from 6), among them pangram, waterfall, type scale, Unicode
  block and coverage matrix. The API of this package does not change, but a
  package that pins Swift-Typography-Graphics 0.2 itself has to move to 0.3.
- Diagram Gallery (built from the repository, not part of the package): 1,051
  examples in twelve engines, and an overview image of every engine from CI.
- The documentation site is assembled on Linux from drawings made on macOS.
- Swift-Plot 0.1.1 and Swift-Mermaid 0.4.3 or later. Plot backgrounds fill the
  whole drawing, legend and titles included, and default box plots are grey
  instead of black. Mermaid labels in SVG stay complete when the reader's font
  is wider than the measured one.
- Mermaid: edge labels sit on the document style's background. In a dark style
  Mermaid derived black boxes for them (#27).
- Typography is no longer registered on Linux. It was listed as available there,
  but every request failed because the adapter draws no PDF on Linux. The runtime
  now reports it as unavailable with the supported platforms, as for the other
  renderers. `TypographyDiagramEngine.drawing(for:options:)` still draws SVG (#26).
- Documentation site: a page per engine with every example of the gallery app
  and its overview image, 1,051 examples on twelve engines, with links to
  their sources. The images are drawn from the documented commit during the build.

## 0.4.1 — 2026-12-22

- No change to the API or to any drawing; an update from 0.4.0 is optional.
- Documentation site (#24) with a visual gallery (#23): DocC catalogues for all
  six library products and the command line, a landing page with a quick start
  and a capability table, and a gallery that compares one dataset across
  engines, views and themes. `Scripts/Docs/site.sh` builds and checks it, the
  *Documentation site* workflow keeps a preview of every pull request and
  publishes stable releases once GitHub Pages is enabled. No engine behaviour
  changed; documentation comments no longer link to types of other modules.
- `Examples/QuickStart` and `Examples/SiteGallery`; `Scripts/CI/doc-examples.py`
  compiles every Swift example of the README and the articles.
- Merging a new `VERSION` creates the tag and the GitHub release and starts the
  documentation site (`release.yml`).

## 0.4.0 — 2026-12-22

- First tagged release. Typography specimens run on the released font stack:
  Swift-Typography 0.3.x, Swift-Typography-Graphics 0.2.x and
  Swift-DesignTokens 0.3.x (Swift-Fonts 0.3.x through Swift-Typography).
  `StandardEngines.typographyProviderVersion` is
  `swift-typography.0.3.native`, so renders keyed by it do not mix with 0.2
  output.

- Catalogue and projection for typography specimens (#10): the additive
  overlay `catalog/typography-w1` (X06 stays frozen) adds the `type-design`
  model with `typography.geometry.glyph-anatomy` and
  `typography.repertoire.glyph-grid`, the `typography-graphics` engine
  (language `typography`) and both specimens with the adapter's schemas copied
  verbatim from Swift-Typography-Graphics 9e182a5. The recipes write the
  strict request: exact face and scalars as data, specimen properties as
  given, no document style. A backend the theme does not reach
  (`ThemeReach.none`) gets projected requests without style or themed
  appearance, equal to the raw request. `SchemaValidator` supports `pattern`,
  `maxLength` and `anyOf`; recipe file names split specimen and engine at the
  last dot. `tools/validate_typography_w1.py` checks the overlay.

- `DiagramProjection`: a theme for raw sources of every backend.
  `Projector.themedRequest(_:theme:)` gives a request the theme's document
  style and appearance, and `ThemedSource` says how far a theme reaches each
  language (`ThemeReach`): the six adapters apply the document style; Observable
  Plot gets `style` (background, ink, font family and size) and the palette as
  the colour range written into its specification, and temporal graphics their
  `theme` by name, because neither applies `DiagramRequest.style`; composition
  and widget markup take only the light or dark appearance; colour specimens
  stay as they are. Settings of the source win, the theme goes on the first
  line so line numbers hold, and a source that isn't a JSON object is sent
  unchanged.

- `DiagramProjection`: recipes for seven more catalogue specimens on
  Vega-Lite, ECharts and Observable Plot: `stacked-absolute-column`,
  `vertical-category-column` and `horizontal-ranked-bar` (ranked by value,
  ties in declared order), `numeric-multiseries-line`, `zero-baseline-area`
  (linear or step), `categorical-heatmap`, and `radial-part-to-whole`
  (Vega-Lite and ECharts). `RecipeBook.bundled()` reads every recipe file in
  the bundle instead of a fixed list. The CLI's `project` takes
  `--allow-rounding <path,...>`.
- The catalogue theme is a document style too: `DiagramStyle(roles:)` maps the
  resolved DTCG roles (label font and size, label color, background, stroke,
  palette, first palette color as accent), `Projector.documentStyle(theme:)`
  gives it for raw sources next to projected specimens, and projected
  requests carry it in `DiagramRequest.style`.
- Diagrams take on the document style: the adapters map `DiagramRequest.style`
  (Swift-DiagramKit 0.3.1: font, ink, background, line and accent color, data
  palette) onto each engine. Mermaid gets a `base` theme (accent-tinted nodes,
  pie and git colors from the palette), ECharts and Vega-Lite a custom theme
  with the palette, text, axis and grid colors and the font, AntV G2 theme
  defaults in the specification, Graphviz graph, node and edge defaults after
  the opening brace, and PlantUML `skinparam` lines after `@start…`.
  Settings of the source win; parse positions refer to the source as written.
  An invalid style is `DiagramError.invalidOptions`. Requires
  Swift-DiagramKit 0.3.1.
- `DiagramEngines` links Swift-Composition-Graphics 0.1 and registers its two
  native engines: `widget` (ChatKit and chat-export widget markup, fence
  `widget`, `.widget`) and `composition` (R0 composition requests, fence
  `composition`, `.composition.json`).
- `DiagramProjection`: a recipe projects `keyed-measures/bar/grouped-column`
  onto Observable Plot (Swift-Plot specifications) as well.
- `DiagramProjection`: the first end-to-end slice from the catalogue to the
  engines. A `Projector` validates a specimen payload, fills in parameter
  defaults, resolves a DTCG theme into style roles and renders a Swift-Liquid
  recipe into a `DiagramRequest`. Recipes for `keyed-measures/bar/grouped-column`
  on Vega-Lite and ECharts; depends on Swift-Liquid 3.x.
- The engine-free core (`DiagramEngine`, `DiagramRequest`, `DiagramArtwork`,
  `DiagramError`, `DiagramLanguage`, `DiagramRegistry`) moved unchanged to
  Swift-DiagramKit 0.2, below the engines. `Diagrams` re-exports it, so
  `import Diagrams` keeps working.
- `DiagramCatalog`: the engine-independent semantic catalogue moves here from
  VizDocs. Taxonomy X06 (`model/family/profile`), 143 specimens with JSON
  Schemas, payload validation and the mapping from catalogue engines to
  `DiagramLanguage`. Its YAML sources, schemas, design contracts, notes and
  validators live in `catalog/`, `schema/`, `contracts/`, `docs/`,
  `evidence/` and `tools/`.
- Depends on Swift-DesignTokens 0.2.x for `JSONValue`, the DTCG resolver and
  the style roles.

## 0.3.0

- PlantUML: Swift-PlantUML 0.1.x is linked on macOS and iOS (`plantuml`
  fence, `.puml`, `.plantuml`, `.pu`, `.iuml` and `.wsd` files).
- Engine floors raised to the patch releases: Swift-Mermaid 0.4.1,
  Swift-ECharts 0.2.1, Swift-Vega-Lite 0.1.1 and Swift-AntV 0.1.1.

## 0.2.0

- Graphviz: Swift-GraphViz 0.1.x is linked on macOS and iOS (`dot` and
  `graphviz` fences, `.dot` and `.gv` files). Graphs are drawn for a light
  background.

## 0.1.0

- Engines: Swift-Mermaid 0.4.x, Swift-ECharts 0.2.x, Swift-Vega-Lite 0.1.x and
  Swift-AntV 0.1.x, all released versions with minor-compatible ranges.

- `Diagrams`: `DiagramLanguage`, `DiagramRequest`, `DiagramArtwork` (PDF, SVG,
  size, baseline, PNG), `DiagramError` and `DiagramDiagnostic`, the
  `DiagramEngine` protocol and the lazy `DiagramRegistry` with exact fence and
  file name lookup, caching, batches, prewarming and unloading.
- `DiagramEngines`: adapters for Swift-Mermaid, Swift-Vega-Lite, Swift-ECharts
  and Swift-AntV, and `DiagramRegistry.standard()`. Adapters for
  Swift-GraphViz and Swift-PlantUML compile once those packages are linked.
