# Regex diagram: named groups keep a light background in dark mode, and their label is drawn outside the image

## Version

PlantUML 1.2026.10, JavaScript build (`@plantuml/core` 1.2026.10 from npm), rendered to SVG with `renderToString`.

## Minimal reproduction

```plantuml
@startregex
(?<year>\d{4})-(?<month>\d{2})
@endregex
```

Render it to SVG with `renderToString` (light mode unless the title says dark mode; dark mode with the `dark: true` option).

## Expected

In dark mode the group box and its name label get a dark fill (or keep dark text). The group name label lies inside the SVG's viewBox.

## Actual

In dark mode the group box and label keep `fill="#E8E8FF"` while the text inside becomes `#FFFFFF`. In both modes the label rectangle is at `y="-10.64"`, above the viewBox, so the top of the group name is cut off when the regex has no title.
