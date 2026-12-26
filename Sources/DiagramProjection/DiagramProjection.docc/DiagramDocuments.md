# Diagram documents

One diagram in one JSON file: data, computation, projection, presentation and
style, and no engine.

## Five parts

| Part | Question | Holds |
| --- | --- | --- |
| `source` | What is the data? | columns with kind, unit and order; the rows |
| `prepare` | What is computed from it first? | steps such as counts, sums and bins; optional |
| `projection` | What is shown? | the diagram type, the column for each role, options |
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

## Compute before drawing

A histogram needs counts, a ranking needs totals. `prepare` says how they come from
the raw rows, so the document keeps the data and the way to the drawn numbers. The
roles name the computed columns:

```json
{
  "version": 1,
  "source": {
    "columns": { "minutes": { "kind": "measure", "unit": "min" } },
    "rows": [{ "minutes": 4 }, { "minutes": 7 }, { "minutes": 12 }, { "minutes": 31 }],
    "context": { "binClosure": "left-closed-right-open-last-closed", "unit": "min" }
  },
  "prepare": {
    "version": 1,
    "steps": [
      { "pivot": {
        "derive": [{ "as": "bin", "op": "bin", "column": "minutes", "width": 10, "lower": "from", "upper": "to" }],
        "groupBy": ["bin"],
        "measures": [{ "as": "trips", "op": "count" }],
        "complete": ["bin"]
      } }
    ]
  },
  "projection": {
    "type": "sample-populations/histogram/prebinned-frequency",
    "roles": { "lower": "from", "upper": "to", "count": "trips" }
  }
}
```

It is a pipeline of [Swift-Pivot](https://github.com/ThorFuchs/Swift-Pivot): `pivot`
and `statistics` definitions, each on the table of the one before. The module
`DiagramPreparation` computes it. A document that still has to be computed is refused,
never drawn from its raw rows:

```swift
import DiagramPreparation
import DiagramProjection

func histogram(of text: String) async throws -> String {
    let projector = try Projector.bundled()
    let prepared = try projector.prepare(DiagramDocument(parsing: text))
    return try await projector.project(prepared.document, engine: "vega-lite").request.source
}
```

Units travel along. Declare a unit or an order of a computed column in
`source.columns` under its new name. Facts of the computation that the diagram type
states, such as the bin closure, go to `source.context`. `PreparedDocument.computation` has the
result of each step, and every row of its table names the source rows behind it.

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

`additive` confirms that a measure can be added up in this grouping. It is part of
the projection, because the same measure can be additive over channels and not over
time. Leave it out while nobody has confirmed it.

## What an engine can't draw

A member that the chosen engine doesn't draw is an error, ``ProjectionError/optionsNotDrawn(_:)``, and names the engines
that do. Where the drawing is right without it, ``Projection/leftOut`` lists it. Ask beforehand with
``Projector/undrawnOptions(_:engine:)``. A column that no role reads is in ``ResolvedDocument/unused``.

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
