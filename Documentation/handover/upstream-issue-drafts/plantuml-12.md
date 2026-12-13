# Style selectors: deployment, IE and Chen diagrams use unexpected diagram names

## Version

PlantUML 1.2026.10, JavaScript build (`@plantuml/core` 1.2026.10 from npm), rendered to SVG with `renderToString`.

## Minimal reproduction

```plantuml
@startuml
<style>
deploymentDiagram {
  node { BackgroundColor #FF0000 }
}
</style>
node Server
@enduml

@startchen
<style>
chenDiagram {
  chenEntity { BackgroundColor #FF0000 }
}
</style>
entity Person {
  Name
}
@endchen
```

Render it to SVG with `renderToString` (light mode unless the title says dark mode; dark mode with the `dark: true` option).

## Expected

Either selector applies, or the documentation lists the diagram names `<style>` uses.

## Actual

Neither applies and nothing is reported. Deployment diagrams take `componentDiagram { … }`, Information Engineering entity diagrams take `classDiagram { … }`, and Chen diagrams take `chenEerDiagram { chenEntity { … } }`; `entity { … }` inside `chenEerDiagram` doesn't apply either.
