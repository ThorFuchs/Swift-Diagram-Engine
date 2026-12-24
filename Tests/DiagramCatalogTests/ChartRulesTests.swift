// SPDX-License-Identifier: Apache-2.0
import Testing
@testable import DiagramCatalog

/// What the schemas can't say about the prepared values of the native charts.
@Suite struct ChartRulesTests {
    typealias Kind = SemanticDiagnostic.Kind
    let catalog: Catalog

    init() throws {
        catalog = try Catalog.bundled()
    }

    static let interval = #"{"interval":"confidence","level":0.9,"reference":0,"unit":"m"}"#
    static let nodes = #"{"nodes":[{"id":"a","x":0,"y":0},{"id":"b","x":1,"y":0}]}"#
    static let cases: [(String, String, String?, [Kind])] = [
        ("faceted-category-column", #"[{"panel":"P","category":"A","value":1},{"panel":"Q","category":"A","value":1}]"#, nil, []),
        ("faceted-category-column", #"[{"panel":"P","category":"A","value":1},{"panel":"P","category":"A","value":2}]"#, nil, [.duplicateKey]),
        ("pictorial-magnitude-bar", #"[{"category":"A","value":1200},{"category":"B","value":801}]"#, nil, [.outsideDomain]),
        ("direction-bin-rose", #"[{"startDeg":90,"endDeg":180,"weight":0},{"startDeg":0,"endDeg":90,"weight":1}]"#, nil, []),
        ("direction-bin-rose", #"[{"startDeg":0,"endDeg":90,"weight":1},{"startDeg":80,"endDeg":170,"weight":1},{"startDeg":350,"endDeg":10,"weight":1}]"#, nil, [.contradiction, .contradiction]),
        ("direction-bin-rose", #"[{"startDeg":0,"endDeg":90,"weight":0},{"startDeg":90,"endDeg":120,"weight":0}]"#, nil, [.contradiction, .contradiction]),
        ("prepared-boxplot", #"[{"group":"A","low":1,"q1":1,"median":1,"q3":1,"high":1},{"group":"A","low":1,"q1":3,"median":2,"q3":4,"high":3}]"#, nil,
         [.duplicateKey, .contradiction, .contradiction]),
        ("violin-density", #"[{"group":"A","x":0,"density":0},{"group":"B","x":0,"density":0},{"group":"A","x":0,"density":0}]"#, nil, [.duplicateKey, .contradiction, .contradiction]),
        ("violin-density", #"[{"group":"A","x":0,"density":1},{"group":"B","x":0,"density":0},{"group":"A","x":1,"density":0},{"group":"B","x":5,"density":2}]"#, nil, []),
        ("forest-effect-interval", #"[{"groupID":1,"estimate":2,"lower":1,"upper":3},{"groupID":1.0,"estimate":4,"lower":1,"upper":3}]"#, interval, [.duplicateKey, .contradiction]),
        ("group-interval-estimate", #"[{"groupID":1,"estimate":0,"lower":1,"upper":3}]"#, interval, [.contradiction]),
        ("mean-error-band", #"[{"x":2,"estimate":2,"lower":1,"upper":3},{"x":1,"estimate":2,"lower":2,"upper":2}]"#, interval, [.outOfOrder]),
        ("forecast-interval-bands", #"[{"x":1,"estimate":2,"lower":1,"upper":3}]"#, interval, []),
        ("interval-range-series", #"[{"x":1,"lower":3,"upper":1}]"#, nil, [.contradiction]),
        ("repeated-histograms", #"[{"group":"A","lo":0,"hi":1,"count":1},{"group":"B","lo":0,"hi":1,"count":1},{"group":"A","lo":1,"hi":2,"count":1},{"group":"B","lo":1,"hi":2,"count":0}]"#, nil, []),
        ("repeated-histograms", #"[{"group":"A","lo":0,"hi":1,"count":1},{"group":"B","lo":0,"hi":1,"count":1},{"group":"A","lo":1,"hi":2,"count":1}]"#, nil, [.contradiction]),
        ("repeated-histograms", #"[{"group":"A","lo":0,"hi":1,"count":1},{"group":"A","lo":2,"hi":3,"count":1}]"#, nil, [.incompleteRange]),
        ("bounded-observation-zones", #"[{"x":1,"y":1}]"#, #"{"zone":[0,0,1,1]}"#, []),
        ("bounded-observation-zones", #"[{"x":1,"y":1}]"#, #"{"zone":[0,2,1,2]}"#, [.contradiction]),
        ("faceted-scatter", #"[{"panel":"P","x":1,"y":1},{"panel":"P","x":1,"y":1}]"#, #"{"panels":["Q"]}"#, [.unknownReference]),
        ("polar-position-scatter", #"[{"angle":0,"radius":0}]"#, nil, []),
        ("text-scatter", #"[{"label":"A","x":0,"y":0}]"#, nil, []),
        ("faceted-area-series", #"[{"panel":"P","x":1,"y":1}]"#, nil, [.contradiction]),
        ("faceted-series", #"[{"panel":"P","x":1,"y":1}]"#, nil, []),
        ("faceted-series", #"[{"panel":"P","x":2,"y":1},{"panel":"Q","x":1,"y":1},{"panel":"P","x":1,"y":1}]"#, nil, [.outOfOrder]),
        ("consecutive-period-change", #"[{"period":1,"value":1},{"period":3,"value":1},{"period":2,"value":1}]"#, #"{"stride":1,"unit":"m"}"#, [.incompleteRange, .outOfOrder]),
        ("radial-seasonal-bars", #"[{"phase":4,"value":1},{"phase":4,"value":1},{"phase":5,"value":1}]"#, #"{"cycle":4,"firstPhase":1,"unit":"m"}"#, [.duplicateKey, .outsideDomain]),
        ("ordered-stage-funnel", #"[{"stage":"A","value":0},{"stage":"B","value":0}]"#, #"{"order":["A","C"],"unit":"m"}"#, [.unknownReference, .emptySegment, .contradiction]),
        ("stage-funnel-comparison", #"[{"stage":"A","value":0,"target":1}]"#, #"{"order":["A"],"unit":"m"}"#, []),
        ("weighted-series-path", #"[{"x":1,"y":1,"weight":0},{"x":2,"y":1,"weight":1}]"#, #"{"segmentWeight":"source"}"#, [.contradiction]),
        ("weighted-series-path", #"[{"x":1,"y":1,"weight":0},{"x":2,"y":1,"weight":1}]"#, #"{"segmentWeight":"target"}"#, []),
        ("weighted-series-path", #"[{"x":1,"y":1,"weight":1}]"#, nil, [.contradiction]),
        ("matrix-of-views", #"[{"row":"R","column":"A","values":[1,2]},{"row":"R","column":"B","values":[1,2,3]}]"#, nil, [.contradiction]),
        ("seat-grid", #"[{"row":1,"column":1,"state":"s"},{"row":1,"column":1,"state":"t"},{"row":1,"column":2,"state":"s"}]"#, #"{"aisles":[2]}"#, [.duplicateKey, .contradiction]),
        ("positioned-network", #"[{"source":"a","target":"b"}]"#, nodes, []),
        ("positioned-network", #"[{"source":"a","target":"a"},{"source":"a","target":"c"}]"#, #"{"nodes":[{"id":"a","x":0,"y":0},{"id":"a","x":0,"y":-0.0}]}"#,
         [.duplicateKey, .duplicateKey, .unknownReference, .cycle]),
        ("positioned-routes", #"[{"route":"L","sequence":1,"x":0,"y":0}]"#, nil, [.contradiction]),
        ("planar-route-paths", #"[{"route":"L","sequence":1,"x":0,"y":0},{"route":"L","sequence":1,"x":1,"y":0}]"#, nil, [.duplicateKey]),
        ("tile-grid-map", #"[{"region":"A","row":1,"column":1,"value":0},{"region":"A","row":1,"column":2,"value":0},{"region":"B","row":1,"column":2,"value":0}]"#, nil, [.duplicateKey, .duplicateKey]),
    ]

    @Test(arguments: cases)
    func theRulesFindWhatTheSchemasMiss(id: String, data: String, context: String?, kinds: [Kind]) throws {
        let specimen = try #require(catalog.specimen(id))
        let check = catalog.checkSemantics(data: try JSONValue(json: data), context: try context.map { try JSONValue(json: $0) } ?? specimen.example.context, for: specimen)
        #expect(check.coverage == .checked)
        #expect(check.violations.map(\.kind) == kinds, "\(id) \(data): \(check.violations)")
        #expect(check.violations.allSatisfy { !$0.path.isEmpty && !$0.suggestion.isEmpty })
    }

    @Test func aTableHasALargestSize() throws {
        let specimen = try #require(catalog.specimen("matrix-of-views"))
        let cells = (0..<9).map { #"{"row":"\#($0)","column":"\#($0)","values":[1,2]}"# }.joined(separator: ",")
        let check = catalog.checkSemantics(data: try JSONValue(json: "[\(cells)]"), context: specimen.example.context, for: specimen)
        #expect(check.violations.map(\.kind) == [.gridTooLarge])
    }

    /// A profile id with two placements has a specimen of its own for each.
    @Test(arguments: [("sample-populations/estimate-interval/point-interval-estimate", "group-interval-estimate"),
                      ("keyed-measures/dot/point-interval-estimate", "point-interval-estimate"),
                      ("keyed-measures/polar-area/directional-frequency-rose", "direction-bin-rose"),
                      ("sample-populations/directional/directional-frequency-rose", "directional-frequency-rose")])
    func oneProfileIDInTwoFamilies(selector: String, id: String) throws {
        #expect(catalog.specimens(for: try #require(ProfileSelector(selector))).map(\.id) == [id])
    }
}
