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
    static let sessions = #"{"sessionOrder":["D1","D2"],"unit":"m","volumeUnit":"n"}"#
    static let combinedRows = #"[{"period":"a","series":"C","value":1},{"period":"b","series":"C","value":null},{"period":"a","series":"L","value":2},{"period":"b","series":"L","value":3}]"#
    static let columns = #"{"amountUnit":"t","rateUnit":"%","periodMeaning":"m","periodOrder":["a","b"]}"#
    static let axes = #""xAxis":{"title":"X","low":"l","high":"h"},"yAxis":{"title":"Y","low":"l","high":"h"}"#
    static let events = #"{"calendar":"gregorian","timeZone":"UTC"}"#
    static let comparisons: [Case] = [
        ("category-change-arrow", #"[{"category":"A","before":1,"after":2},{"category":"A","before":1,"after":2}]"#, nil, [.duplicateKey]),
        ("lollipop-comparison", #"[{"category":"A","value":1},{"category":"A","value":2}]"#, nil, [.duplicateKey]),
        ("category-dot", #"[{"category":"A","value":1},{"category":"C","value":2}]"#, #"{"categoryOrder":["A","B"],"unit":"m"}"#, [.outsideDomain, .emptySegment]),
        ("diverging-bar", #"[{"category":"A","value":1}]"#, #"{"categoryOrder":["A","A"],"unit":"m"}"#, [.duplicateKey]),
        ("pareto-column", #"[{"category":"A","value":1},{"category":"A","value":2}]"#, #"{"unit":"m","restCategory":"Other"}"#, [.duplicateKey, .unknownReference]),
        ("pareto-column", #"[{"category":"A","value":0},{"category":"B","value":0}]"#, #"{"unit":"m"}"#, [.contradiction]),
        ("pareto-column", #"[{"category":"Other","value":9},{"category":"B","value":0}]"#, #"{"unit":"m","restCategory":"Other"}"#, []),
        ("horizontal-ranked-bar", #"[{"category":"A","value":1},{"category":"A","value":2}]"#, #"{"categoryOrder":["A"],"unit":"m"}"#, [.duplicateKey]),
        ("vertical-category-column", #"[{"category":"B","value":1},{"category":"A","value":0}]"#, #"{"categoryOrder":["A","B"],"unit":"m"}"#, []),
        ("vertical-category-column", #"[{"category":"A","value":1}]"#, #"{"categoryOrder":["A","B"],"unit":"m"}"#, [.emptySegment]),
        ("ordinal-period-column", #"[{"period":"Jan","value":1},{"period":"Mar","value":1}]"#, #"{"periodMeaning":"month","periodOrder":"Jan, Feb,","unit":"m"}"#,
         [.contradiction, .outsideDomain, .emptySegment]),
        ("diverging-value-stripes", #"[{"period":"1","anomaly":0},{"period":"1","anomaly":1}]"#, nil, [.duplicateKey]),
        ("target-bullet", #"[{"category":"A","actual":3,"target":4,"capacity":2},{"category":"B","actual":0,"target":0,"capacity":0}]"#, nil, [.exceedsWhole, .exceedsWhole, .contradiction]),
        ("point-interval-estimate", #"[{"group":"A","estimate":4,"lower":1,"upper":3}]"#, nil, [.contradiction]),
        ("count-proportion-unit-strip", #"[{"group":"A","positive":3,"total":2}]"#, nil, [.contradiction]),
        ("category-range-comparison", #"[{"category":"A","measure":"X","value":1},{"category":"A","measure":"X","value":2}]"#, nil, [.duplicateKey, .contradiction]),
        ("overlapping-category-bars", #"[{"category":"A","group":"X","value":1},{"category":"A","group":"X","value":2}]"#, nil, [.duplicateKey]),
        ("population-pyramid", #"[{"stratum":"A","side":"left","count":1}]"#, #"{"leftCohort":"W","rightCohort":"W","unit":"m"}"#, [.missingPair, .contradiction]),
        ("slope-comparison", #"[{"entity":"A","stage":"before","value":1},{"entity":"A","stage":"after","value":1},{"entity":"B","stage":"after","value":1}]"#, #"{"stageOrder":["before","after"],"unit":"m"}"#, [.missingPair]),
        ("slope-comparison", #"[{"entity":"A","stage":"a","value":1}]"#, #"{"stageOrder":"a,b,c","unit":"m"}"#, [.contradiction]),
        ("diverging-stacked-bar", #"[{"category":"A","component":"x","value":1},{"category":"A","component":"x","value":-1}]"#, nil, [.duplicateKey]),
        ("horizontal-stacked-composition", #"[{"category":"A","component":"x","value":1},{"category":"A","component":"x","value":1}]"#, nil, [.duplicateKey]),
        ("horizontal-stacked-proportion", #"[{"category":"A","component":"x","value":0},{"category":"A","component":"y","value":0}]"#, nil, [.contradiction]),
        ("stacked-proportion-column", #"[{"category":"A","segment":"x","value":0}]"#, #"{"categoryOrder":["A"],"segmentOrder":["x","y"],"unit":"m"}"#, [.emptySegment, .contradiction]),
        ("radial-part-to-whole", #"[{"category":"A","value":1},{"category":"B","value":0}]"#, nil, [.contradiction]),
        ("concentric-ring-composition", #"[{"ring":"P","category":"A","value":1},{"ring":"P","category":"B","value":1},{"ring":"Q","category":"A","value":1}]"#, #"{"ringOrder":"P,Q","unit":"m"}"#,
         [.missingPair, .contradiction]),
        ("marimekko", #"[{"group":"A","component":"x","value":1},{"group":"A","component":"x","value":2},{"group":"B","component":"x","value":0}]"#, nil, [.duplicateKey, .contradiction]),
        ("marimekko", #"[{"group":"A","component":"x","value":1},{"group":"B","component":"y","value":2}]"#, nil, []),
        ("waffle-composition", #"[{"component":"A","value":0},{"component":"A","value":0}]"#, nil, [.duplicateKey, .contradiction]),
        ("isotype-unit", #"[{"category":"A","value":10},{"category":"A","value":15}]"#, #"{"perSymbol":10,"unit":"m"}"#, [.duplicateKey, .contradiction]),
        ("isotype-unit", #"[{"category":"A","value":1200},{"category":"B","value":801}]"#, #"{"unit":"m"}"#, [.outsideDomain]),
        ("isotype-unit", #"[{"category":"A","value":0.3},{"category":"B","value":0}]"#, #"{"perSymbol":0.1,"unit":"m"}"#, []),
        ("stacked-observation-dots", #"[{"value":1},{"value":1}]"#, nil, []),
        ("categorical-heatmap", #"[{"row":"A","column":"X","value":1},{"row":"A","column":"Y","value":1},{"row":"A","column":"X","value":2}]"#, nil, [.duplicateKey]),
        ("ordinal-bubble-matrix", #"[{"row":"A","column":"X","magnitude":1},{"row":"A","column":"X","magnitude":2}]"#, nil, [.duplicateKey]),
        ("temporal-heatmap", #"[{"period":"A","slot":1,"value":1},{"period":"A","slot":1.0,"value":1}]"#, nil, [.duplicateKey]),
        ("correlation-matrix", #"[{"row":"X","column":"X","correlation":0.9},{"row":"X","column":"Y","correlation":0.5},{"row":"Y","column":"X","correlation":0.4},{"row":"Y","column":"Y","correlation":1}]"#, nil,
         [.contradiction, .contradiction]),
        ("correlation-matrix", #"[{"row":"X","column":"Y","correlation":0.5},{"row":"Y","column":"Y","correlation":1}]"#, nil, [.unknownReference]),
        ("correlation-matrix", #"[{"row":"X","column":"X","correlation":1},{"row":"X","column":"Y","correlation":0.5},{"row":"Y","column":"Y","correlation":1}]"#, nil, [.missingPair]),
        ("parallel-coordinate-profile", #"[{"entity":"A","axis":"P","normalized":0}]"#, #"{"axisOrder":["P","Q"],"normalization":"n"}"#, [.missingPair]),
        ("parallel-coordinate-profile", #"[{"entity":"A","axis":"P","normalized":0},{"entity":"A","axis":"R","normalized":0}]"#, #"{"axisOrder":["P","Q"],"normalization":"n"}"#, [.unknownReference]),
        ("radar-profile", #"[{"series":"A","axis":"p","value":0},{"series":"A","axis":"q","value":0}]"#, #"{"axisOrder":["p","q"],"normalization":"n"}"#, [.contradiction]),
        ("radial-rose-area", #"[{"category":"A","value":1},{"category":"C","value":1},{"category":"B","value":1}]"#, #"{"sectorOrder":["A","B","C"],"unit":"m"}"#, [.outOfOrder]),
        ("radial-rose-area", #"[{"category":"A","value":0}]"#, #"{"sectorOrder":["A"],"unit":"m"}"#, [.contradiction, .contradiction]),
        ("ternary-composition", #"[{"id":"A","a":0.5,"b":0.5,"c":0.1},{"id":"B","a":0.1,"b":0.2,"c":0.7}]"#, nil, [.contradiction]),
        ("semicircular-seat-map", #"[{"group":"A","seats":0},{"group":"A","seats":0}]"#, nil, [.duplicateKey, .contradiction]),
        ("semicircular-seat-map", #"[{"group":"A","seats":1500},{"group":"B","seats":501}]"#, nil, [.outsideDomain]),
    ]

    static let ratio = #"{"baseCoordinate":"0","unit":"m"}"#
    static let series: [Case] = [
        ("zero-baseline-area", #"[{"x":2,"y":1},{"x":1,"y":1}]"#, nil, [.outOfOrder]),
        ("zero-baseline-area", #"[{"x":1,"y":null},{"x":2,"y":null}]"#, nil, [.contradiction]),
        ("numeric-line", #"[{"x":1,"y":1},{"x":1,"y":2},{"x":3,"y":2}]"#, nil, [.duplicateKey]),
        ("numeric-line", #"[{"x":1,"y":-1},{"x":2,"y":null},{"x":3,"y":2}]"#, nil, []),
        ("numeric-line", #"[{"x":2,"y":null},{"x":1,"y":null}]"#, nil, [.outOfOrder, .contradiction]),
        ("difference-area", #"[{"x":2,"actual":1,"reference":1},{"x":1,"actual":1,"reference":1}]"#, nil, [.outOfOrder]),
        ("series-with-reference", #"[{"x":1,"actual":1,"reference":1},{"x":1,"actual":1,"reference":1}]"#, nil, [.duplicateKey]),
        ("residual-over-time", #"[{"x":2,"observed":1,"fitted":1},{"x":1,"observed":1,"fitted":1}]"#, nil, [.outOfOrder]),
        ("line-with-band", #"[{"x":1,"center":4,"lower":1,"upper":3}]"#, nil, [.contradiction]),
        ("sampled-function-curve", #"[{"x":0,"value":0},{"x":0.5,"value":0},{"x":1.5,"value":0}]"#, nil, [.contradiction]),
        ("sampled-function-curve", #"[{"x":0,"value":0},{"x":0.1,"value":0},{"x":0.2,"value":0},{"x":0.30000000000000004,"value":0}]"#,
         #"{"functionIdentity":"f","sampling":"regular step 0.1","valueUnit":"m","xUnit":"m"}"#, []),
        ("rank-ribbon", #"[{"series":"A","x":1,"value":1},{"series":"A","x":2,"value":1},{"series":"B","x":1,"value":1}]"#, nil, [.contradiction, .missingPair]),
        ("overlapping-area-series", #"[{"series":"A","x":2,"value":1},{"series":"B","x":1,"value":1},{"series":"A","x":1,"value":1}]"#, nil, [.outOfOrder]),
        ("numeric-multiseries-line", #"[{"series":"A","x":1,"y":1},{"series":"A","x":2,"y":1},{"series":"B","x":1,"y":1},{"series":"C","x":1,"y":1},{"series":"C","x":2,"y":1}]"#,
         #"{"seriesOrder":["A","B"],"xUnit":"m","yUnit":"m"}"#, [.contradiction, .outsideDomain]),
        ("relative-index-line", #"[{"series":"A","x":0,"index":2},{"series":"B","x":1,"index":1}]"#, ratio, [.contradiction, .missingPair]),
        ("relative-index-line", #"[{"series":"A","x":0,"index":1}]"#, #"{"baseCoordinate":"May","unit":"m"}"#, [.contradiction]),
        ("streamgraph", #"[{"series":"A","x":0,"value":1},{"series":"A","x":1,"value":1},{"series":"B","x":0,"value":1},{"series":"B","x":2,"value":1}]"#, #"{"seriesOrder":["A","B"],"unit":"m","xUnit":"m"}"#, [.missingPair, .missingPair]),
        ("streamgraph", #"[{"series":"A","x":1,"value":1},{"series":"A","x":2,"value":1},{"series":"A","x":2,"value":1}]"#, #"{"seriesOrder":["B"],"unit":"m","xUnit":"m"}"#, [.duplicateKey, .outsideDomain, .emptySegment]),
        ("streamgraph", #"[{"series":"A","x":1,"value":1}]"#, #"{"seriesOrder":["A"],"unit":"m","xUnit":"m"}"#, [.contradiction]),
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
        ("high-low-close", #"[{"period":"D1","close":7,"high":6,"low":5},{"period":"D2","close":5,"high":7,"low":6}]"#, #"{"sessionOrder":["D1","D2"],"unit":"m"}"#, [.contradiction, .contradiction]),
        ("high-low-close", #"[{"period":"D1","close":5,"high":5,"low":5},{"period":"D1","close":5,"high":5,"low":5}]"#, #"{"sessionOrder":["D1","D2"],"unit":"m"}"#, [.duplicateKey, .emptySegment]),
        ("price-with-volume", #"[{"period":"D1","close":5,"high":6,"low":4,"volume":0},{"period":"D2","close":5,"high":6,"low":4,"volume":1}]"#, sessions, []),
        ("price-with-volume", #"[{"period":"D1","open":5,"close":5,"high":6,"low":4,"volume":1},{"period":"D2","close":5,"high":6,"low":4,"volume":1}]"#, sessions, [.contradiction]),
        ("price-with-volume", #"[{"period":"D1","open":7,"close":5,"high":6,"low":4,"volume":1},{"period":"D3","open":3,"close":5,"high":6,"low":4,"volume":1}]"#, sessions,
         [.outsideDomain, .emptySegment, .contradiction, .contradiction]),
        ("combined-period-series", combinedRows, #"{"leftUnit":"t","rightUnit":"%","periodMeaning":"month","periodOrder":["a","b"],"series":[{"name":"C","mark":"column"},{"name":"L","mark":"line","axis":"right"}]}"#, []),
        ("combined-period-series", combinedRows, #"{"leftUnit":"t","periodMeaning":"month","periodOrder":["a","b"],"series":[{"name":"C","mark":"column"},{"name":"L","mark":"line","axis":"right"}]}"#, [.contradiction]),
        ("combined-period-series", combinedRows, #"{"leftUnit":"t","rightUnit":"%","periodMeaning":"month","periodOrder":["a","b"],"series":[{"name":"C","mark":"column"},{"name":"L","mark":"line"}]}"#, [.contradiction]),
        ("combined-period-series", combinedRows, #"{"leftUnit":"t","rightUnit":"%","periodMeaning":"month","periodOrder":["a","b"],"series":[{"name":"C","mark":"column","axis":"right"},{"name":"L","mark":"line","axis":"right"}]}"#, [.contradiction]),
        ("combined-period-series", combinedRows, #"{"leftUnit":"t","periodMeaning":"month","periodOrder":["a","b"],"series":[{"name":"C","mark":"column"},{"name":"C","mark":"line"},{"name":"M","mark":"area"}]}"#,
         [.duplicateKey, .outsideDomain, .emptySegment]),
        ("combined-period-series", #"[{"period":"a","series":"C","value":1},{"period":"b","series":"L","value":2},{"period":"b","series":"L","value":null}]"#,
         #"{"leftUnit":"t","periodMeaning":"month","periodOrder":["a","b"],"series":[{"name":"C","mark":"column"},{"name":"L","mark":"line"}]}"#, [.duplicateKey, .contradiction]),
        ("waterfall-contributions", #"[{"step":"a","kind":"total","value":1},{"step":"b","kind":"change"},{"step":"c","kind":"total","value":3},{"step":"c","kind":"total"}]"#, nil, [.duplicateKey, .missingPair, .contradiction]),
        ("waterfall-contributions", #"[{"step":"a","kind":"total","part":"X","value":3},{"step":"a","kind":"total","part":"Y","value":1},{"step":"b","kind":"change","part":"X","value":-1},{"step":"c","kind":"total"}]"#, nil, []),
        ("waterfall-contributions", #"[{"step":"a","kind":"total","part":"X","value":3},{"step":"b","kind":"change","part":"X","value":-1},{"step":"b","kind":"change","part":"Y","value":2},{"step":"c","kind":"change","value":2},{"step":"d","kind":"total","part":"X"}]"#, nil, [.contradiction, .missingPair, .missingPair]),
        ("seasonal-cycle-plot", #"[{"season":"Q1","period":1,"value":1},{"season":"Q1","period":1,"value":1}]"#, #"{"cycle":"q","period":"y","seasonOrder":"Q1,Q2","unit":"m"}"#, [.duplicateKey, .emptySegment]),
        ("rank-bump-series", #"[{"entity":"A","stage":0,"rank":1},{"entity":"B","stage":0,"rank":1}]"#, #"{"rankPolicy":"unique ranks"}"#, [.duplicateKey]),
        ("rank-bump-series", #"[{"entity":"A","stage":0,"rank":1},{"entity":"B","stage":0,"rank":1}]"#, #"{"rankPolicy":"shared ranks"}"#, []),
        ("ranked-bar-sequence", #"[{"frame":0,"id":"A","value":1},{"frame":0,"id":"B","value":1},{"frame":1,"id":"A","value":1}]"#, nil, [.missingPair]),
        ("route-time-diagram", #"[{"trip":"A","minute":1,"distance":0},{"trip":"B","minute":0,"distance":0},{"trip":"A","minute":1,"distance":5}]"#, nil, [.duplicateKey]),
        ("interval-timeline", #"[{"label":"A","start":"2026-01-02","end":"2026-01-02"},{"label":"B","start":"2026-02-30","end":"2026-03-01"}]"#, nil, [.invalidDate, .invalidDate]),
        ("period-column-with-line", #"[{"period":"b","amount":1,"rate":1},{"period":"a","amount":-1,"rate":2}]"#, columns, []),
        ("period-column-with-line", #"[{"period":"a","amount":1,"rate":1},{"period":"a","amount":1,"rate":null}]"#, columns, [.duplicateKey, .emptySegment, .contradiction]),
        ("period-column-with-line", #"[{"period":"a","amount":1,"rate":null},{"period":"c","amount":1,"rate":null}]"#, columns, [.outsideDomain, .emptySegment, .contradiction]),
        ("dated-event-timeline", #"[{"date":"2026-02-28","label":"A"},{"date":"2026-02-28","label":"A"}]"#, events, []),
        ("dated-event-timeline", #"[{"date":"2026-02-29","label":"A","size":1},{"date":"2026-03-01","label":"B","lane":"L"}]"#, events,
         [.invalidDate, .contradiction, .contradiction, .contradiction]),
        ("dated-event-timeline", #"[{"date":"2026-03-01","label":"B","lane":"L","size":0}]"#, #"{"calendar":"gregorian","timeZone":"UTC","unit":"t","laneOrder":["L","M"]}"#, [.emptySegment]),
        ("strategy-house", #"[{"part":"goal","title":"G"},{"part":"pillar","title":"A"},{"part":"pillar","title":"B"}]"#, "{}", []),
        ("strategy-house", #"[{"part":"pillar","title":"A"},{"part":"pillar","title":"A"},{"part":"base","title":"B","short":"x"}]"#, "{}",
         [.duplicateKey, .contradiction, .contradiction]),
        ("strategy-house", #"[{"part":"goal","title":"G"},{"part":"goal","title":"H"},{"part":"pillar","title":"A"}]"#, "{}", [.contradiction, .contradiction]),
        ("equal-points", #"[{"point":"A"},{"point":"A","short":"x"}]"#, "{}", [.duplicateKey, .contradiction]),
        ("argument-steps", #"[{"step":"A"},{"step":"B"}]"#, #"{"stepOrder":["B","A"]}"#, []),
        ("argument-steps", #"[{"step":"A"},{"step":"B"}]"#, #"{"stepOrder":["A","C"]}"#, [.unknownReference, .emptySegment]),
        ("level-pyramid", #"[{"level":"A"},{"level":"B"},{"level":"A"}]"#, #"{"levelOrder":["B","A","C"]}"#, [.duplicateKey, .emptySegment]),
        ("core-rings", #"[{"ring":"A"},{"ring":"B"}]"#, #"{"ringOrder":["A"]}"#, [.unknownReference]),
        ("described-cycle", #"[{"step":"A"},{"step":"B"},{"step":"C"}]"#, #"{"stepOrder":["C","A","B"]}"#, []),
        ("described-milestones", #"[{"time":"May","event":"A"},{"time":"June","event":"A"}]"#, "{}", [.duplicateKey]),
        ("four-fields", #"[{"field":"A","point":"p"},{"field":"B","point":"p"},{"field":"C","point":"p"},{"field":"D","point":"p"}]"#, #"{"fieldOrder":["D","C","B","A"]}"#, []),
        ("four-fields", #"[{"field":"A","point":"p"},{"field":"B","point":"p"},{"field":"C","point":"p"},{"field":"C","point":"q"}]"#, "{}", [.contradiction]),
        ("pros-and-cons", #"[{"side":"A","point":"p"},{"side":"B","point":"p"},{"side":"C","point":"p"}]"#, "{}", [.contradiction]),
        ("grouped-points", #"[{"group":"A","point":"p"},{"group":"A","point":"q"}]"#, #"{"groupOrder":["A","B"]}"#, [.contradiction, .emptySegment]),
        ("hub-and-spokes", #"[{"point":"A"},{"point":"B"},{"point":"A"}]"#, #"{"center":"M"}"#, [.duplicateKey]),
        ("people-cards", #"[{"person":"A"},{"person":"A"}]"#, "{}", [.duplicateKey]),
        ("quotes", #"[{"person":"A","quote":"q"},{"person":"A","quote":"r"}]"#, "{}", []),
        ("nested-blocks", #"[{"node":"A"},{"node":"B"},{"node":"C","parent":"B"}]"#, "{}", []),
        ("nested-blocks", #"[{"node":"A","parent":"B"},{"node":"B","parent":"A"}]"#, "{}", [.contradiction, .cycle, .cycle]),
        ("organization-chart", #"[{"node":"A"},{"node":"O","parent":"A","assistant":true},{"node":"B","parent":"A"}]"#, #"{"levelNames":["Head","Teams"]}"#, []),
        ("organization-chart", #"[{"node":"A"},{"node":"O","parent":"A","assistant":true},{"node":"B","parent":"O"},{"node":"P","assistant":true}]"#, "{}",
         [.contradiction, .contradiction]),
        ("organization-chart", #"[{"node":"A"},{"node":"B","parent":"A"}]"#, #"{"levelNames":["Head"]}"#, [.contradiction]),
        ("statement-matrix", #"[{"aspect":"p","thing":"A","statement":"s"},{"aspect":"q","thing":"B","statement":"s"}]"#, #"{"thingOrder":["B","A"],"highlight":"B"}"#, []),
        ("statement-matrix", #"[{"aspect":"p","thing":"A","statement":"s"},{"aspect":"q","thing":"B","statement":"s"}]"#, #"{"aspectOrder":["p"],"highlight":"p"}"#,
         [.unknownReference, .unknownReference]),
        ("shifts", #"[{"before":"a","after":"b"}]"#, #"{"beforeName":"Now"}"#, [.contradiction]),
        ("lane-roadmap", #"[{"lane":"A","plan":"p","start":"Q1","end":"Q2"},{"lane":"B","plan":"q","start":"Q2","milestone":true}]"#, #"{"periodOrder":["Q1","Q2"]}"#, []),
        ("lane-roadmap", #"[{"lane":"A","plan":"p","start":"Q2","end":"Q1"},{"lane":"A","plan":"q","start":"Q3"},{"lane":"A","plan":"r","start":"Q1","end":"Q2","milestone":true}]"#,
         #"{"periodOrder":["Q1","Q2"]}"#, [.unknownReference, .outOfOrder, .contradiction]),
        ("portfolio-map", #"[{"thing":"A","x":1,"y":2,"size":3},{"thing":"B","x":1,"y":2}]"#, #"{\#(axes),"highlight":"Now"}"#, [.contradiction, .contradiction, .unknownReference]),
        ("portfolio-map", #"[{"thing":"A","x":1,"y":2}]"#, #"{\#(axes),"sizeName":"Cost"}"#, [.contradiction]),
        ("portfolio-map", #"[{"thing":"A","x":1,"y":2}]"#, #"{\#(axes),"zoneNames":["Now","Later","Now","Never"],"highlight":"Now"}"#, [.duplicateKey]),
        ("linked-statements", #"[{"statement":"a","link":"so"},{"statement":"b"}]"#, "{}", [.contradiction]),
        ("reasons-and-conclusion", #"[{"reason":"a"},{"reason":"a"}]"#, #"{"conclusion":"c"}"#, [.duplicateKey]),
        ("choice-grid", #"[{"question":"A","option":"a"},{"question":"A","option":"b","chosen":true},{"question":"B","option":"a"}]"#, #"{"questionOrder":["B","A"]}"#, [.contradiction]),
        ("driver-tree", #"[{"driver":"P","combine":"subtract"},{"driver":"S","parent":"P"},{"driver":"C","parent":"P"}]"#, "{}", []),
        ("driver-tree", #"[{"driver":"P","combine":"divide"},{"driver":"S","parent":"P","combine":"add"},{"driver":"T","parent":"X"}]"#, "{}", [.unknownReference, .contradiction, .contradiction]),
        ("question-tree", #"[{"question":"A","parent":"B"},{"question":"B","parent":"A"}]"#, "{}", [.cycle, .cycle]),
        ("steps-and-support", #"[{"part":"step","title":"A"},{"part":"step","title":"B"},{"part":"step","title":"A"}]"#, "{}", [.duplicateKey, .contradiction]),
        ("strategy-house", #"[{"part":"goal","title":"G","details":["x"]},{"part":"pillar","title":"A","details":["x"]},{"part":"pillar","title":"B"}]"#, "{}", [.contradiction]),
        ("argument-steps", #"[{"step":"A"},{"step":"B"},{"step":"C"}]"#, #"{"currentStep":"A","targetStep":"C","turnStep":"B"}"#, []),
        ("argument-steps", #"[{"step":"A"},{"step":"B"},{"step":"C"}]"#, #"{"currentStep":"D","turnStep":"A"}"#, [.unknownReference, .contradiction]),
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
        ("grouped-area-bubble", #"[{"group":"A","x":1,"y":1,"size":0},{"group":"B","x":2,"y":1,"size":0}]"#, nil, [.contradiction]),
        ("grouped-area-bubble", #"[{"group":"A","x":1,"y":1,"size":0},{"group":"A","x":1,"y":1,"size":3}]"#, nil, []),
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
        ("directional-frequency-rose", #"[{"startDeg":90,"endDeg":180,"weight":0},{"startDeg":0,"endDeg":90,"weight":1}]"#, nil, []),
        ("directional-frequency-rose", #"[{"startDeg":0,"endDeg":90,"weight":1},{"startDeg":80,"endDeg":170,"weight":1},{"startDeg":350,"endDeg":10,"weight":1}]"#, nil, [.contradiction, .contradiction]),
        ("directional-frequency-rose", #"[{"startDeg":0,"endDeg":90,"weight":0},{"startDeg":90,"endDeg":120,"weight":0}]"#, nil, [.contradiction, .contradiction]),
    ]

    static let structures: [Case] = [
        ("tidy-tree", #"[{"node":"r"},{"node":"a","parent":"q"},{"node":"a","parent":"r"},{"node":"s"}]"#, nil, [.duplicateKey, .contradiction, .unknownReference]),
        ("tidy-tree", #"[{"node":"r"},{"node":"a","parent":"b"},{"node":"b","parent":"a"}]"#, nil, [.cycle, .cycle]),
        ("indented-tree", #"[{"node":"r"},{"node":"a","parent":"q"},{"node":"a","parent":"r"},{"node":"s"}]"#, nil, [.duplicateKey, .contradiction, .unknownReference]),
        ("indented-tree", #"[{"node":"r"},{"node":"a","parent":"b"},{"node":"b","parent":"a"}]"#, nil, [.cycle, .cycle]),
        ("cluster-dendrogram", #"[{"node":"r"},{"node":"a","parent":"q"},{"node":"a","parent":"r"},{"node":"s"}]"#, nil, [.duplicateKey, .contradiction, .unknownReference]),
        ("cluster-dendrogram", #"[{"node":"r"},{"node":"a","parent":"b"},{"node":"b","parent":"a"}]"#, nil, [.cycle, .cycle]),
        ("icicle", #"[{"node":"r","value":3},{"node":"a","parent":"r","value":3},{"node":"b","parent":"r"}]"#, nil, [.contradiction, .contradiction]),
        ("treemap", #"[{"node":"r","value":3},{"node":"a","parent":"r","value":3},{"node":"b","parent":"r"}]"#, nil, [.contradiction, .contradiction]),
        ("weighted-packed-containment", #"[{"node":"r","value":3},{"node":"a","parent":"r","value":3},{"node":"b","parent":"r"}]"#, nil, [.contradiction, .contradiction]),
        ("arc-network", #"[{"source":"A","target":"B"},{"source":"A","target":"C"},{"source":"B","target":"B"}]"#, #"{"nodeOrder":["A","B"]}"#, [.unknownReference, .cycle]),
        ("directed-network", #"[{"source":"A","target":"B"},{"source":"B","target":"A"},{"source":"A","target":"B"},{"source":"C","target":"C"}]"#, nil, [.duplicateKey, .cycle]),
        ("weighted-adjacency-matrix", #"[{"source":"A","target":"A","weight":1},{"source":"A","target":"C","weight":1}]"#, #"{"nodeOrder":["A"],"unit":"m"}"#, [.unknownReference]),
        ("weighted-adjacency-matrix", #"[{"source":"A","target":"A","weight":1},{"source":"A","target":"B","weight":1},{"source":"B","target":"B","weight":1}]"#, #"{"nodeOrder":["A","B"],"unit":"m"}"#, [.missingPair]),
        ("paired-displacement-arrows", #"[{"id":"A","x1":0,"y1":0,"x2":1,"y2":1},{"id":"A","x1":0,"y1":0,"x2":1,"y2":1}]"#, nil, [.duplicateKey]),
        ("vector-field", #"[{"x":0,"y":0,"u":0,"v":0}]"#, nil, []),
        ("categorical-field-raster", #"[{"x":0,"y":0,"class":"A"},{"x":0,"y":0,"class":"B"}]"#, nil, [.duplicateKey]),
        ("sampled-field-raster", #"[{"x":0,"y":0,"value":1},{"x":1,"y":0,"value":1},{"x":3,"y":0,"value":1}]"#, nil, [.contradiction]),
        ("group-convex-hull", #"[{"group":"A","x":0,"y":0},{"group":"A","x":1,"y":1},{"group":"A","x":3,"y":3},{"group":"B","x":0,"y":0},{"group":"B","x":1,"y":1},{"group":"B","x":3,"y":4}]"#, nil, [.contradiction]),
        ("tile-grid-map", #"[{"region":"A","row":1,"column":1,"value":1},{"region":"B","row":1,"column":1,"value":1}]"#, nil, [.duplicateKey]),
        ("continuous-grid-heatmap", #"[{"x1":0,"x2":2,"y1":0,"y2":1,"value":1},{"x1":1,"x2":3,"y1":0.5,"y2":2,"value":1},{"x1":2,"x2":3,"y1":0,"y2":0.5,"value":1}]"#, nil, [.contradiction]),
        ("continuous-grid-heatmap", #"[{"x1":0,"x2":0,"y1":0,"y2":1,"value":1},{"x1":0,"x2":1,"y1":2,"y2":1,"value":1}]"#, nil, [.contradiction, .contradiction]),
        ("rectangular-binned-bubble", #"[{"x":0.5,"y":0,"count":1},{"x":2.5,"y":1,"count":1}]"#, #"{"binWidthX":1,"binWidthY":1,"countUnit":"n","xUnit":"m","yUnit":"m"}"#, []),
        ("rectangular-binned-bubble", #"[{"x":0,"y":0,"count":1},{"x":1.5,"y":1,"count":1}]"#, #"{"binWidthX":1,"binWidthY":1,"countUnit":"n","xUnit":"m","yUnit":"m"}"#, [.contradiction]),
    ]

    /// Mirrored columns can't show an amount below zero; plain ones can.
    @Test func mirroredColumnsStartAtZero() throws {
        let catalog = try Catalog.bundled(), specimen = try #require(catalog.specimen("temporal-period-column"))
        let data = try JSONValue(json: #"[{"start":"2026-01-01","end":"2026-02-01","value":0},{"start":"2026-02-01","end":"2026-03-01","value":-2}]"#)
        for (mirrored, paths) in [(true, ["data[1].value"]), (false, [])] {
            let findings = try catalog.checkSemantics(data: data, context: specimen.example.context, parameters: JSONValue(json: #"{"mirrored":\#(mirrored)}"#), for: specimen).diagnostics
            #expect(findings.map(\.path) == paths, "\(findings)")
        }
    }

    static let all: [Case] = [comparisons, series, distributions, structures, figures].flatMap(\.self)

    @Test(arguments: all)
    func dataThatBreaksACondition(id: String, data: String, context: String?, kinds: [Kind]) throws {
        let specimen = try #require(catalog.specimen(id))
        let rows = try JSONValue(json: data), context = try context.map { try JSONValue(json: $0) } ?? specimen.example.context
        let check = catalog.checkSemantics(data: rows, context: context, qualifications: DataQualifications(additive: true), for: specimen)
        #expect(check.coverage == .checked)
        #expect(check.diagnostics.map(\.kind) == kinds, "\(id) \(data): \(check.diagnostics)")
        #expect(check.diagnostics.allSatisfy { !$0.path.isEmpty && !$0.message.isEmpty && !$0.suggestion.isEmpty && !($0.message + $0.suggestion).contains("Optional(") })
    }

    @Test func aValleyNeedsItsLowestStep() throws {
        let specimen = try #require(catalog.specimen("argument-steps")), rows = try JSONValue(json: #"[{"step":"A"},{"step":"B"},{"step":"C"}]"#)
        func paths(_ context: String, _ arrangement: String) throws -> [String] {
            try catalog.checkSemantics(data: rows, context: JSONValue(json: context), parameters: JSONValue(json: #"{"arrangement":"\#(arrangement)"}"#), for: specimen).diagnostics.map(\.path)
        }
        #expect(try paths("{}", "valley") == ["parameters.arrangement"] && paths("{}", "stairs").isEmpty)
        #expect(try paths(#"{"turnStep":"B"}"#, "valley").isEmpty)
        // The order of the context decides which step is at an end.
        #expect(try paths(#"{"turnStep":"B","stepOrder":["B","A","C"]}"#, "valley") == ["context.turnStep"])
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
        // The example has columns on the left scale and a line on the right one.
        let combined = try #require(catalog.specimen("combined-period-series"))
        for (view, count) in [(#"{"leftAxis":"data"}"#, 1), (#"{"rightAxis":"data"}"#, 0), (#"{"columns":"stacked"}"#, 0)] {
            let found = catalog.checkSemantics(data: combined.example.data, context: combined.example.context, parameters: try JSONValue(json: view), for: combined).diagnostics
            #expect(found.count == count, "\(view): \(found)")
        }
    }

    @Test(arguments: ["stacked-proportion-column", "diverging-stacked-bar", "horizontal-stacked-composition", "horizontal-stacked-proportion", "radial-part-to-whole",
                      "concentric-ring-composition", "streamgraph", "stacked-absolute-area", "stacked-proportion-area"])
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
        #expect(sorted.subtracting(tested) == ["composition.message-figure", "sample-frequency-histogram", "typography.geometry.glyph-anatomy", "typography.repertoire.glyph-grid"])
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
