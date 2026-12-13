# Swift Diagram Gallery

A macOS 27 app that shows every engine of the Swift diagram family side by
side, drawn live on the Mac, in Liquid Glass: a gallery of examples for each
engine and a playground to write your own.

| Engine | Package | Language |
| --- | --- | --- |
| Mermaid | [Swift-Mermaid](https://github.com/ThorFuchs/Swift-Mermaid) | Mermaid |
| PlantUML | [Swift-PlantUML](https://github.com/ThorFuchs/Swift-PlantUML) | PlantUML |
| Graphviz | [Swift-GraphViz](https://github.com/ThorFuchs/Swift-GraphViz) | DOT |
| Typst | [Swift-Typst](https://github.com/ThorFuchs/Swift-Typst) | Typst markup |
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
  highlighted with the engine's grammar (`mermaid`, `plantuml`, `dot`, `typst`,
  `latex`, `json`). Edit it and the drawing follows a moment after you stop
  typing; when it doesn't draw, the engine's message floats over the last good
  drawing and the line it names is underlined in the editor. Reset restores the
  example.
- **Playground.** Choose an engine, start from a blank starter, an example or a
  file, and write. ⌘O opens `.mmd`, `.puml`, `.dot`/`.gv`, `.typ`, `.tex` and
  `.json` files; for JSON the engine is chosen from the content (Vega-Lite's
  `$schema` or `mark`, ECharts' `series`, G2's `type` and `encode`) and can be
  changed in the toolbar.
- **Copy and Save As.** Copy (⇧⌘C) puts the drawing on the pasteboard as PDF and
  PNG, with its SVG and source, so it pastes as vectors into Keynote, Pages or
  Preview. Save As writes PDF, SVG (where the engine makes one), PNG at three
  pixels per point, or the source.
- **Appearance.** Engines that have a dark theme draw for dark mode; Graphviz
  and Typst draw on a white page.
- **Home.** One diagram of each engine on glass over a drifting gradient in the
  engine's colour, the gallery's numbers, and a tile per engine.
- **Menus.** ⌘1 to ⌘8 choose an engine, ⇧⌘H and ⇧⌘P open Home and the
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
| `Sources/DiagramGallery/Rendering.swift` | One `draw` call over the eight packages, and one failure type with line and column. |
| `Sources/DiagramGallery/Catalogue.swift` | Reads the examples. |
| `Sources/DiagramGallery/Resources/Examples/<engine>/` | The example sources and `sections.json`, which lists them under headings. |
| `Sources/DiagramGallery/Views/` | The split view, lists, detail, playground, home page and live canvas. |
| `Sources/DiagramGallery/Export.swift` | Copy, Save As, Open and the PNG rendering. |
| `App/` | The sandboxed Xcode app: one `@main` file around `GalleryView`. |
| `Tests/DiagramGalleryTests` | Draws every example and every starter, in light and dark, on macOS CI. |
| `Scripts/check-examples.py` | Checks the manifests and JSON examples without building. |

## Adding an example

Put the source file in `Sources/DiagramGallery/Resources/Examples/<engine>/` and
list it in that folder's `sections.json`:

```json
{"sections": [{"title": "Flows and processes", "symbol": "point.3.connected.trianglepath.dotted",
  "examples": [{"file": "flowchart.mmd", "title": "From idea to impact", "summary": "Give a good idea somewhere to go."}]}]}
```

`python3 Scripts/check-examples.py` checks the manifests; `swift test` draws
every example with its engine.

## License

Apache License 2.0. The examples are original to the Swift diagram family
repositories; see [NOTICE](NOTICE).
