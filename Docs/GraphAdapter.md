# Trees, networks and flows through Swift-Graph-Graphics

What the language `graph` draws, where each part is checked, and what it leaves
to others. Original criteria: [issue 46](https://github.com/ThorFuchs/Swift-Diagram-Engine/issues/46).
Test runs, commits and resolved versions are reported there, not here.

## Routes

| Input | Layout | Result |
|---|---|---|
| 15 types of the catalogue (`catalog/realizations/adapters.tsv`, engine `graph-graphics`) | the one native layout of the type | PDF and SVG on macOS and iOS |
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

## Not covered

- PNG is made from the PDF by `DiagramArtwork.png(scale:)`. The adapter has no image output of its own.
- The gallery uses the standard registry, so it shows control flows with the native layout only.
- `RankedNetworkLayout` can lead a link back to an earlier step through the label of another link, without a finding.
  That belongs to Swift-Graph-Graphics (issue 46); Graphviz places the same flow with free labels.
- The layouts after Swift-Graph-Graphics 0.4.0 and the twelve graph types of Swift-Diagram-Catalog after 1.5.0 are not routed.
  Groups of control flows belong to the same later step.
