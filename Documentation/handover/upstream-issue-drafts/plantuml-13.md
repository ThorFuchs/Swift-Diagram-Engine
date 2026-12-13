# JavaScript build: the factory that read the previous diagram is tried first, so an ambiguous source changes type

## Version

PlantUML 1.2026.10, JavaScript build (`@plantuml/core` 1.2026.10 from npm), rendered to SVG with `renderToString`.

## Minimal reproduction

In one engine instance, render

```plantuml
@startuml
class Renderer
interface Store
Renderer o-- Store
@enduml
```

and then

```plantuml
@startuml
Alice -> Bob : message 0
Alice -> Bob : message 1
Alice -> Bob : message 2
Alice -> Bob : message 3
Alice -> Bob : message 4
Alice -> Bob : message 5
Alice -> Bob : message 6
Alice -> Bob : message 7
@enduml
```

## Expected

The second diagram is a sequence diagram, as it is when it's rendered first: the output for a source doesn't depend on earlier renders.

## Actual

After any class, component, use case or state diagram, the second source is read by the description diagram factory: two class boxes and eight links, laid out by Graphviz. `PSystemBuilder` remembers the factory that read the last diagram and tries it before the others; it forgets it only when the source has fewer than ten lines, so sources of ten or more lines (here eight messages plus `@startuml` and `@enduml`) are affected. With 1,000 messages, a diagram that the `maxSvgSize` check would reject as too large is sent to Graphviz instead.

Reading the source with the factories in their normal order, or remembering the factory only as a performance hint after the normal order has confirmed it, would keep the result independent of earlier renders.
