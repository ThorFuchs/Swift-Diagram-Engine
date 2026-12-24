// SPDX-License-Identifier: Apache-2.0
import Testing
@testable import DiagramCatalog

/// Every condition that the data can show is a rule: sound data passes it,
/// and data that breaks it is refused with the row and a way out.
@Suite struct ConditionRulesTests {
    typealias Kind = SemanticDiagnostic.Kind
    typealias Case = (String, String, String?, [Kind])
    let catalog: Catalog

    init() throws {
        catalog = try bundled.get()
    }

    // The context is that of the example where none is given.
    static let comparisons: [Case] = [
        ("category-change-arrow", #"[{"category":"A","before":1,"after":2},{"category":"A","before":1,"after":2}]"#, nil, [.duplicateKey]),
        ("lollipop-comparison", #"[{"category":"A","value":1},{"category":"A","value":2}]"#, nil, [.duplicateKey]),
        ("category-dot", #"[{"category":"A","value":1},{"category":"C","value":2}]"#, #"{"categoryOrder":["A","B"],"unit":"m"}"#, [.outsideDomain, .emptySegment]),
        ("diverging-bar", #"[{"category":"A","value":1}]"#, #"{"categoryOrder":["A","A"],"unit":"m"}"#, [.duplicateKey]),
        ("horizontal-ranked-bar", #"[{"category":"A","value":1},{"category":"A","value":2}]"#, #"{"categoryOrder":["A"],"unit":"m"}"#, [.duplicateKey]),
        ("vertical-category-column", #"[{"category":"B","value":1},{"category":"A","value":0}]"#, #"{"categoryOrder":["A","B"],"unit":"m"}"#, []),
        ("vertical-category-column", #"[{"category":"A","value":1}]"#, #"{"categoryOrder":["A","B"],"unit":"m"}"#, [.emptySegment]),
        ("ordinal-period-column", #"[{"period":"Jan","value":1},{"period":"Mar","value":1}]"#, #"{"periodMeaning":"month","periodOrder":"Jan, Feb,","unit":"m"}"#,
         [.contradiction, .outsideDomain, .emptySegment]),
        ("diverging-value-stripes", #"[{"period":"1","anomaly":0},{"period":"1","anomaly":1}]"#, nil, [.duplicateKey]),
        ("target-bullet", #"[{"category":"A","actual":3,"target":4,"capacity":2},{"category":"B","actual":0,"target":0,"capacity":0}]"#, nil, [.exceedsWhole, .exceedsWhole, .contradiction]),
        ("point-interval-estimate", #"[{"category":"A","estimate":4,"lower":1,"upper":3}]"#, nil, [.contradiction]),
        ("count-proportion-unit-strip", #"[{"group":"A","positive":3,"total":2}]"#, nil, [.contradiction]),
        ("category-range-comparison", #"[{"category":"A","measure":"X","value":1},{"category":"A","measure":"X","value":2}]"#, nil, [.duplicateKey, .contradiction]),
        ("overlapping-category-bars", #"[{"category":"A","group":"X","value":1},{"category":"A","group":"X","value":2}]"#, nil, [.duplicateKey]),
        ("population-pyramid", #"[{"stratum":"A","side":"left","count":1}]"#, #"{"leftCohort":"W","rightCohort":"W","unit":"m"}"#, [.missingPair, .contradiction]),
        ("slope-comparison", #"[{"entity":"A","stage":"before","value":1},{"entity":"A","stage":"after","value":1},{"entity":"B","stage":"after","value":1}]"#, #"{"stageOrder":"before,after","unit":"m"}"#, [.missingPair]),
        ("slope-comparison", #"[{"entity":"A","stage":"a","value":1}]"#, #"{"stageOrder":"a,b,c","unit":"m"}"#, [.contradiction]),
        ("diverging-stacked-bar", #"[{"category":"A","component":"x","value":1},{"category":"A","component":"x","value":-1}]"#, nil, [.duplicateKey]),
        ("horizontal-stacked-composition", #"[{"category":"A","component":"x","value":1},{"category":"A","component":"x","value":1}]"#, nil, [.duplicateKey]),
        ("horizontal-stacked-proportion", #"[{"category":"A","component":"x","value":0},{"category":"A","component":"y","value":0}]"#, nil, [.contradiction]),
        ("stacked-proportion-column", #"[{"category":"A","segment":"x","value":0}]"#, #"{"categoryOrder":["A"],"segmentOrder":["x","y"],"unit":"m"}"#, [.emptySegment, .contradiction]),
        ("radial-part-to-whole", #"[{"category":"A","value":1},{"category":"B","value":0}]"#, nil, [.contradiction]),
        ("concentric-ring-composition", #"[{"ring":"P","category":"A","value":1},{"ring":"P","category":"B","value":1},{"ring":"Q","category":"A","value":1}]"#, #"{"ringOrder":"P,Q","unit":"m"}"#,
         [.missingPair, .contradiction]),
        ("marimekko", #"[{"group":"A","component":"x","x1":0,"x2":0.5,"y1":0,"y2":0.5},{"group":"B","component":"x","x1":0.5,"x2":1,"y1":0,"y2":1}]"#, nil, [.contradiction]),
        ("marimekko", #"[{"group":"A","component":"x","x1":0,"x2":0.5,"y1":0,"y2":0.6},{"group":"A","component":"y","x1":0,"x2":0.6,"y1":0.5,"y2":1}]"#, nil,
         [.contradiction, .contradiction, .contradiction]),
        ("marimekko", #"[{"group":"A","component":"x","x1":0,"x2":0,"y1":0,"y2":1}]"#, nil, [.contradiction]),
        ("waffle-composition", #"[{"column":0,"row":0,"component":"A"},{"column":1,"row":1,"component":"A"},{"column":1,"row":1,"component":"B"}]"#, nil, [.duplicateKey, .incompleteRange]),
        ("isotype-unit", #"[{"category":"A","position":2},{"category":"A","position":0}]"#, nil, [.incompleteRange]),
        ("stacked-observation-dots", #"[{"bin":"1","level":1},{"bin":"1","level":0},{"bin":"2","level":1}]"#, nil, [.incompleteRange]),
        ("categorical-heatmap", #"[{"row":"A","column":"X","value":1},{"row":"A","column":"Y","value":1},{"row":"A","column":"X","value":2}]"#, nil, [.duplicateKey]),
        ("ordinal-bubble-matrix", #"[{"row":"A","column":"X","magnitude":1},{"row":"A","column":"X","magnitude":2}]"#, nil, [.duplicateKey]),
        ("temporal-heatmap", #"[{"period":"A","slot":1,"value":1},{"period":"A","slot":1.0,"value":1}]"#, nil, [.duplicateKey]),
        ("correlation-matrix", #"[{"row":"X","column":"X","correlation":0.9},{"row":"X","column":"Y","correlation":0.5},{"row":"Y","column":"X","correlation":0.4},{"row":"Y","column":"Y","correlation":1}]"#, nil,
         [.contradiction, .contradiction]),
        ("correlation-matrix", #"[{"row":"X","column":"Y","correlation":0.5},{"row":"Y","column":"Y","correlation":1}]"#, nil, [.unknownReference]),
        ("correlation-matrix", #"[{"row":"X","column":"X","correlation":1},{"row":"X","column":"Y","correlation":0.5},{"row":"Y","column":"Y","correlation":1}]"#, nil, [.missingPair]),
        ("parallel-coordinate-profile", #"[{"entity":"A","axis":0,"normalized":0}]"#, #"{"axisOrder":"P,Q","normalization":"n"}"#, [.missingPair]),
        ("parallel-coordinate-profile", #"[{"entity":"A","axis":0,"normalized":0},{"entity":"A","axis":2,"normalized":0}]"#, #"{"axisOrder":"P,Q","normalization":"n"}"#, [.outsideDomain]),
        ("radar-profile", #"[{"series":"A","axis":0,"value":0},{"series":"A","axis":1,"value":0}]"#, #"{"axisOrder":"0: p; 1: q","normalization":"n"}"#, [.contradiction]),
        ("radial-rose-area", #"[{"sector":0,"category":"A","value":1},{"sector":2,"category":"B","value":1},{"sector":1,"category":"C","value":1}]"#, #"{"sectorOrder":"A,B,C","unit":"m"}"#, [.contradiction, .contradiction]),
        ("radial-rose-area", #"[{"sector":0,"category":"A","value":0}]"#, #"{"sectorOrder":"A","unit":"m"}"#, [.contradiction, .contradiction]),
        ("ternary-composition", #"[{"id":"A","a":0.5,"b":0.5,"c":0.1},{"id":"B","a":0.1,"b":0.2,"c":0.7}]"#, nil, [.contradiction]),
        ("prepared-semicircular-seat-map", #"[{"seat":"1","group":"A","x":0,"y":1},{"seat":"1","group":"A","x":1,"y":-1},{"seat":"3","group":"A","x":0,"y":1}]"#, nil,
         [.duplicateKey, .duplicateKey, .contradiction]),
    ]

    static let ratio = #"{"baseCoordinate":"0","unit":"m"}"#
    static let series: [Case] = [
        ("zero-baseline-area", #"[{"x":2,"y":1},{"x":1,"y":1}]"#, nil, []),
        ("zero-baseline-area", #"[{"x":2,"y":1},{"x":1,"y":1},{"x":2,"y":1}]"#, nil, [.duplicateKey]),
        ("numeric-line", #"[{"x":1,"y":1},{"x":1,"y":2},{"x":3,"y":2}]"#, nil, [.duplicateKey]),
        ("gapped-line", #"[{"x":2,"y":null},{"x":1,"y":-1}]"#, nil, [.outOfOrder]),
        ("gapped-area", #"[{"x":1,"y":null},{"x":2,"y":-1}]"#, nil, [.contradiction]),
        ("difference-area", #"[{"x":2,"actual":1,"reference":1},{"x":1,"actual":1,"reference":1}]"#, nil, [.outOfOrder]),
        ("series-with-reference", #"[{"x":1,"actual":1,"reference":1},{"x":1,"actual":1,"reference":1}]"#, nil, [.duplicateKey]),
        ("residual-over-time", #"[{"x":2,"observed":1,"fitted":1},{"x":1,"observed":1,"fitted":1}]"#, nil, [.outOfOrder]),
        ("line-with-band", #"[{"x":1,"center":4,"lower":1,"upper":3}]"#, nil, [.contradiction]),
        ("sampled-function-curve", #"[{"x":0,"value":0},{"x":0.5,"value":0},{"x":1.5,"value":0}]"#, nil, [.contradiction]),
        ("sampled-function-curve", #"[{"x":0,"value":0},{"x":0.1,"value":0},{"x":0.2,"value":0},{"x":0.30000000000000004,"value":0}]"#,
         #"{"functionIdentity":"f","sampling":"regular step 0.1","valueUnit":"m","xUnit":"m"}"#, []),
        ("rank-ribbon", #"[{"series":"A","x":1,"lower":2,"upper":1},{"series":"B","x":0,"lower":0,"upper":0},{"series":"A","x":1,"lower":0,"upper":1}]"#, nil, [.duplicateKey, .contradiction]),
        ("overlapping-area-series", #"[{"series":"A","x":2,"value":1},{"series":"B","x":1,"value":1},{"series":"A","x":1,"value":1}]"#, nil, [.outOfOrder]),
        ("numeric-multiseries-line", #"[{"series":"A","x":1,"y":1},{"series":"A","x":2,"y":1},{"series":"B","x":1,"y":1},{"series":"C","x":1,"y":1},{"series":"C","x":2,"y":1}]"#,
         #"{"seriesOrder":["A","B"],"xUnit":"m","yUnit":"m"}"#, [.contradiction, .outsideDomain]),
        ("relative-index-line", #"[{"series":"A","x":0,"index":2},{"series":"B","x":1,"index":1}]"#, ratio, [.contradiction, .missingPair]),
        ("relative-index-line", #"[{"series":"A","x":0,"index":1}]"#, #"{"baseCoordinate":"May","unit":"m"}"#, [.contradiction]),
        ("centered-streamgraph", #"[{"series":"A","x":0,"value":1},{"series":"A","x":1,"value":1},{"series":"B","x":0,"value":1}]"#, nil, [.missingPair]),
        ("stacked-absolute-area", #"[{"series":"A","x":0,"value":1},{"series":"A","x":0,"value":1}]"#, nil, [.duplicateKey]),
        ("stacked-proportion-area", #"[{"series":"A","x":0,"value":0},{"series":"A","x":1,"value":1},{"series":"B","x":0,"value":0},{"series":"B","x":1,"value":0}]"#, nil, [.contradiction]),
        ("ordered-signal-ridgeline", #"[{"profile":"A","lane":0,"position":0,"amplitude":1},{"profile":"A","lane":1,"position":1,"amplitude":1},{"profile":"B","lane":1,"position":0,"amplitude":1}]"#, nil,
         [.missingPair, .contradiction]),
        ("ordered-signal-ridgeline", #"[{"profile":"A","lane":0,"position":0,"amplitude":1},{"profile":"B","lane":0,"position":0,"amplitude":1}]"#, nil, [.duplicateKey]),
        ("connected-scatter", #"[{"order":2,"x":1,"y":1},{"order":1,"x":1,"y":1},{"order":2,"x":1,"y":1}]"#, nil, [.duplicateKey]),
        ("cumulative-sum-line", #"[{"step":0,"delta":1},{"step":2,"delta":1}]"#, #"{"initialTotal":"none","unit":"m"}"#, [.contradiction, .incompleteRange]),
        ("renko-price-chart", #"[{"brick":0,"open":10,"close":12},{"brick":2,"open":12,"close":13}]"#, nil, [.incompleteRange, .contradiction]),
        ("renko-price-chart", #"[{"brick":0,"open":10,"close":12}]"#, #"{"brickSize":"0","priceBasis":"p","reversalRule":"r","unit":"m"}"#, [.contradiction]),
        ("ohlc-candlestick", #"[{"period":"D1","open":5,"close":7,"high":6,"low":6},{"period":"D2","open":5,"close":5,"high":5,"low":5}]"#, #"{"sessionOrder":"D1,D2","unit":"m"}"#, [.contradiction, .contradiction]),
        ("waterfall-contributions", #"[{"step":"a","kind":"total","start":1,"end":10},{"step":"b","kind":"change","start":9,"end":12},{"step":"c","kind":"total","start":0,"end":13},{"step":"c","kind":"change","start":13,"end":1}]"#, nil,
         [.duplicateKey, .contradiction, .contradiction, .contradiction]),
        ("seasonal-cycle-plot", #"[{"season":"Q1","period":1,"value":1},{"season":"Q1","period":1,"value":1}]"#, #"{"cycle":"q","period":"y","seasonOrder":"Q1,Q2","unit":"m"}"#, [.duplicateKey, .emptySegment]),
        ("rank-bump-series", #"[{"entity":"A","stage":0,"rank":1},{"entity":"B","stage":0,"rank":1}]"#, nil, [.duplicateKey]),
        ("rank-bump-series", #"[{"entity":"A","stage":0,"rank":1},{"entity":"B","stage":0,"rank":1}]"#, #"{"rankPolicy":"shared ranks","stageOrder":"ascending"}"#, []),
        ("ranked-bar-sequence", #"[{"frame":0,"id":"A","value":1},{"frame":0,"id":"B","value":1},{"frame":1,"id":"A","value":1}]"#, nil, [.missingPair]),
        ("route-time-diagram", #"[{"trip":"A","minute":1,"distance":0},{"trip":"B","minute":0,"distance":0},{"trip":"A","minute":1,"distance":5}]"#, nil, [.duplicateKey]),
        ("interval-timeline", #"[{"label":"A","start":"2026-01-02","end":"2026-01-02"},{"label":"B","start":"2026-02-30","end":"2026-03-01"}]"#, nil, [.invalidDate, .invalidDate]),
        ("temporal-period-column", #"[{"start":"2026-02-01","end":"2026-03-01","value":1},{"start":"2026-01-01","end":"2026-02-02","value":1}]"#, nil, [.contradiction]),
    ]

    static let distributions: [Case] = [
        ("xy-scatter", #"[{"x":1,"y":1},{"x":1,"y":1}]"#, nil, []),
        ("grouped-scatter", #"[{"group":"A","x":1,"y":1},{"group":"A","x":1,"y":1}]"#, nil, []),
        ("diverging-color-scatter", #"[{"x":1,"y":1,"deviation":0}]"#, nil, []),
        ("ordinal-strip-plot", #"[{"category":"A","value":1},{"category":"A","value":1}]"#, nil, []),
        ("barcode-distribution", #"[{"group":"A","value":1},{"group":"A","value":1}]"#, nil, []),
        ("empirical-cdf", #"[{"group":"A","value":1},{"group":"A","value":1}]"#, nil, []),
        ("proportional-area-bubble", #"[{"x":1,"y":1,"size":0},{"x":2,"y":1,"size":0}]"#, nil, [.contradiction]),
        ("quadrant-reference-scatter", #"[{"group":"A","x":1,"y":1}]"#, #"{"xReference":"5 m","xUnit":"m","yReference":" 5 ","yUnit":"m"}"#, [.contradiction]),
        ("grouped-sample-boxplot", #"[{"group":"A","value":1},{"group":"A","value":1},{"group":"A","value":1},{"group":"A","value":1},{"group":"A","value":1},{"group":"B","value":1}]"#,
         #"{"groupOrder":["A","B"],"quartileMethod":"linear-r7","unit":"mm","whiskerPolicy":"tukey-1.5-iqr"}"#, [.contradiction]),
        ("grouped-strip-with-summary", #"[{"group":"A","sample":"1","value":1},{"group":"A","sample":"1","value":1}]"#, nil, [.duplicateKey]),
        ("overlapping-density-curves", #"[{"series":"A","x":0,"density":0},{"series":"A","x":2,"density":0},{"series":"B","x":0,"density":0},{"series":"B","x":1,"density":0}]"#, nil, [.incompleteRange]),
        ("ridgeline-density", #"[{"group":"A","x":1,"density":0},{"group":"A","x":0,"density":0}]"#, nil, [.outOfOrder]),
        ("empirical-theoretical-density", #"[{"x":1,"empirical":0,"reference":0},{"x":0,"empirical":0,"reference":0}]"#, nil, [.outOfOrder]),
        ("cumulative-distribution", #"[{"threshold":0,"fraction":0.5},{"threshold":1,"fraction":0.4}]"#, nil, [.outOfOrder]),
        ("quantile-quantile", #"[{"probability":0.1,"x":1,"y":2},{"probability":0.1,"x":1,"y":1}]"#, nil, [.duplicateKey, .outOfOrder]),
        ("roc-curve", #"[{"order":1,"fpr":0.5,"tpr":1},{"order":0,"fpr":0,"tpr":0},{"order":2,"fpr":0.4,"tpr":1}]"#, nil, [.outOfOrder]),
        ("overlapping-frequency-histogram", #"[{"group":"A","lo":0,"hi":1,"count":1},{"group":"B","lo":0,"hi":2,"count":1}]"#, nil, [.contradiction]),
        ("relative-frequency-histogram", #"[{"group":"A","lo":0,"hi":1,"fraction":0.5},{"group":"A","lo":1,"hi":2,"fraction":0.4}]"#, nil, [.contradiction]),
        ("stacked-frequency-histogram", #"[{"component":"A","lo":0,"hi":1,"count":1},{"component":"A","lo":2,"hi":3,"count":1}]"#, nil, [.incompleteRange]),
        ("variable-width-density-histogram", #"[{"lo":0,"hi":2,"mass":0.5},{"lo":1,"hi":3,"mass":0.4},{"lo":3,"hi":3,"mass":0}]"#, nil, [.outOfOrder, .contradiction, .contradiction]),
        ("directional-line-profile", #"[{"bearing":90,"magnitude":1},{"bearing":0,"magnitude":1}]"#, nil, [.outOfOrder]),
        ("directional-frequency-rose", #"[{"bearing":0,"count":0},{"bearing":100,"count":0}]"#, nil, [.contradiction, .contradiction]),
        ("directional-frequency-rose", #"[{"bearing":0,"count":1}]"#, #"{"bearingConvention":"north clockwise degrees","sectorWidthDeg":"50","weightUnit":"count"}"#, [.contradiction]),
    ]

    static let tree = #"{"depth":0,"node":"r","parent":"ROOT","weight":4"#
    static let structures: [Case] = [
        ("tidy-tree", #"[{"path":"root"},{"path":"root/A/B"},{"path":"other"},{"path":"root//C"},{"path":"root"}]"#, nil, [.duplicateKey, .unknownReference, .contradiction, .contradiction]),
        ("tidy-tree", #"[{"path":"a>b"},{"path":"a"}]"#, #"{"pathDelimiter":">","rootIdentity":"a"}"#, []),
        ("indented-tree", #"[{"row":0,"node":"r","parent":"ROOT","label":"r","depth":0},{"row":1,"node":"a","parent":"r","label":"a","depth":2},{"row":1,"node":"b","parent":"r","label":"b","depth":1}]"#, nil,
         [.contradiction, .duplicateKey]),
        ("indented-tree", #"[{"row":0,"node":"r","parent":"ROOT","label":"r","depth":0},{"row":1,"node":"a","parent":"r","label":"a","depth":1},{"row":2,"node":"b","parent":"r","label":"b","depth":1},{"row":3,"node":"c","parent":"a","label":"c","depth":2}]"#, nil,
         [.outOfOrder]),
        ("indented-tree", #"[{"row":1,"node":"r","parent":"ROOT","label":"r","depth":0},{"row":0,"node":"a","parent":"r","label":"a","depth":1}]"#, nil, [.outOfOrder]),
        ("indented-tree", #"[{"row":0,"node":"r","parent":"ROOT","label":"r","depth":0},{"row":1,"node":"a","parent":"b","label":"a","depth":1},{"row":2,"node":"b","parent":"a","label":"b","depth":2}]"#, nil, [.cycle, .cycle]),
        ("cluster-dendrogram", #"[{"parent":"r","child":"a","x1":0,"y1":0,"x2":1,"y2":0},{"parent":"r","child":"b","x1":0,"y1":1,"x2":2,"y2":1},{"parent":"q","child":"c","x1":0,"y1":5,"x2":2,"y2":5}]"#, nil,
         [.contradiction, .contradiction, .contradiction, .contradiction]),
        ("prepared-icicle", "[\(tree),\"x0\":0,\"x1\":1},{\"depth\":1,\"node\":\"a\",\"parent\":\"r\",\"weight\":2,\"x0\":0,\"x1\":0.5},{\"depth\":1,\"node\":\"b\",\"parent\":\"r\",\"weight\":2,\"x0\":0.4,\"x1\":0.9}]", nil, [.contradiction]),
        ("prepared-icicle", "[\(tree),\"x0\":0,\"x1\":1},{\"depth\":1,\"node\":\"a\",\"parent\":\"r\",\"weight\":3,\"x0\":0,\"x1\":0.75}]", nil, [.contradiction]),
        ("prepared-icicle", "[\(tree),\"x0\":0,\"x1\":1},{\"depth\":0,\"node\":\"a\",\"parent\":\"ROOT\",\"weight\":3,\"x0\":0,\"x1\":0.75}]", nil, [.contradiction]),
        ("prepared-icicle", #"[{"depth":0,"node":"ROOT","parent":"ROOT","weight":3,"x0":0,"x1":1}]"#, nil, [.contradiction]),
        ("prepared-treemap", "[\(tree),\"x0\":0,\"x1\":1,\"y0\":0,\"y1\":0.5},{\"depth\":1,\"node\":\"a\",\"parent\":\"r\",\"weight\":2,\"x0\":0,\"x1\":0.5,\"y0\":0,\"y1\":0.5},{\"depth\":1,\"node\":\"b\",\"parent\":\"r\",\"weight\":2,\"x0\":0.4,\"x1\":0.9,\"y0\":0.1,\"y1\":0.6}]", nil,
         [.contradiction, .contradiction]),
        ("prepared-treemap", "[\(tree),\"x0\":0,\"x1\":1,\"y0\":0,\"y1\":1},{\"depth\":1,\"node\":\"a\",\"parent\":\"r\",\"weight\":3,\"x0\":0,\"x1\":0.5,\"y0\":0,\"y1\":1},{\"depth\":1,\"node\":\"b\",\"parent\":\"r\",\"weight\":1,\"x0\":0.5,\"x1\":1,\"y0\":0,\"y1\":1}]", nil,
         [.contradiction]),
        ("prepared-circle-packing", "[\(tree),\"x\":160,\"y\":160,\"r\":200},{\"depth\":1,\"node\":\"a\",\"parent\":\"r\",\"weight\":2,\"x\":160,\"y\":160,\"r\":10},{\"depth\":1,\"node\":\"b\",\"parent\":\"r\",\"weight\":2,\"x\":165,\"y\":160,\"r\":20}]", nil,
         [.contradiction, .contradiction, .contradiction]),
        ("arc-network", #"[{"source":"A","target":"B","a":0,"b":1},{"source":"A","target":"C","a":2,"b":1},{"source":"D","target":"D","a":3,"b":3}]"#, nil, [.contradiction, .contradiction, .cycle]),
        ("prepared-directed-network", #"[{"source":"A","target":"B","x1":0,"y1":0,"x2":1,"y2":0},{"source":"B","target":"A","x1":1,"y1":1,"x2":0,"y2":-0.0}]"#, nil, [.contradiction]),
        ("weighted-adjacency-matrix", #"[{"source":"A","target":"A","weight":1},{"source":"A","target":"C","weight":1}]"#, #"{"nodeOrder":"A","selfEdgePolicy":"none","unit":"m"}"#, [.unknownReference, .contradiction]),
        ("weighted-adjacency-matrix", #"[{"source":"A","target":"A","weight":1},{"source":"A","target":"B","weight":1},{"source":"B","target":"B","weight":1}]"#, #"{"nodeOrder":"A,B","selfEdgePolicy":"allowed","unit":"m"}"#, [.missingPair]),
        ("paired-displacement-arrows", #"[{"id":"A","x1":0,"y1":0,"x2":1,"y2":1},{"id":"A","x1":0,"y1":0,"x2":1,"y2":1}]"#, nil, [.duplicateKey]),
        ("vector-field", #"[{"x":0,"y":0,"u":0,"v":0}]"#, nil, []),
        ("categorical-field-raster", #"[{"x":0,"y":0,"class":"A"},{"x":0,"y":0,"class":"B"}]"#, nil, [.duplicateKey]),
        ("sampled-field-raster", #"[{"x":0,"y":0,"value":1},{"x":1,"y":0,"value":1},{"x":3,"y":0,"value":1}]"#, nil, [.contradiction]),
        ("group-convex-hull", #"[{"group":"A","x":0,"y":0},{"group":"A","x":1,"y":1},{"group":"A","x":3,"y":3},{"group":"B","x":0,"y":0},{"group":"B","x":1,"y":1},{"group":"B","x":3,"y":4}]"#, nil, [.contradiction]),
        ("grid-choropleth", #"[{"region":"A","row":0,"column":0,"value":1},{"region":"B","row":0,"column":0,"value":1}]"#, nil, [.duplicateKey]),
        ("continuous-grid-heatmap", #"[{"x1":0,"x2":2,"y1":0,"y2":1,"value":1},{"x1":1,"x2":3,"y1":0.5,"y2":2,"value":1},{"x1":2,"x2":3,"y1":0,"y2":0.5,"value":1}]"#, nil, [.contradiction]),
        ("continuous-grid-heatmap", #"[{"x1":0,"x2":0,"y1":0,"y2":1,"value":1},{"x1":0,"x2":1,"y1":2,"y2":1,"value":1}]"#, nil, [.contradiction, .contradiction]),
        ("rectangular-binned-bubble", #"[{"x":0.5,"y":0,"count":1},{"x":2.5,"y":1,"count":1}]"#, nil, []),
        ("rectangular-binned-bubble", #"[{"x":0,"y":0,"count":1},{"x":1.5,"y":1,"count":1}]"#, nil, [.contradiction]),
    ]

    static let all: [Case] = [comparisons, series, distributions, structures].flatMap(\.self)

    @Test(arguments: all)
    func dataThatBreaksACondition(id: String, data: String, context: String?, kinds: [Kind]) throws {
        let specimen = try #require(catalog.specimen(id))
        let rows = try JSONValue(json: data), context = try context.map { try JSONValue(json: $0) } ?? specimen.example.context
        let check = catalog.checkSemantics(data: rows, context: context, qualifications: DataQualifications(additive: true), for: specimen)
        #expect(check.coverage == .checked)
        #expect(check.diagnostics.map(\.kind) == kinds, "\(id) \(data): \(check.diagnostics)")
        #expect(check.diagnostics.allSatisfy { !$0.path.isEmpty && !$0.message.isEmpty && !$0.suggestion.isEmpty })
    }

    @Test func theViewCanBreakACondition() throws {
        func kinds(_ id: String, _ parameters: String, _ data: String) throws -> [Kind] {
            let specimen = try #require(catalog.specimen(id))
            return catalog.checkSemantics(data: try JSONValue(json: data), context: specimen.example.context, parameters: try JSONValue(json: parameters), for: specimen).diagnostics.map(\.kind)
        }
        let values = #"[{"value":0},{"value":2},{"value":2.5}]"#
        #expect(try kinds("sample-frequency-histogram", #"{"thresholds":[0,1,2]}"#, values) == [.outsideDomain])
        #expect(try kinds("sample-frequency-histogram", #"{"thresholds":[0,1,3]}"#, values) == [.contradiction])
        #expect(try kinds("sample-frequency-histogram", #"{"thresholds":[0,3,2]}"#, values) == [.outOfOrder])
        #expect(try kinds("sample-frequency-histogram", #"{"thresholds":[0,1,2,3]}"#, values) == [])
        let field = #"[{"x":0,"y":0,"value":0},{"x":1,"y":0,"value":1}]"#
        #expect(try kinds("sampled-field-raster", #"{"colorScale":"log"}"#, field) == [.outsideDomain])
        #expect(try kinds("sampled-field-raster", #"{"colorScale":"linear"}"#, field) == [])
    }

    @Test(arguments: ["stacked-proportion-column", "diverging-stacked-bar", "horizontal-stacked-composition", "horizontal-stacked-proportion", "radial-part-to-whole",
                      "concentric-ring-composition", "centered-streamgraph", "stacked-absolute-area", "stacked-proportion-area"])
    func addingValuesNeedsAConfirmation(id: String) throws {
        let specimen = try #require(catalog.specimen(id))
        func check(_ additive: Bool?) -> SemanticCheck {
            catalog.checkSemantics(data: specimen.example.data, context: specimen.example.context, parameters: specimen.example.parameters,
                                   qualifications: DataQualifications(additive: additive), for: specimen)
        }
        #expect(check(true).diagnostics.isEmpty)
        #expect(check(false).violations.map(\.kind) == [.notAdditive])
        #expect(check(nil).violations.isEmpty && check(nil).missingInformation.map(\.kind) == [.additivityUnconfirmed])
    }

    /// No type states a condition that is neither checked nor marked as one
    /// for a person, and no example breaks its own rules.
    @Test func everyTypeIsChecked() {
        for specimen in catalog.specimens {
            let check = catalog.checkSemantics(data: specimen.example.data, context: specimen.example.context, parameters: specimen.example.parameters,
                                               qualifications: DataQualifications(additive: true), for: specimen)
            #expect(check.coverage == .checked, "\(specimen.id)")
            #expect(check.diagnostics.isEmpty, "\(specimen.id): \(check.diagnostics)")
        }
    }

    /// The types tested here are those whose conditions have been sorted.
    @Test func whatOnlyAPersonCanJudge() {
        let tested = Set(Self.all.map(\.0))
        let sorted = Set(catalog.specimens.filter { $0.input.judgements != nil }.map(\.id))
        #expect(sorted.subtracting(tested) == ["sample-frequency-histogram", "typography.geometry.glyph-anatomy", "typography.repertoire.glyph-grid"])
        #expect(tested.isSubset(of: sorted))
        #expect(catalog.specimens.allSatisfy { ($0.input.judgements ?? ["."]).allSatisfy { $0.hasSuffix(".") } })
    }

    /// Large data is checked in a time that grows with its size.
    @Test func aLargeGridIsChecked() throws {
        let specimen = try #require(catalog.specimen("continuous-grid-heatmap"))
        let cells = (0..<10_000).map { cell -> JSONValue in
            let x = Double(cell / 100), y = Double(cell % 100)
            return .object(["x1": .number(x), "x2": .number(x + 1), "y1": .number(y), "y2": .number(y + 1), "value": .number(1)])
        }
        #expect(catalog.checkSemantics(data: .array(cells), context: specimen.example.context, for: specimen).diagnostics.isEmpty)
    }
}
