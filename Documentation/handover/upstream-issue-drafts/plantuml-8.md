# Timing diagram: `note top of` a participant is not drawn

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
note top of V : Opens at ten
@enduml
```

Render it to SVG with `renderToString` (light mode unless the title says dark mode; dark mode with the `dark: true` option).

## Expected

A note `Opens at ten` above the Valve line.

## Actual

No error, and no note in the SVG: the text `Opens at ten` doesn't appear.
