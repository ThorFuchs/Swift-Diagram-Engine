# Trees, networks and flows through Swift-Graph-Graphics

What the language `graph` draws, where each part is checked, and what it leaves
to others. Original criteria: [issue 46](https://github.com/ThorFuchs/Swift-Diagram-Engine/issues/46).
Test runs, commits and resolved versions are reported there, not here.

## Routes

| Input | Layout | Result |
|---|---|---|
| 27 types of the catalogue (`catalog/realizations/adapters.tsv`, engine `graph-graphics`) | the one native layout of the type | PDF and SVG on macOS and iOS |
| `graphs/network/prepared-directed-network`, raw source only | none: positions in the rows | the same |
| `graphs/workflow/control-flow` with `registration(flowLayout:)` | the provider that the host chose | the same, with the provider in the engine version |
| A `GraphScene` of the host, `artwork(of:style:)` | none | the same |
| DOT source, language `graphviz` | Graphviz, through Swift-GraphViz | separate engine, not affected |

On Linux the language is unavailable, because an artwork needs a PDF. There
`GraphGraphicsSource.scene` and `SVGExporter` still work without the registry.

## Keys

The four trees of the issue have the keys `trees/tree/indented-tree`,
`trees/tree/tidy-tree`, `trees/tree/radial-node-tree` and `trees/mindmap/mindmap`.
The catalogue leads `graphs/network/prepared-directed-network` to
`graphs/network/directed-network`, whose rows have no positions. A document with
the earlier key and with positions is refused by the contract: it is not placed
again by a layout. A raw `graph` source with the earlier key keeps its positions.

## What is kept, and what is an error

| Subject | Behaviour | Test in `GraphSceneTests` |
|---|---|---|
| Given positions | scaled to the drawing; more links don't move them; no layout runs | `givenPositionsNeedNoLayout` |
| Identity, order, parallel links, direction | one link per row, `link 0`, `link 1` … | the same |
| Labels of links between given positions | drawn beside the link; the label of a link between two others interrupts its line; an error if there is no room | `linksBetweenGivenPositionsKeepTheirLabels`, `labelsLieBesideTheirLines` |
| Node without a position | error | `whatCannotBeDrawnIsAnError` |
| Groups of a control flow, ports, constraints in rows | error: not in the contract of `graph` sources | the same |
| Groups, ports, loops and hidden constraints in a scene of the host | drawn; a constraint is not | `drawsASceneOfTheHost` |
| Lost route | error | `drawsASceneOfTheHost`, `aRegistryDrawsWithTheChosenLayout` |
| Provider lacks a feature, or a direction | `invalidOptions`, permanent | `aChosenLayoutThatLacksAFeatureIsNotReplaced` |
| Provider fails, or returns another graph | `engine`, transient | the same |
| Late scene | dropped for a caller that left, kept for the others | `aLateSceneIsDropped` |

Findings that leave a scene usable, such as `approximated` or `overlap`, are in
`GraphScene.diagnostics`. `DiagramArtwork` has no place for them, so a host that
needs them calls `GraphGraphicsSource.scene` itself.

## Types with a layout of their own

They need Swift-Graph-Graphics 0.5.0 and Swift-Diagram-Catalog 1.6.0. Rows are read strictly: an unknown
field, a second row for the same thing or a reference to nothing is an error with its place. The
catalogue's rules find the same before a projection. Tests: `GraphFigureTests`, `ConditionRulesTests`.

| Type | What the adapter does with the rows |
|---|---|
| `bipartite-network` | The same name on both sides is two nodes, `left X` and `right X`. Titles stand on bands. |
| `bundled-network` | Nested groups share the color of the outermost one. A link to itself is refused by the layout. |
| `causal-loop` | `R` or `B` follows from the number of opposite effects in the loop. |
| `concept-map` | One link with its words per statement. |
| `neural-network` | Every node is linked with every one of the next layer, up to 10,000 links. The contract allows 11,264. |
| `ring-network` | The value chooses the ring. A ring without a node is refused, because the layout can't show it. |
| `valued-network` | The area of a circle is its value, the width of a line its weight. |
| `data-lineage` | Links end at columns, or at the whole data set where none is named. |
| `bow-tie` | Barriers stand in the order of the rows, once for each path. |
| `fault-tree` | Probabilities above the causes are computed, for causes that don't depend on each other. |
| `decision-tree` | Expected values are computed; the number at a point leaves out what its own branch costs, which stands on the branch. The best branch of a decision is thick; several can be equally good. |
| `family-tree` | Children hang below both parents. Partners without children need a row in `partnerships`. |

A weighted link without a weight is dashed, so it doesn't look like a weak one. With more groups than
the palette has colors none is colored, and the frames name the groups. Computed numbers have
three or four digits; given ones stay as they are.

## Not covered

- PNG is made from the PDF by `DiagramArtwork.png(scale:)`. The adapter has no image output of its own.
- The gallery uses the standard registry, so it shows control flows with the native layout only.
- `context.groups` of control flows, new in Swift-Diagram-Catalog 1.6.0, is refused and named (see [Options.md](Options.md)).
- Some layouts lead a link through the words of another element, without a finding: `RankedNetworkLayout` a link back to an
  earlier step through the label of another link (issue 46), `RingNetworkLayout` a link through the name of a ring. That
  belongs to Swift-Graph-Graphics.
