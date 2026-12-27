# Writing a recipe

Add a view for a specimen and an engine.

## Overview

A ``Recipe`` is a Liquid template that writes an engine's native source. It sees
four objects: `data`, `context`, `parameters` with defaults filled in, and
`style`, the resolved ``StyleRoles``. `style` also has `gridColor`, a faint line
colour, and `fontStack`, the font family with generic fallbacks. The payload has
passed its checks before the template runs.

```swift
import DiagramCatalog
import DiagramProjection

let recipe = try Recipe(specimen: "grouped-column", engine: "vega-lite", source: """
    {
      "data": {"values": {{ data | to_json }}},
      "background": {{ style.background | to_json }},
      "mark": "bar",
      "encoding": {
        "x": {"field": "category", "type": "nominal", "sort": {{ context.categoryOrder | to_json }}},
        "xOffset": {"field": "segment", "type": "nominal"},
        "y": {"field": "value", "type": "quantitative"},
        "color": {"field": "segment", "type": "nominal"}
      }
    }
    """)

var projector = try Projector.bundled()
projector.recipes.add(recipe)   // replaces the bundled one
```

For an engine that takes no hex colours, `srgb` turns `#RRGGBB` into a value with
a space and components: `{{ row.color | srgb | to_json }}`.

A recipe for a text language escapes names with that language's filter, because
a name may hold any character:

| Filter | Use |
| --- | --- |
| `mermaid_text` | a label in Mermaid |
| `mermaid_c4_text` | a text in a Mermaid C4 diagram |
| `plantuml_text` | a name or text in PlantUML |
| `dot_string` | a Graphviz string, with its quotation marks |
| `alias: "n", names` | a short id such as `n3` for the name at that place in `names` |
| `endpoints` | every `source` and `target` of the rows once |
| `outline` | the rows of a tree, each before its children, with its `depth` |
| `walk` | the rows of a tree twice, before (`visit` is `enter`) and after (`leave`) their children |

A recipe for a map works on rows with `lon` and `lat`, with edges, or with a
GeoJSON `geometry`:

| Filter | Use |
| --- | --- |
| `geo_frame` | the part of the globe the rows cover: edges, centre, `corners`, `wide`, `crosses` |
| `geo_window` | the same for one window as it is, and `world` if it leaves nothing out |
| `geo_country` | the reference to a country in Swift-Cartography from its two-letter ISO code |
| `geo_distances: center, unit` | adds the `distance` and `bearing` from a centre to rows with `lon` and `lat` |
| `geo_circle: distance, unit` | the positions of a circle around a centre |
| `geo_features` | the rows as a GeoJSON feature collection, with every ring in the right direction |
| `geo_boxes` | adds a `geometry` to rows with `west`, `south`, `east` and `north` |
| `geo_cells: grid` | adds edges and centre to rows with `column` and `row` |
| `geo_extent` | the box around the places |

`mix: color, share` blends two colours, and `sqrt` turns an area into a radius.

A list of numbers has two filters: `density: from, to, bandwidth` gives the rows `x` and
`density` of a Gaussian estimate, and `quantile: share` the value below which that share lies.
`letter: x0, x1, y0, y1` outlines a capital letter as a GeoJSON geometry that fills this box.
`bins: 12` counts a list of numbers in about twelve bins with round borders, and `decimals: 2` writes a number with a
comma between thousands. `pack: width, height` places the rows of a tree as circles in circles.
`event_layout: laneOrder, width, height, fontSize` places events with a `date` on a time axis and finds a free place for each `label`.

In a Plot recipe, write a categorical colour as `{"value": "group", "scale": "color"}`. Plot takes a
plain `"group"` for literal colours when every name is one, such as `Red` and `Blue`.

In JSON sources, pass every value through `to_json`. It quotes and escapes, so a label with a
quotation mark cannot break the source.

## Contribute one

Bundled recipes are files named `<specimen>.<engine>.liquid` in
`Sources/DiagramProjection/Resources/Recipes`. A recipe needs a test that compares
its output with the data: every value present, in the declared order.

A bundled recipe draws every optional member of its contract, or `left-out-options.json` says why not. A test
varies each member and finds what changes nothing.
