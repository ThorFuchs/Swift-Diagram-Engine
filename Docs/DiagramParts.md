# Styling parts of a diagram

A request's `DiagramStyle` sets general values: font, ink, line, accent and
palette. `DiagramStyle.parts` says what single parts do differently: nodes,
edges, edge labels, groups, notes, the title, the legend and axes. The adapters
map both to the options of each engine.

```swift
var style = DiagramStyle(fontFamily: "Source Sans 3", fontSize: 11, ink: ink)
style.parts[.node] = DiagramPartStyle(fill: tint, lineColor: petrol, lineWidth: 1.5, radius: 6)
style.parts[.note] = DiagramPartStyle(fill: yellow)
```

The order is: what the source sets, then the part, then the general value, then
the engine's own. A style without parts draws as before.

## What each engine can do

| Part | Mermaid | PlantUML | Graphviz |
|---|---|---|---|
| Node | ink, fill, line color, width; radius on rounded shapes | everything | font, size, ink, fill, line color, width; radius on or off |
| Edge | color; width only where the node sets none | color, width | color, width |
| Edge label | ink and fill, in some diagram types | font, size, weight, ink | font, size, ink |
| Group | ink, fill; line color in sequence and state diagrams | everything | as for nodes |
| Note | ink, fill, line color | everything | drawn as a node |
| Title | ink and size of pies; ink of quadrants | everything | font, size, ink, in a graph without clusters |
| Legend | ink and size of pies | everything | none |
| Axis | grid color, ink of quadrants | none | none |

The other engines use the general values only.

## Text stays readable

White text on a dark fill can't be read where a language draws it beside the fill.

- **Mermaid** uses one ink for nodes and for text on the canvas in several
  diagram types. A fill on which the general ink has less contrast than 4.5 to 1
  becomes a light tint. The node's ink is used only if it can be read on both.
- **PlantUML** gets the general ink for names of stick figures, interfaces and
  similar text. Gantt charts and EBNF keep their own fill if the style sets ink
  and fill. A diagram with composite states draws its states like groups, because
  PlantUML can't tell the two apart.
- **Graphviz** replaces `style` as a whole. If the source sets the style of a
  node, or uses a shape without an outline, nodes get no fill and keep the
  general ink. The same holds for clusters.

PlantUML takes the `<style>` block in `@startuml`, `json`, `yaml`, `ebnf`,
`mindmap`, `wbs`, `gantt` and `chen`. Other kinds get the general values only.
