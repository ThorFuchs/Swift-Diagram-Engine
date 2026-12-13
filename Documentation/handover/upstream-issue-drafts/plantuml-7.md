# Chart: `orientation horizontal` replaces the category names with numbers

## Version

PlantUML 1.2026.10, JavaScript build (`@plantuml/core` 1.2026.10 from npm), rendered to SVG with `renderToString`.

## Minimal reproduction

```plantuml
@startchart
orientation horizontal
h-axis [Red, Green, Blue]
v-axis 0 --> 10
bar "Count" [3, 7, 5]
@endchart
```

Render it to SVG with `renderToString` (light mode unless the title says dark mode; dark mode with the `dark: true` option).

## Expected

Horizontal bars labelled Red, Green and Blue, with a 0–10 value axis.

## Actual

The category axis reads 1, 2, 3 and the value axis 0–100; without `orientation horizontal` the same chart is labelled Red, Green, Blue and 0–10.
