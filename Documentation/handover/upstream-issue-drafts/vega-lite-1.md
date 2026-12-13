# Layered charts drop a `median` sort when another layer uses the same field without a sort

**Version:** Vega-Lite 6.5.0 (Vega 6.4.0)

## Minimal reproduction

```json
{
  "data": {"values": [{"k": "a", "v": 9}, {"k": "b", "v": 5}, {"k": "c", "v": 3}]},
  "layer": [
    {"mark": "point", "encoding": {
      "y": {"field": "k", "type": "nominal", "sort": {"op": "median", "field": "v"}},
      "x": {"field": "v", "type": "quantitative"}}},
    {"mark": "tick", "encoding": {
      "y": {"field": "k", "type": "nominal"},
      "x": {"field": "v", "type": "quantitative"}}}
  ]
}
```

## Expected

The y categories are ordered by the median of `v` (c, b, a), as they are when
the same encoding is in a single view, or when both layers carry the same sort.
The second layer has no sort of its own, so there is nothing to conflict with.

## Actual

The sort is dropped and the categories are alphabetical, with the warning:

```
Dropping sort property {"field":"v","op":"median"} as unioned domains only support boolean or op "count", "min", and "max".
```

## Notes

A layer that leaves `sort` unset could adopt the sort of the layer that sets
it, instead of forcing a union of the two domains. Moving the encoding to the
shared top-level `encoding`, or repeating the sort in every layer, works around
it.
