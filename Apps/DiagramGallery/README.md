# Swift Diagram Gallery

The demo and showcase app of [Swift-Diagram-Engine](../../README.md): an app for
macOS 27, iOS 27 and iPadOS 27 that shows what the engine draws, live on the device, in Liquid Glass. A gallery
of examples for every engine, a playground to write your own, the engine's
catalogue projected onto every engine side by side, design-token themes that
restyle every engine they reach at once, and an engine room with every backend's
capabilities and the runtime at work.

The app lives in the engine repository and builds against the engine in the same
checkout (`path: "../.."`). It draws every diagram through the engine's
`DiagramRuntime` over its standard registry, exactly the path every other host
takes, so a change to the engine shows up here at once.

| Engine | Package | Source |
| --- | --- | --- |
| Mermaid | [Swift-Mermaid](https://github.com/ThorFuchs/Swift-Mermaid) | Mermaid |
| PlantUML | [Swift-PlantUML](https://github.com/ThorFuchs/Swift-PlantUML) | PlantUML |
| Graphviz | [Swift-GraphViz](https://github.com/ThorFuchs/Swift-GraphViz) | DOT |
| Vega-Lite | [Swift-Vega-Lite](https://github.com/ThorFuchs/Swift-Vega-Lite) | Vega-Lite JSON |
| ECharts | [Swift-ECharts](https://github.com/ThorFuchs/Swift-ECharts) | ECharts option JSON |
| AntV G2 | [Swift-AntV](https://github.com/ThorFuchs/Swift-AntV) | G2 JSON |
| Observable Plot | [Swift-Plot](https://github.com/ThorFuchs/Swift-Plot) | Plot JSON |
| Composition | [Swift-Composition-Graphics](https://github.com/ThorFuchs/Swift-Composition-Graphics) | Composition request JSON |
| Temporal | [Swift-Temporal-Graphics](https://github.com/ThorFuchs/Swift-Temporal-Graphics) | Temporal calendar JSON |
| Colour | [Swift-Color-Graphics](https://github.com/ThorFuchs/Swift-Color-Graphics) | Colour request JSON |
| Typography | [Swift-Typography-Graphics](https://github.com/ThorFuchs/Swift-Typography-Graphics) | Specimen request JSON |
| Maps | [Swift-Cartography](https://github.com/ThorFuchs/Swift-Cartography) | Map request JSON |
| Chart Graphics | [Swift-Chart-Graphics](https://github.com/ThorFuchs/Swift-Chart-Graphics) | Chart JSON: type, data, context, parameters |
| Trees | [Swift-Graph-Graphics](https://github.com/ThorFuchs/Swift-Graph-Graphics) | Tree JSON: type, rows with a parent or a path |

## What it does

- **Two entrances.** The switch at the top of the sidebar chooses between
  *Engines* (who draws it) and *Diagram Types* (what it shows). Both lead to the
  same examples, and the switch stays with the one that is open.
- **Catalogue.** Every diagram type on one page, as a drawing in the chosen
  style. Filters by question, data and engine work together and say how many types
  they leave. The search also reads the types' cards: “uneven delivery times” can
  find a type that isn't called so.
- **Cards.** A type's page shows what Swift-Diagram-Catalog says about it: the
  questions it answers, how to read it, what it shows well and hides, how it can
  mislead, what has to be computed first, and links to the types that serve another
  need better. The *Card* switch in the toolbar (⌥⌘I) hides it.
- **Advisor.** Say in your own words what you want to show. See
  [below](#the-advisor).
- **Three columns.** The sidebar lists Home, the Catalogue, the Advisor, the Playground, Your Data, Styles,
  the Engine Room and the chosen entrance. The middle column shows an engine's
  examples under section headings, or a family's types with their examples from
  every engine, each with a live thumbnail. The detail column draws the selected
  example large, zoomable and scrollable like Preview.
- **Live sources.** Under every drawing sits its source in the
  [Swift-Highlight](https://github.com/ThorFuchs/Swift-Highlight) code editor,
  highlighted with the engine's grammar (`mermaid`, `plantuml`, `dot`, `json`).
  Edit it and the drawing follows a moment after you stop typing; when it
  doesn't draw, the engine's message floats over the last good drawing and the
  line it names is underlined in the editor. Reset restores the example.
- **Diagram Types.** The engine's classification: models such as *Trees &
  Hierarchy*, their families and every type. A type's page shows the drawing of
  each engine side by side. For a type with a contract, four cards below hold the
  engine's diagram document: **Data** (columns, dimensions, measures, units, rows),
  **Projection** (which column plays which role, options), **Presentation** (size,
  legend, grid) and **Style** (the theme). Edit any of them and every engine with a
  recipe follows; copy the document for the command line or another app. A type
  that no engine draws stays in the list and says what is missing: the contract, a
  recipe, an engine or a release. New recipes, contracts and examples appear
  without a change to the app.
- **What to Show.** The same types by what a reader wants to know, such as
  *Share* (“What is the whole made of?”) or *Change*. A type can answer several
  questions. The questions come from Swift-Diagram-Catalog, and so do the common
  names that the search knows: “pie chart” finds the type the catalogue calls
  something else, and the result says so.
- **Your Data.** Starts from data instead of an example. Open a JSON file of
  rows (a `context.json` next to it comes along) or load the sample on request;
  nothing is filled in silently. The engine's `Projector.select` lists every
  specimen with a recipe as fits, needs an answer or doesn't fit, with the path
  and a possible correction for each finding. Two views (grouped and stacked
  columns to start) draw the same data side by side with the first engine this
  Mac renders; data and context are edited together below, additivity is
  confirmed in the toolbar, and switching between `editorial` and `midnight`
  changes the drawings, never the data. A failed edit keeps the last good
  drawing, marked out of date. Exports offer only what the drawing has.
- **Styles.** The design-token themes of Swift-Styles (today `editorial`
  and `midnight`), resolved by the engine into one document style: the font,
  ink, background, lines and palette, shown as tokens, and every engine's
  starter drawn with them side by side. The theme applies to the whole gallery
  (examples, thumbnails, playground, home page) through the engine's
  `ThemedSource`: Mermaid, PlantUML, Graphviz, Vega-Lite, ECharts and G2 apply
  it as a document style, Observable Plot and Temporal get it written into
  their source (what the source sets itself wins), Composition takes its light
  or dark look, and Colour specimens stay as they are. Each engine says how
  far the theme reaches it. A theme with a dark background draws dark.
  Switch with the toolbar, the Theme menu or ⌥⌘0 to ⌥⌘9. A type's page shows the
  same diagram in every theme, rounded and classic, to choose from. The choice is
  kept between launches.
- **Request inspector.** The playground and every example show the request
  the engine draws (language, appearance, chart size, style and the source as
  sent, with the theme written in where it is).
- **Engine Room.** Every backend the engine knows, from its capabilities:
  linked or not and why, engine and upstream versions, platforms, PDF and SVG,
  text or JSON sources, dark mode, document styles and the limitations each
  backend declares. Beside it the runtime's counters since launch, live:
  requests, renders, cache hits, joined renders, cancellations, cache size and
  hit rate, with a button that clears the cache. Every engine's example list
  has the same card behind its ⓘ button.
- **Playground.** Choose an engine, start from a blank starter, an example or a
  file, and write. ⌘O opens `.mmd`, `.puml`, `.dot`/`.gv` and `.json` files;
  for JSON the engine is chosen from the name (`.vl.json`, `.plot.json`,
  `.composition.json`, `.temporal.json`, `.color.json`, `.map.json`) or the content (Vega-Lite's `$schema` or `mark`, Plot's
  `marks`, a composition's `profile`, ECharts' `series`, G2's `type` and
  `encode`) and can be changed in the toolbar.
- **Select or zoom.** Native charts and graphs know their elements. On a large drawing, point at a mark for its value, click or use
  the arrow keys to select it, and copy it from its menu. The switch in the corner shows the PDF page instead, which
  zooms. Every other drawing is always the page.
- **Copy and Save As.** Copy (⇧⌘C) puts the drawing on the pasteboard as PDF and
  PNG, with its SVG and source, so it pastes as vectors into Keynote, Pages or
  Preview. Save As writes PDF, SVG, PNG at three pixels per point, or the source.
- **Appearance.** Engines that have a dark theme draw for dark mode; Graphviz,
  Colour and Maps draw on a white page, and so does any example that isn't dark-safe.
- **Home.** The banner of the engine's README, one diagram of each engine on Liquid
  Glass, a button that opens a showcase example at random, the
  gallery's numbers, and a tile per page and engine.
- **Menus.** ⌘1 to ⌘9 choose an engine, ⇧⌘H, ⇧⌘L, ⇧⌘A, ⇧⌘P, ⇧⌘D, ⇧⌘K, ⇧⌘Y and ⇧⌘E open
  Home, the Catalogue, the Advisor, the Playground, Your Data, Diagram Types, Styles and the Engine Room, ⌥⌘0 to ⌥⌘9
  choose the theme, ⌘O opens a file.

Everything is drawn on the device. The engines bundle their JavaScript or Rust
code and fonts and make no network requests; the Xcode app is sandboxed with
access only to the files you choose. Its sandbox allows outgoing connections, because
WebKit, which runs the JavaScript of some engines, doesn't start without them. Only a question to the advisor can leave the
Mac, and only with Private Cloud Compute.

## The advisor

The advisor recommends diagram types with Apple's Foundation Models framework.
There is no index and no embedding, because the catalogue fits into the prompt:

1. The model reads a JSON summary of all types (purpose, answers and common
   names, about 24,000 tokens by a cautious estimate) and picks a longlist of six to ten.
   If that is too long, each type keeps only the first question it answers, about 21,000 tokens.
2. It reads the full cards of those, with the data each needs, and recommends up
   to three: why, which data goes where, and what to look out for.

A model with a smaller context first picks two of the catalogue's reader
questions, such as a share or a flow, and then reads the types
that answer it, in as many parts as it needs. Every name a model gives is looked up in the
catalogue, so the advisor never shows a type that doesn't exist.

| Model | Context | Needs |
| --- | --- | --- |
| Private Cloud Compute | 32K tokens, with reasoning | Network, an entitlement from Apple, a daily limit per person |
| On This Mac | 4K or 8K tokens | Apple Intelligence; works offline |

*Best Available* takes Private Cloud Compute where it is ready and falls back to
the model on the Mac if the server can't be reached.

`swift run` always uses the model on the Mac, because a command-line build has no
entitlement. For Private Cloud Compute in the Xcode app:

1. [Request the entitlement](https://developer.apple.com/private-cloud-compute/). It
   is for members of the App Store Small Business Program whose apps have fewer
   than two million first-time downloads.
2. Once Apple has assigned it to your account, create `App/Signing.local.xcconfig`,
   which Git ignores, with your team and the entitlements:

   ```
   DEVELOPMENT_TEAM = <team ID>
   CODE_SIGN_ENTITLEMENTS = PrivateCloudCompute.entitlements
   ```

3. Open the project in Xcode, signed in with that account, and run the app. If signing
   doesn't find the entitlement, Xcode's list of your team's capabilities is older than
   Apple's approval: Xcode loads a new one when `capabilities-*-bundle.json` in
   `~/Library/Developer/Xcode/UserData/Capabilities` is moved away and the project is
   opened again. A build in Terminal doesn't load it.

Without that file the app builds without the entitlement, as signing would fail for
accounts that don't have it. The app checks its own signature before it offers the
model: without the entitlement, the framework ends an app at its first prompt.

The logic is in the target `DiagramAdvisor`, which knows no engine and no view.
`DIAGRAM_ADVISOR_LIVE=1 swift test --filter AdvisorDeskTests` asks a real model ten
questions and checks that a suitable type is among those recommended. With the
model of macOS 27.3 on a Mac, nine of ten passed in each of three runs, in 11 to 32 seconds
a question. Reporting lines remain weak: a responsibility matrix often comes
before the tree.

## Running it

The gallery needs macOS 27, iOS 27 or iPadOS 27, and Xcode 27; the engine itself runs on macOS 15,
iOS 18 and visionOS 2.

```bash
cd Apps/DiagramGallery
swift run diagram-gallery
```

or open `Apps/DiagramGallery/App/DiagramGallery.xcodeproj`, choose your team
under Signing & Capabilities, and run the *Diagram Gallery* scheme on the Mac, an
iPhone, an iPad or a simulator.

On an iPhone the pages lie in one stack behind the sidebar, and what stands beside
a page on the Mac opens as a sheet with *Controls*. *Save As* is *Share* there, and
the advisor offers only the model on the device, because an app on iOS can't check
its own entitlement for Private Cloud Compute.

### Overview images

```bash
swift run diagram-gallery-overview                    # overview/<engine>.jpg for all engines
swift run diagram-gallery-overview --out ~/Desktop/sheets mermaid map
```

writes one contact sheet per engine with every example of its catalogue, drawn by
the engine. An example that doesn't draw is noted in its field and fails the
command. Every CI run builds the sheets of all engines from the drawings its tests
made and keeps them as the artifact `engine-overviews` of the *CI* run, so new
examples and engine versions appear in them without further steps.

## Layout

| Path | What it is |
| --- | --- |
| `Package.swift` | The `DiagramGallery` library (the whole app), the `diagram-gallery` executable and the tests, on the engine at `../..`. |
| `Sources/DiagramGallery/Engine.swift` | The engines as the gallery shows them: names, colours, grammars, file types, starters, and their engine language. |
| `Sources/DiagramGallery/Rendering.swift` | The gallery's `DiagramRuntime` and one failure type with line and column. |
| `Sources/DiagramGallery/DocumentLook.swift` | A design-token theme resolved into the document style every request carries. |
| `Sources/DiagramGallery/Catalogue.swift` | Reads the examples. |
| `Sources/DiagramGallery/DiagramTypes.swift` | The classification with each type's examples, engines and gaps, and the controls for its parameters. |
| `Sources/DiagramAdvisor/` | The advisor: the catalogue as a prompt, the steps, and Apple's two models. |
| `Sources/DiagramGallery/CatalogueKnowledge.swift` | The cards, for the type pages and the search, and the catalogue's filter. |
| `Sources/DiagramGallery/ProjectionShowcase.swift` | The diagram documents, their edits and their projection. |
| `Sources/DiagramGallery/Resources/Examples/<engine>/` | Copies of the engines' example catalogues, with `SOURCE.json`. |
| `Sources/DiagramGallery/Views/` | The split view, lists, detail, playground, diagram types, styles, engine room, home page and live canvas. |
| `Sources/DiagramGallery/Export.swift` | Copy, Save As, Open and the PNG rendering. |
| `Sources/DiagramGallery/Overview.swift`, `Sources/DiagramGalleryOverview/` | The overview images and their command. |
| `App/` | The sandboxed Xcode app for Mac, iPhone and iPad: one `@main` file around `GalleryView`, and its Liquid Glass app icon (`AppIcon.icon`, two glass layers from Icon Composer's format). |
| `Tests/DiagramGalleryTests` | Draws every example, every starter (in both appearances and every theme) and every diagram document on macOS CI. |
| `Scripts/sync-examples.py`, `Scripts/example-sources.json` | Copies the catalogues of the eight engines that keep `Examples/Catalog`. |
| `Scripts/import-native-examples.py` | Builds the Composition, Colour and Maps examples from those engines' released tags. |
| `Scripts/check-examples.py` | Checks the manifests and JSON examples without building. |

## Where the examples come from

The engine repositories own the examples. Mermaid, PlantUML, Graphviz,
Vega-Lite, ECharts, AntV G2, Observable Plot and Typography each have an
`Examples/Catalog/` folder whose `catalog.json` lists every diagram type the
engine supports, each with three examples:

- **Simple:** the smallest diagram that shows what the type is for.
- **Advanced:** a realistic case with the type's important features.
- **Showcase:** a polished, custom-styled example.

After these a type can list **variations**: other forms of the same type, such
as a waterfall or a population pyramid under Bar. They carry no tier, come last
in their section and are hidden while the list is narrowed to one tier.

| Engine | Types | Examples |
| --- | --- | --- |
| Mermaid | 32 | 120 |
| PlantUML | 24 | 98 |
| Graphviz | 15 | 68 |
| Vega-Lite | 21 | 122 |
| ECharts | 26 | 161 |
| AntV G2 | 32 | 142 |
| Observable Plot | 25 | 129 |
| Typography | 15 | 59 |

All of them are written by us with invented data. The galleries on the upstream
websites only served as a list of forms to cover.

`Scripts/sync-examples.py` copies those folders into
`Sources/DiagramGallery/Resources/Examples/<engine>/` and records the repository,
ref and commit in `SOURCE.json`; the refs are in `Scripts/example-sources.json`.
The native engines keep their examples in their own formats, and
`Scripts/import-native-examples.py` reads them at the tag the engine pins and
writes the gallery's manifests:

- Swift-Composition-Graphics 0.3.0: all 87 R0 specimens, 29 profiles in three
  tiers each. Twenty of them name a picture. The engine never opens a file, so
  the gallery reads the two sample files listed in `composition/assets.json`
  from its bundle and hands them over (`CompositionAssets.swift`).
- Swift-Color-Graphics 0.1.0: the R1 specimens, all 15 profiles in three tiers,
  each written as a `*.color.json` document with the swatches, role schemas,
  role modes and images its request names, plus the CSS named-colour examples
  (CG04) bound to the built-in catalogue.
- Swift-Cartography 0.4.0: the map declarations of SC05 to SC09 and the
  engine's own `*.map.json` examples, with route inputs merged into the
  document, in five sections (35 maps).
- Swift-Chart-Graphics 0.3.0: the contract example of each of its 136 charts
  that need no picture.

The five trees for Swift-Graph-Graphics are written for the gallery.

Swift-Temporal-Graphics 0.1.0 ships one example per profile for six of its ten
profiles; the gallery adds documents for the other four (multi-month,
half-year, day folio and week strip, horizontal and vertical) and a leap year,
so every profile of the `temporal` language is shown. Release 0.2.0 adds the
month and year sheets (`calendar.sheet-month`, `calendar.sheet-year`), copied
from its own examples into a Sheets section. The app reads only the
copies and never fetches at run time.

```bash
python3 Scripts/sync-examples.py                     # the catalogue engines
python3 Scripts/sync-examples.py --local mermaid=../../../Swift-Mermaid   # from a checkout
python3 Scripts/sync-examples.py --check             # is the gallery up to date?
python3 Scripts/import-native-examples.py            # Composition, Colour and Maps
```

A new example also needs a row in `catalog/examples/example-types.tsv` at the
repository's root, which names the diagram type it shows.

`python3 Scripts/check-examples.py` checks the copies without building;
`swift test --no-parallel` draws every example through the engine.

## License

Apache License 2.0, like the rest of the repository. The examples are original
to the Swift diagram family repositories, which own them; see [NOTICE](NOTICE).
