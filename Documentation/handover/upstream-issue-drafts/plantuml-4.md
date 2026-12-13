# Dark mode: Gantt completion bars and task outline keep their light colours

## Version

PlantUML 1.2026.10, JavaScript build (`@plantuml/core` 1.2026.10 from npm), rendered to SVG with `renderToString`.

## Minimal reproduction

```plantuml
@startgantt
[Design] requires 10 days and is 40% completed
@endgantt
```

Render it to SVG with `renderToString` (light mode unless the title says dark mode; dark mode with the `dark: true` option).

## Expected

In dark mode the completed part, the remaining part and the outline of the task bar use dark-theme colours that contrast with each other and with the background.

## Actual

The completed part keeps `#E2E2F0` and the outline keeps `#181818` (invisible on a dark background); the remaining part becomes `#000000`.
