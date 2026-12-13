# JavaScript build crashes on a horizontal rule in @startcreole (UnsupportedOperationException: UHorizontalLine)

## Version

PlantUML 1.2026.10, JavaScript build (`@plantuml/core` 1.2026.10 from npm), rendered to SVG with `renderToString`.

## Minimal reproduction

```plantuml
@startcreole
The plan
----
The result
@endcreole
```

Render it to SVG with `renderToString` (light mode unless the title says dark mode; dark mode with the `dark: true` option).

## Expected

A horizontal line between the two paragraphs, as in the Java build and as `----` draws inside notes and legends.

## Actual

The render fails with `java.lang.UnsupportedOperationException: net.sourceforge.plantuml.klimt.shape.UHorizontalLine`. The same happens for `====`, `....` and titled rules (`== Part two ==`, `-- x --`, `.. x ..`) at the start of a line. Indented rules and rules inside notes and legends render.
