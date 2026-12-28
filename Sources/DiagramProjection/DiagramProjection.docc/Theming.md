# Theming

How far a theme reaches into each engine.

## Overview

Themes are design tokens in the DTCG format. The bundled ones are `editorial`
(light) and `midnight` (dark). ``StyleRoles`` holds the values a diagram needs:
background, label colour, stroke, font and palette.

A projected chart has the roles written into its specification. For source that
you wrote yourself, ask for a themed request:

```swift
import DiagramProjection
import Diagrams

let request = DiagramRequest(language: .mermaid, source: "flowchart LR\n  A --> B")
let themed = try Projector.bundled().themedRequest(request, theme: ["theme": "midnight"])
```

## Theme reach

Engines take a theme to different degrees, and ``ThemedSource/reach(of:)`` tells
which:

| ``ThemeReach`` | Engines | Effect |
| --- | --- | --- |
| ``ThemeReach/documentStyle`` | Mermaid, PlantUML, Graphviz, Vega-Lite, ECharts, G2, native graphs, maps, composition requests, widget markup, colour specimens, typography | Colours, font and strokes |
| ``ThemeReach/source`` | Observable Plot, temporal graphics, native charts | Written into the source where it sets nothing itself |
| ``ThemeReach/appearance`` | None of the bundled engines | Light or dark only |
| ``ThemeReach/none`` | Languages that the package does not know | Drawn the same in every theme |

What the source sets itself usually wins. A calendar takes one of the bundled
themes by name. In a colour document the colours are the data, and in a type
specimen the faces are. A theme changes only the sheet around them.

## Notebook look

Add `"look": "notebook"` to a theme to draw it with wavering lines, hatched areas and handwriting.
``ThemedSource/drawsNotebook(_:)`` tells which engines do. The others draw the theme as usual, and
``Projection/leftOut`` says so.

## Backgrounds

Some drawings have no background of their own. Place a themed drawing on the
theme's background colour, not on whatever your page uses: light labels of a
dark theme are unreadable on white.

```swift
import DiagramProjection

let projector = try Projector.bundled()
let theme = try projector.resolver.resolve(context: ["theme": "midnight"])
let roles = try StyleRoles(theme: theme, bindings: projector.bindings)
print(roles.background, roles.isDark)
```
