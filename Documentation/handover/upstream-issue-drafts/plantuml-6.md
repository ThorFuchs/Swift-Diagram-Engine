# Dark mode: timing diagram highlight caption stays black on the dark highlight

## Version

PlantUML 1.2026.10, JavaScript build (`@plantuml/core` 1.2026.10 from npm), rendered to SVG with `renderToString`.

## Minimal reproduction

```plantuml
@startuml
robust "Valve" as V
@0
V is Closed
@10
V is Open
highlight 2 to 8 : Warm-up
@enduml
```

Render it to SVG with `renderToString` (light mode unless the title says dark mode; dark mode with the `dark: true` option).

## Expected

In dark mode the caption `Warm-up` uses the dark-theme font colour.

## Actual

The highlight becomes `#111111` but the caption keeps `fill="#000000"`, black on near-black.
