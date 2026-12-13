# `<style>` colour set only inside `@media` crashes with IllegalArgumentException: null/#…

## Version

PlantUML 1.2026.10, JavaScript build (`@plantuml/core` 1.2026.10 from npm), rendered to SVG with `renderToString`.

## Minimal reproduction

```plantuml
@startuml
<style>
@media (prefers-color-scheme: dark) {
  sequenceDiagram { FontColor #FFFFFF }
}
</style>
Alice -> Bob : hi
@enduml
```

Render it to SVG with `renderToString` (light mode unless the title says dark mode; dark mode with the `dark: true` option).

## Expected

The diagram renders; in light mode the default colour is used, in dark mode `#FFFFFF`.

## Actual

The render fails with `java.lang.IllegalArgumentException: null/#FFFFFF (328)` in light and in dark mode. Both `@media dark` and `@media (prefers-color-scheme: dark)` are affected. It renders once the same property is also set for the same element outside the `@media` block (`sequenceDiagram { FontColor #000000 }`).
