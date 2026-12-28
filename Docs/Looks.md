# The rounded and the classic look

A theme such as `editorial` or `midnight` says light or dark. A profile of
Swift-Styles says how the diagram is built. There are two:

| Profile | Look |
|---|---|
| `diagram-rounded-v1` | The default. Rounded marks, small gaps, a light gradient, nodes without a hard border, the system colours that Apple publishes, Inter. |
| `diagram-v1` | The classic look: square corners, flat colours, outlined nodes, Source Sans 3. |

```swift
let projector = try Projector.bundled()                  // rounded
let classic = try Projector.bundled(profile: .v1)        // classic for everything

// For one request or one document, next to the theme:
theme: ["theme": "midnight", "profile": "diagram-v1"]
```

The profile sets colours, corners and font. How a native chart, a board, a Gantt chart
or a table is arranged does not depend on it: values stand at the marks, axes are
quiet and names stand beside their series in both looks, since Swift-Chart-Graphics 0.8
and Swift-Composition-Graphics 0.10.

In a diagram document, `style` takes the same two members. The command line has
`--profile diagram-v1`, and a native chart takes `"profile"` in its source.

## The notebook look

A theme can also be drawn as in a notebook, with wavering lines, hatched areas and the
system's handwriting font, Noteworthy. It goes with both profiles:

```swift
theme: ["theme": "editorial", "look": "notebook"]

// Or for a request of your own, without a theme:
var style = DiagramStyle()
style.look = .notebook
```

A document takes `"look": "notebook"` in its `style`, and the command line `--look notebook`.

- Mermaid, PlantUML, Vega-Lite, ECharts, AntV G2 and Observable Plot draw it. Every other
  engine draws the theme with exact lines, and `Projection.leftOut` names the engines that can.
- The colours are those of the theme. There are no gradients, because only plain colours are hatched. In Vega-Lite and
  ECharts, marks that touch have their drawn outlines instead of a gap.
- Mermaid, Vega-Lite and ECharts take a `fontFamily` that you set in the style instead of the handwriting.
- Drawings with many fill colours or detailed outlines, such as heat maps, large maps and dense contours, keep plain
  areas. So do colours that hardly differ from the paper, and drawings with words as light or as dark as the paper,
  which need the area behind them. Areas side by side are all hatched or all plain. Dark themes are hatched too.

## The rules

- What the source says itself wins: its own radius, border, colour or gradient.
- A gap stands only between marks that touch.
- A gradient lies only on colours of categories and of single measures. A colour
  that stands for a number stays flat, so it still matches its scale.
- The ends of a mark stay on their values, and lines are not smoothed.
- A raw source without a theme keeps the look of its engine. Only native charts
  draw rounded without being asked, because they have no other look of their own.

## What each engine takes

| Engine | Corners | Gaps | Gradient | Nodes |
|---|---|---|---|---|
| Swift-Chart-Graphics | yes | yes, exact | yes | – |
| Swift-Graph-Graphics | – | – | only from a style of your own | filled, without a border |
| Swift-Cartography | – | – | only from a style of your own | – |
| ECharts, Vega-Lite, AntV G2 | yes | yes | yes, and patterns from a style of your own | – |
| Observable Plot | yes | yes | only from a style of your own | – |
| Widgets and compositions | yes | yes | yes | – |
| Calendars and clocks | yes | – | no | – |
| Mermaid | flowcharts and blocks | – | no | filled, with a fine border |
| PlantUML, Graphviz | yes | – | only from a style of your own | filled, with a fine border |

- Mermaid, PlantUML and Graphviz draw more with the border of a node than its
  outline: rows of tables, stick figures, the lines of trees. So they keep a
  fine one in a colour between the fill and the accent.
- ECharts, Vega-Lite, G2 and Plot take the `fills` of the palette and the `marks` of a document style. A fill lies
  on areas in a colour of the palette, whether the engine or the source chose it, and on their keys in a legend.
  Lines, points, text and colours that stand for a number stay plain, as do the layers of a horizon chart. Tints that an engine mixes itself, as for the
  inner levels of a treemap, stay plain too.
- PlantUML and Graphviz take the `fillStyle` of `node` and `group`, where the words on it stay readable. Cells of a
  table in a node follow their own colour.
- In ECharts, G2 and Plot a gap also takes its half at the outer ends of a stack
  (1.25 px). In Vega-Lite the gap is a stroke in the colour of the background.
- A box in a flowchart that you write in Mermaid keeps the corners of its brackets: `A[Draft]` is square and
  `A(Draft)` is rounded. Flowcharts and blocks drawn from a document have rounded boxes.
- Mermaid's classes, entities, states and requirements stay square, because
  Mermaid has no setting for them. Its C4, packet, architecture and event model
  diagrams, and nwdiag, Gantt, Archimate and regular expressions in PlantUML,
  have fixed colours.
- Calendars and clocks take the themes `rounded` and `rounded-midnight` of
  Swift-Temporal-Graphics. A document that names a `theme` keeps it.
  Tokens of your own go to them as the document style and appearance of the
  request.
- Native charts take the document style of a request, with its gradients, patterns and shape of marks, when their source
  names no `theme`. Tokens of your own reach them the same way. Text sizes stay with the profile.
- Widgets and compositions take the colours, the gradients and the patterns of
  the document style, and its font when it is Source Sans 3 or Inter. With any other font they
  keep Source Sans 3. They draw rounded when the request has a style
  of the rounded profile. On visionOS they stay classic, because the pack with Inter is
  linked for macOS and iOS only.
- Graphs take the gradient or pattern of a part, `fillStyle` of `node` and
  `group`. Where a word would be harder to read on it, the plain colour stays.
  In the rounded look groups are pale areas without a border, and the names of groups and links are quiet.
  Long names break into lines. A process without a `direction` runs the way that fits a page.
- Maps take the colours of the document style: land, water, borders, names,
  political classes and the scales of data. The `fills` of its palette lie on
  classes and named areas, never on a colour that stands for a number. A theme,
  a layer style or a colour in the map itself wins. Names keep Fira Sans.
- Drawings of colours and typefaces take the background, the text colour and the
  lines of the document style, typefaces its accent and palette too. The colours
  and faces that they show are data and stay.

## Contrast

Four of the eight colours of the rounded light palette have less than 3 to 1 on
white: green, orange and turquoise about 2.2, yellow 1.5. On the dark background
all eight have at least 4.6, and the three classic colours at least 4.4 in both
themes. Use the classic look, or labels on the marks, where the colour alone has
to tell series apart.

## Fonts

Native charts, calendars and compositions draw Inter, and on macOS the package links the pack that holds it
(`FontPackSans` of Swift-Fonts, about 18 MB). The web engines name Inter in their
SVG. ECharts, Vega-Lite, Plot and Graphviz also draw the font of a style in the PDF when the system has it or the
app has registered it, and mostly the system font otherwise. The PDF of Mermaid does so with an installed font. G2 and PlantUML keep the font that they bundle.
