# `{"repeat": "column"}` in a repeated view's `title` renders no title and gives no warning

**Version:** Vega-Lite 6.5.0 (Vega 6.4.0)

## Minimal reproduction

```json
{
  "data": {"values": [{"a": 1, "b": 2}, {"a": 2, "b": 1}]},
  "repeat": {"column": ["a", "b"]},
  "spec": {
    "title": {"text": {"repeat": "column"}},
    "mark": "point",
    "encoding": {"x": {"field": {"repeat": "column"}, "type": "quantitative"}}
  }
}
```

`"title": {"repeat": "column"}` behaves the same.

## Expected

Each repeated view is titled with its repeated field ("a", "b"), the way
`{"repeat": ...}` is replaced in field definitions. If repeat references aren't
meant to be supported in titles, a warning or a schema error saying so.

## Actual

The views render without any title, and no warning is logged.
