# A sort in one layer conflicts with an unset sort in another layer and falls back to alphabetical order

**Version:** Vega-Lite 6.5.0 (Vega 6.4.0)

## Minimal reproduction

A bar layer sorted by value and a text layer with its labels, a common pattern:

```json
{
  "data": {"values": [{"k": "a", "v": 1}, {"k": "b", "v": 5}, {"k": "c", "v": 3}]},
  "layer": [
    {"mark": "bar", "encoding": {
      "y": {"field": "k", "type": "nominal", "sort": "-x"},
      "x": {"field": "v", "type": "quantitative", "aggregate": "max"}}},
    {"mark": "text", "encoding": {
      "y": {"field": "k", "type": "nominal"},
      "x": {"field": "v", "type": "quantitative", "aggregate": "max"},
      "text": {"field": "k"}}}
  ]
}
```

The same happens with a sort array (`"sort": ["c", "a", "b"]`) or
`{"op": "max", "field": "v"}` in one layer.

## Expected

The bars are ordered by descending value (b, c, a). The text layer sets no
sort, so the explicit sort of the bar layer applies to the shared scale.

## Actual

The categories are alphabetical, with the warning:

```
Domains that should be unioned has conflicting sort properties. Sort will be set to true.
```

## Notes

An unset `sort` is treated as a conflicting sort rather than as "no
preference". Repeating the sort in every layer or moving the channel into the
shared `encoding` works around it.
