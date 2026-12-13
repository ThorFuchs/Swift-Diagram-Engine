# Dark mode: class generic parameter box stays white, with white text

## Version

PlantUML 1.2026.10, JavaScript build (`@plantuml/core` 1.2026.10 from npm), rendered to SVG with `renderToString`.

## Minimal reproduction

```plantuml
@startuml
class Box<T>
@enduml
```

Render it to SVG with `renderToString` (light mode unless the title says dark mode; dark mode with the `dark: true` option).

## Expected

In dark mode the dashed generic box gets a dark fill (or the text stays dark), so `T` is readable.

## Actual

In dark mode the box keeps `fill="#FFFFFF"` while its text becomes `fill="#FFFFFF"`, so the parameter is invisible.
