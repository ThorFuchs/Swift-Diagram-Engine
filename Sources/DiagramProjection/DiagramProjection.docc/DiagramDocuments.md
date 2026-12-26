# Diagram documents

One diagram in one JSON file: data, projection, annotations, presentation and
style, and no engine.

## Its parts

| Part | Question | Holds |
| --- | --- | --- |
| `source` | What is the data? | columns with kind, unit and order; the rows |
| `projection` | What is shown? | the diagram type, the column for each role, options |
| `annotations` | What is pointed out? | arrows with a change, lines at a mean or target |
| `presentation` | How is the drawing laid out? | size, legend, grid |
| `style` | How does it look? | the theme |

```json
{
  "version": 1,
  "source": {
    "columns": {
      "region": { "kind": "dimension", "order": ["Nord", "Süd"] },
      "channel": { "kind": "dimension", "order": ["Direkt", "Partner"] },
      "sales": { "kind": "measure", "unit": "Stück" }
    },
    "rows": [
      { "region": "Nord", "channel": "Direkt", "sales": 125 },
      { "region": "Nord", "channel": "Partner", "sales": 80 },
      { "region": "Süd", "channel": "Direkt", "sales": 60 },
      { "region": "Süd", "channel": "Partner", "sales": 0 }
    ]
  },
  "projection": {
    "type": "keyed-measures/bar/grouped-column",
    "roles": { "category": "region", "segment": "channel", "value": "sales" }
  },
  "presentation": { "width": 640, "height": 360, "legend": true },
  "style": { "theme": "editorial" }
}
```

Choose the engine when you project, so one document can be drawn by each:

```swift
import DiagramProjection

func specification(of text: String, engine: String) async throws -> String {
    let document = try DiagramDocument(parsing: text)
    return try await Projector.bundled().project(document, engine: engine).request.source
}
```

## Dimensions and measures

A dimension identifies, groups or positions the rows. A measure is a measured
quantity. The catalogue says for each role of a diagram type which one it needs
(`DataRole`). A column declared as a dimension can't fill a measure, so an
identifier made of digits is never drawn as a quantity.

A unit or an order belongs to its column. When several columns share an axis, such
as an estimate and its bounds, their units must agree.

## Options and presentation

An option changes what is computed, selected or stated, such as the bin width of a
histogram. A presentation setting changes only the drawing. If you put one in the
wrong part, the error names the right one.

An axis is never cut by itself. `valueBreak` in the presentation leaves out a stretch
of the value axis when one value dwarfs the others, and the drawing marks the cut:

```json
"presentation": { "valueBreak": { "from": 1000, "to": 47800 } }
```

`"auto"` takes the widest gap between the marks. Only columns, bars and waterfalls take a
break, because it would change the shape of a line or a share.

`dataTable` shows the numbers as a table that shares the places of the marks: below columns,
lines and areas, beside bars and dots. It replaces the legend, the names on that axis and the
numbers at the marks.

```json
"projection": { "type": "keyed-measures/bar/grouped-column", "additive": true },
"presentation": { "dataTable": { "total": true, "columns": ["stores"] } }
```

- `true` is a table without a total and without further columns.
- `total` adds the sum. The projection has to say that the values are `additive`.
- `columns` are up to six further columns of the source, with one value for each category or point.

`Specimen.Parameters.accepts` lists `dataTable`, and `dataTableTotal` where the values can have a
sum. Only Swift-Chart-Graphics draws the table: the JavaScript engines don't say where they put
a mark, so they refuse it. If the drawing is too small for the table, the chart is drawn without it.

## Annotations

An annotation points something out. An arrow goes from one data point to another, with the
change between them. Name both by the values of their columns:

```json
"annotations": [
  {
    "kind": "change",
    "from": { "year": "2021" },
    "to": { "year": "2025" },
    "show": "percent",
    "form": "angled",
    "position": "above"
  }
]
```

- `show`: `percent`, `absolute`, `both` or `annualGrowth`. The number is calculated from the
  data and never written in the document.
- `form`: `angled` for right angles, `straight` for a direct line.
- `position`: `above` the marks, or from `middle` to middle. Between pieces of stacks only `middle` works, and it is the
  default there.

A line stands at a mean, a median or a number of yours, across the whole plot:

```json
"annotations": [
  { "kind": "valueLine", "at": "mean" },
  { "kind": "valueLine", "at": 180, "label": "Target" }
]
```

With groups or several lines, `of` picks the values of a mean: `"of": { "region": "North" }`.

`Specimen.Parameters.accepts` says which types take arrows (`change`), lines (`valueLine`) and a break
(`valueBreak`). Swift-Chart-Graphics draws them. Projecting such a document onto another
engine is an error that names the engine to use; nothing is left out silently.

`additive` confirms that a measure can be added up in this grouping. It is part of
the projection, because the same measure can be additive over channels and not over
time. Leave it out while nobody has confirmed it.

## Numbers

Every digit must survive. An ordinary decimal such as 0.1 passes; a number with more
digits than the engine's number type holds is an ``ExactPayloadError``.

## Start from an example

``DiagramDocument/init(example:style:)`` writes the catalogue's example of any diagram
type as a document. ``DiagramDocument/init(_:for:)`` converts an input that already
has the form of the type's contract. On the command line:

```bash
diagram-engine document keyed-measures/bar/grouped-column > sales.json
diagram-engine project sales.json --engine vega-lite --output sales.pdf
```

The JSON Schema is `schema/diagram-document-1.schema.json` in the repository.
