# Swift Diagram Gallery

[![CI](https://github.com/ThorFuchs/Swift-Diagram-Gallery/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/ThorFuchs/Swift-Diagram-Gallery/actions/workflows/ci.yml)
[![Swift 6.4](https://img.shields.io/badge/Swift-6.4-orange.svg)](https://www.swift.org)
[![Platforms](https://img.shields.io/badge/platforms-macOS%2027-lightgrey.svg)](#running-it)
[![License: Apache-2.0](https://img.shields.io/badge/license-Apache--2.0-blue.svg)](LICENSE)

A macOS 27 app that shows every engine of the Swift diagram family side by
side, drawn live on the Mac, in Liquid Glass: a gallery of examples for each
engine and a playground to write your own.

| Engine | Package | Language |
| --- | --- | --- |
| Mermaid | [Swift-Mermaid](https://github.com/ThorFuchs/Swift-Mermaid) | Mermaid |
| PlantUML | [Swift-PlantUML](https://github.com/ThorFuchs/Swift-PlantUML) | PlantUML |
| Graphviz | [Swift-GraphViz](https://github.com/ThorFuchs/Swift-GraphViz) | DOT |
| KaTeX | [Swift-KaTeX](https://github.com/ThorFuchs/Swift-KaTeX) | TeX math |
| Vega-Lite | [Swift-Vega-Lite](https://github.com/ThorFuchs/Swift-Vega-Lite) | Vega-Lite JSON |
| ECharts | [Swift-ECharts](https://github.com/ThorFuchs/Swift-ECharts) | ECharts option JSON |
| AntV G2 | [Swift-AntV](https://github.com/ThorFuchs/Swift-AntV) | G2 JSON |

Swift-GraphViz and Swift-PlantUML join the build with the first Swift-GraphViz
release, whose prebuilt bridge they download; until then the sidebar lists them
under *Coming soon*. The lines to enable are commented in `Package.swift`.

## What it does

- **Three columns.** The sidebar lists Home, the Playground and the engines,
  each with its number of examples. The middle column shows an engine's
  examples under section headings, each with a live thumbnail. The detail column
  draws the selected example large, zoomable and scrollable like Preview.
- **Live sources.** Under every drawing sits its source in the
  [Swift-Highlight](https://github.com/ThorFuchs/Swift-Highlight) code editor,
  highlighted with the engine's grammar (`mermaid`, `plantuml`, `dot`, `latex`,
  `json`). Edit it and the drawing follows a moment after you stop
  typing; when it doesn't draw, the engine's message floats over the last good
  drawing and the line it names is underlined in the editor. Reset restores the
  example.
- **Playground.** Choose an engine, start from a blank starter, an example or a
  file, and write. ⌘O opens `.mmd`, `.puml`, `.dot`/`.gv`, `.tex` and
  `.json` files; for JSON the engine is chosen from the content (Vega-Lite's
  `$schema` or `mark`, ECharts' `series`, G2's `type` and `encode`) and can be
  changed in the toolbar.
- **Copy and Save As.** Copy (⇧⌘C) puts the drawing on the pasteboard as PDF and
  PNG, with its SVG and source, so it pastes as vectors into Keynote, Pages or
  Preview. Save As writes PDF, SVG (where the engine makes one), PNG at three
  pixels per point, or the source.
- **Appearance.** Engines that have a dark theme draw for dark mode; Graphviz
  draws on a white page, and so does any example that isn't dark-safe.
- **Home.** One diagram of each engine on glass over a drifting gradient in the
  engine's colour, the gallery's numbers, and a tile per engine.
- **Menus.** ⌘1 to ⌘7 choose an engine, ⇧⌘H and ⇧⌘P open Home and the
  Playground, ⌘O opens a file.

Everything is drawn on the device. The engines bundle their JavaScript or Rust
code and fonts and make no network requests; the Xcode app is sandboxed with
access only to the files you choose.

## Running it

The gallery needs macOS 27 and Xcode 27; the engines themselves run on macOS 15
and iOS 18.

```bash
swift run diagram-gallery
```

or open `App/DiagramGallery.xcodeproj`, choose your team under Signing &
Capabilities, and run the *Diagram Gallery* scheme.

## Layout

| Path | What it is |
| --- | --- |
| `Package.swift` | The `DiagramGallery` library (the whole app), the `diagram-gallery` executable and the tests. |
| `Sources/DiagramGallery/Engine.swift` | The engines: names, colours, grammars, file types, starters. |
| `Sources/DiagramGallery/Rendering.swift` | One `draw` call over the seven packages, and one failure type with line and column. |
| `Sources/DiagramGallery/Catalogue.swift` | Reads the examples. |
| `Sources/DiagramGallery/Resources/Examples/<engine>/` | Copies of the engines' example catalogues, with `SOURCE.json`. |
| `Sources/DiagramGallery/Views/` | The split view, lists, detail, playground, home page and live canvas. |
| `Sources/DiagramGallery/Export.swift` | Copy, Save As, Open and the PNG rendering. |
| `App/` | The sandboxed Xcode app: one `@main` file around `GalleryView`. |
| `Tests/DiagramGalleryTests` | Draws every example and every starter, in light and dark, on macOS CI. |
| `Scripts/sync-examples.py`, `Scripts/example-sources.json` | Copies the engines' catalogues into the gallery. |
| `Scripts/check-examples.py` | Checks the manifests and JSON examples without building. |

## Where the examples come from

The engine repositories own the examples. Each has an `Examples/Catalog/`
folder whose `catalog.json` lists every diagram type the engine supports, each
with three examples:

- **Simple:** the smallest diagram that shows what the type is for.
- **Advanced:** a realistic case with the type's important features.
- **Showcase:** a polished, custom-styled example.

`Scripts/sync-examples.py` copies those folders into
`Sources/DiagramGallery/Resources/Examples/<engine>/` and records the repository,
ref and commit in `SOURCE.json`; the refs are in `Scripts/example-sources.json`.
The app reads only the copies and never fetches at run time. To change an
example, change it in its engine repository, then sync:

```bash
python3 Scripts/sync-examples.py                    # all engines
python3 Scripts/sync-examples.py --local katex=../Swift-KaTeX   # from a checkout
python3 Scripts/sync-examples.py --check            # is the gallery up to date?
```

`python3 Scripts/check-examples.py` checks the copies without building;
`swift test` draws every example with its engine. In the app, the middle column
shows each type with its three examples and a tier badge, and the toolbar
narrows the list to one tier.

## Related projects

The gallery is the demo app of the Swift diagram family. Each engine package
owns its examples; [Swift-Diagrams](https://github.com/ThorFuchs/Swift-Diagrams)
puts the engines behind one API.

| Package | What it is |
| --- | --- |
| [Swift-Diagrams](https://github.com/ThorFuchs/Swift-Diagrams) | One API for every engine below: a registry that finds the engine by fence or file extension, shared request, artwork and error types, and the adapters. Apps that show more than one kind of diagram depend on this. |
| [Swift-Mermaid](https://github.com/ThorFuchs/Swift-Mermaid) | Mermaid diagrams (flowcharts, sequence, class, state, Gantt and more), drawn by bundled Mermaid in offscreen WebKit. |
| [Swift-PlantUML](https://github.com/ThorFuchs/Swift-PlantUML) | PlantUML diagrams, drawn by PlantUML's JavaScript build in JavaScriptCore with Graphviz from Swift-GraphViz. |
| [Swift-GraphViz](https://github.com/ThorFuchs/Swift-GraphViz) | DOT graphs with all eight Graphviz layout engines, from a Rust port of Graphviz linked into the app. |
| [Swift-Vega-Lite](https://github.com/ThorFuchs/Swift-Vega-Lite) | Vega-Lite charts from JSON, drawn in JavaScriptCore. |
| [Swift-ECharts](https://github.com/ThorFuchs/Swift-ECharts) | Apache ECharts charts from JSON, drawn in JavaScriptCore. |
| [Swift-AntV](https://github.com/ThorFuchs/Swift-AntV) | AntV G2 charts from JSON, drawn in JavaScriptCore. |
| [Swift-VectorKit](https://github.com/ThorFuchs/Swift-VectorKit) | SVG to vector PDF and PNG without WebKit; the shared rendering core of the engines. |

Also in the gallery:

| Package | Relationship |
| --- | --- |
| [Swift-KaTeX](https://github.com/ThorFuchs/Swift-KaTeX) | TeX mathematics for SwiftUI, shown in the gallery's KaTeX section. |
| [Swift-Highlight](https://github.com/ThorFuchs/Swift-Highlight) | The code editor under every drawing, with the diagram grammars. |

## Contributing and support

Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request, ask
questions and report bugs as described in [SUPPORT.md](SUPPORT.md), and report
vulnerabilities privately as described in [SECURITY.md](SECURITY.md). Everyone
taking part follows the [Code of Conduct](CODE_OF_CONDUCT.md).

## License

Apache License 2.0. The examples are original to the Swift diagram family
repositories, which own them; see [NOTICE](NOTICE).
