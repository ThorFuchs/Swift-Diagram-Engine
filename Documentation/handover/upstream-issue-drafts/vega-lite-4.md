# Box plot whisker ticks are always black: `config.boxplot.ticks.color` and the mark's `color` are ignored

**Version:** Vega-Lite 6.5.0 (Vega 6.4.0)

## Minimal reproduction

```json
{
  "config": {"boxplot": {"ticks": {"color": "red"}}},
  "data": {"values": [{"v": 1}, {"v": 4}, {"v": 6}, {"v": 9}, {"v": 30}]},
  "mark": "boxplot",
  "encoding": {"y": {"field": "v", "type": "quantitative"}}
}
```

Likewise `"mark": {"type": "boxplot", "ticks": true, "color": "red"}`.

## Expected

The whisker ticks are red, as the part configuration (and, for the second
case, the composite mark's color) asks. A dark theme can then set a light tick
color in `config`.

## Actual

The compiled Vega marks for the ticks have `"fill": {"value": "black"}`. The
tick part's mark definition hard-codes `color: "black"`, and it is spread after
the part config and the composite mark's `color`, so only an explicit
`"ticks": {"color": ...}` on each mark changes it.

Also, setting `config.boxplot.ticks` to an object (to style ticks) turns ticks
on for every box plot, so the config can't be used to style ticks only for the
box plots that enable them.
