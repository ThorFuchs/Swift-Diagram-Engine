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

Pass every value through `to_json`. It quotes and escapes, so a label with a
quotation mark cannot break the source.

## Contribute one

Bundled recipes are files named `<specimen>.<engine>.liquid` in
`Sources/DiagramProjection/Resources/Recipes`. A recipe needs a test that compares
its output with the data: every value present, in the declared order.
