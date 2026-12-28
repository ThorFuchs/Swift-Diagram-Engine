# Changelog

## Unreleased

- **iPhone and iPad:** the same app runs on iOS 27 and iPadOS 27. Pages stack where there is one column, drawings go
  to other apps through the share sheet, and the advisor uses the model on the device.
- **Catalogue:** every diagram type on one page, as a drawing in the chosen
  style. Filters by question, data and engine work together, and the search also
  reads the types' cards, so the words of a question find a type.
- **Cards:** a type's page shows its card from Swift-Diagram-Catalog: what it
  answers, how to read it, what it hides, how it can mislead, and links to the
  types that serve another need better. A switch hides it. It replaces the two
  lines *Use it when* and *Choose another when*.
- **Styles** on every type's page: the same diagram in every theme, rounded and
  classic, to choose from. The theme menu is on every page with drawings, and the
  choice is kept between launches.
- **Home** opens with the banner of the engine's README, in light and dark, and
  stands on the system background in the banner's green. The gradient is gone, and
  Liquid Glass is where there is something to click.
- **Advisor:** say what you want to show, and one of Apple's foundation models
  recommends up to three types with reasons. It reads the catalogue itself: a
  summary of all types, then the full cards of a longlist. It takes Private Cloud
  Compute where the app has Apple's entitlement, or else the model on this Mac.
- The Xcode app takes its team and Apple's entitlement from a local file that Git
  ignores, and may open outgoing connections, without which WebKit doesn't start in
  the sandbox and Mermaid drew nothing.
- Themes draw in the rounded look. *Rounded* or *Classic* next to the theme
  switches all engines, on the pages, in the menu and for your own data.
- A second entrance: the switch at the top of the sidebar chooses between the
  engines and the diagram types. Models open to their families; a family lists
  its types with the examples of every engine. All 1,222 examples are in both.
- A type's page shows the drawing of each engine side by side, and its diagram
  document in four cards: data, projection, presentation and style. A type that
  isn't drawn yet says what is missing. The page replaces *Projections*.

- Two engines more: Swift Charts with the 133 charts of Swift-Chart-Graphics
  0.1.0, and Trees with five trees and mind maps by Swift-Graph-Graphics.
- Composition shows all 87 originals of Swift-Composition-Graphics 0.3.0 in 29
  design profiles, from 54 in 18: pictures, figure grids, profile sheets,
  dashboards and freeform boards are new. The gallery hands the two sample
  pictures to the engine.
- Overview images: `swift run diagram-gallery-overview` writes one JPEG per
  engine with every example of its catalogue. CI keeps them as the artifact
  `engine-overviews`.
- Many more examples: 1,051 in twelve engines, from 611. Mermaid has 120,
  PlantUML 98, Graphviz 68, Vega-Lite 122, ECharts 161, AntV G2 142 (with
  funnel and candlestick as new types), Observable Plot 129 in 25 types (from
  12 files without sections), Typography 59 in 15 types (from 4) and Maps 35.
- A diagram type can list variations after its three tiers: other forms of the
  type, without a tier. `sync-examples.py` and `check-examples.py` accept them.
- Plot and Typography are copied from their repositories' `Examples/Catalog`
  like the other engines; `import-native-examples.py` no longer builds Plot.
- Every engine is shown in full: Colour has all 15 profiles of
  Swift-Color-Graphics 0.1.0 in three tiers (45 specimens) plus the CSS
  named-colour examples (49, from 5); Maps has the declarations of
  Swift-Cartography 0.4.0 in five sections (34, from 9); Temporal shows all
  ten calendar profiles (12, from 6). `import-native-examples.py` builds
  Colour and Maps from the engines' tags.
- A Liquid Glass app icon (`App/DiagramGallery/AppIcon.icon`) for the Xcode
  app: a bar chart over a small graph, as two glass layers.
- Home: a tile for Your Data, and the theme stat and Styles tile name the
  engines a theme reaches instead of a fixed six.

- Themes reach nine of the ten engines: Observable Plot and Temporal get the
  theme written into their source by the engine's `ThemedSource`, Composition
  takes the theme's light or dark look. Badges on the Styles page, the theme
  menus and the Engine Room say how far a theme reaches each engine.
- A request inspector in the playground and the example detail shows the
  request as the engine gets it, themed source included.

- Styles: the engine's design-token themes as one switch for the whole
  gallery. Each theme is resolved into the document style that every request
  carries, so Mermaid, PlantUML, Graphviz, Vega-Lite, ECharts and G2 take on
  its font, ink, lines, background and palette, and a dark theme draws them
  dark. The Styles page shows the resolved tokens and every engine's starter
  under the theme; the example detail and the playground have a Theme menu,
  and the Theme menu in the menu bar has ⌥⌘0 to ⌥⌘9.
- Engine Room: every backend's capabilities (linked or why not, engine and
  upstream versions, platforms, outputs, source format, dark mode, document
  styles, limitations) beside the runtime's live counters and cache. Each
  engine's example list shows the same card behind an ⓘ button.
- Projections show the source each recipe projected, and name every
  catalogue engine by the gallery's engine.
- Home: tiles for Styles and the Engine Room, the number of specimens and
  themes, and Surprise Me, which opens a showcase example at random.

- The gallery moved into the Swift-Diagram-Engine repository as its demo and
  showcase app (`Apps/DiagramGallery`, history kept). It builds against the
  engine in the same checkout and draws every diagram through the engine's
  `DiagramRuntime` over its standard registry instead of calling the
  engine packages itself.
- Engines: Mermaid, PlantUML, Graphviz, Vega-Lite, ECharts, AntV G2, and now
  Observable Plot (12 examples from Swift-Plot 0.1.0) and Composition (54
  requests in 18 design profiles from Swift-Composition-Graphics 0.1.0).
- Projections: the engine's catalogue specimens with a Liquid recipe, one
  payload drawn by every engine with a recipe side by side, with an editable
  payload and the design-token themes.
- KaTeX left the diagram gallery: TeX mathematics belongs to the math engine
  and its gallery.

- First version: a three-column macOS 27 gallery of the Swift diagram family
  with Liquid Glass, live thumbnails and drawings, editable sources in the
  Swift-Highlight editor with error lines underlined, a playground for every
  engine, Open, Copy (PDF, PNG, SVG and source) and Save As (PDF, SVG, PNG,
  source), and a sandboxed Xcode app.
- Engines: Mermaid, KaTeX, Vega-Lite, ECharts and AntV G2. Graphviz and
  PlantUML follow with the first Swift-GraphViz release.
