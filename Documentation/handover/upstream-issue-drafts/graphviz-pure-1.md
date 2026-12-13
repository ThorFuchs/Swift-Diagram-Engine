# dot: edge to a nested record field lost ("Pshortestpath failed") where Graphviz draws it

**Version:** graphviz-pure 1.2.0 (graphviz-pure, graphviz-pure-core, graphviz-pure-parser 1.2.0), `render_dot_all_with_options(source, "dot", "svg", …)`, default `LayoutOptions`.

## Minimal reproduction

```dot
digraph { node [shape=record]; s1 [label="<f0> left|<f2> right"]; s3 [label="{ b |{c|<here> d|e}| f}"]; s1:f2 -> s3:here; }
```

This is reduced from the "structs" record example of the Graphviz documentation
(`s1:f2 -> s3:here`), which fails the same way:

```dot
digraph structs { node [shape=record]; s1 [label="<f0> left|<f1> mid\ dle|<f2> right"]; s2 [label="<f0> one|<f1> two"]; s3 [label="hello\nworld |{ b |{c|<here> d|e}| f}| g | h"]; s1:f1 -> s2:f0; s1:f2 -> s3:here; }
```

Removing the field `| f` after the nested group, or the field `|e` after the
port, makes the edge route again (Graphviz 2.43.0 draws all these variants).

## Expected

The edge `s1:f2 -> s3:here` is routed and drawn, without diagnostics. Graphviz
2.43.0 (`dot -Tsvg`) draws it, and the picture of the example in the Graphviz
documentation shows it.

## Actual

Diagnostics:

```
Error: in routesplines, Pshortestpath failed
Error: lost s1 s3 edge
```

and the SVG has no `<g class="edge">` for `s1 -> s3`.

## Notes

- Checked only against Graphviz 2.43.0, which measures text with Pango; graphviz-pure
  uses the built-in width estimate, so node sizes differ slightly. We couldn't
  run Graphviz 16.1.0 itself; if 16.1.0 also loses the edge with the estimate,
  this is an inherited bug rather than a port divergence.
- Found by Swift-GraphViz, which now reports such missing edges as warnings.
