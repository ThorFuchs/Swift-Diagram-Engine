# Rhoe-Graphics alignment (read-only evidence)

The catalog is inspired by the established separation of meaningful source
values, selected projection and graphic realization. It does not amend
Rhoe-Graphics or select its outstanding source union and numerical rules.

Evidence pinned to Rhoe-Graphics commit
`b2240e2ec10d810aa9935a8ae4da8353ab9e0e61`:

- [Semantic visualizations working draft](https://github.com/ThorFuchs/Rhoe-Graphics/blob/b2240e2ec10d810aa9935a8ae4da8353ab9e0e61/spec/subsystems/visualizations-draft.md)
  (informative, incomplete): separation of source/projection/result; accepted
  local Chart, Diagram, GeoMap View directions; unresolved source unions and
  profile bindings.
- [Chart profile inventory](https://github.com/ThorFuchs/Rhoe-Graphics/blob/b2240e2ec10d810aa9935a8ae4da8353ab9e0e61/clusters/visualizations/chart/profile-inventory.tsv):
  35 source mentions, 34 distinct historical candidate names, not an accepted
  registry.
- [Chart discovery and open questions](https://github.com/ThorFuchs/Rhoe-Graphics/blob/b2240e2ec10d810aa9935a8ae4da8353ab9e0e61/clusters/visualizations/chart/discovery.md):
  Q-0087 source/axis/unit/derivation contracts; Q-0088 profile admission.

Notable candidate crosswalk:

| Historical profile(s) | Draft Swift-Plot family |
| --- | --- |
| Chart.Bar / Chart.Column | bar |
| Chart.Line / Chart.Area | line / area |
| Chart.Scatter / Chart.Bubble | scatter |
| Chart.Pie / Chart.Donut | composition (Plot unqualified) |
| Chart.Radar / Chart.RadialBar / Chart.Rose | radar / hold radial variants |
| Chart.Heatmap | tensor-heatmap or heatmap-records, pending exact source contract |
| Chart.Histogram / Chart.Box / Chart.Density / Chart.Regression / Chart.Violin | histogram / box / density / regression; prepared and raw variants distinguished |
| Chart.ParallelCoordinates | parallel-coordinates |
| Chart.Waterfall | waterfall (Plot unqualified) |
| Chart.Bullet / Chart.Candlestick | bullet / financial |
| Chart.Gantt / Chart.Timeline | timeline; separate native Calendar/Board responsibility |
| Chart.Waffle / Chart.Isotype / Chart.UnitStrip / Chart.UnitGrid | unit; denomination and denominator are explicit |
| Chart.Funnel / Chart.Gauge / Chart.Journey / Chart.WordCloud / Chart.PackedCircles / Chart.PackedSymbols / Chart.AreaPartition | retained for explicit later review; no Plot support claim |

The original semantic difference between packed marks and equal-denomination
unit marks remains important. Similarly, a Pie/Donut family is semantically
legitimate even if Plot lacks adequate native support and eventually another
engine owns it.

R0 classifies primary source shapes for catalog discovery, not Rhoe public
visualization families. Tree/Graph/Place remain semantically distinct, and
Plot's analytical geographic/temporal specimens do not replace a dedicated
GeoMap or Calendar engine. Raw sample-derived sketches are candidates only;
they do not authorize hidden aggregation contrary to the earlier preparation
boundary.
