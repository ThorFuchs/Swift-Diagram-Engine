// SPDX-License-Identifier: Apache-2.0
import Testing
@testable import DiagramCatalog

/// What the schemas can't say about observations, samples, sets and flows.
@Suite struct SampleRulesTests {
    typealias Kind = SemanticDiagnostic.Kind
    let catalog: Catalog

    init() throws {
        catalog = try bundled.get()
    }

    static let grid = #"{"x":0,"y":0,"value":1},{"x":1,"y":0,"value":2},{"x":0,"y":1,"value":3}"#
    static let cases: [(String, String, String?, String?, [Kind])] = [
        ("beeswarm", #"[{"group":"A","value":1},{"group":"A","value":1}]"#, nil, nil, []),
        ("image-scatter", #"[{"x":1,"y":1,"asset":"boat"},{"x":1,"y":1,"asset":"ship"}]"#, nil, nil, [.unknownReference]),
        ("image-beeswarm", #"[{"value":1,"label":"A","glyph":"a"}]"#, #"{"unit":"m","pictures":[{"picture":"a","image":"x"},{"picture":"a","image":"y"}]}"#, nil, [.duplicateKey]),
        ("bivariate-density-contours", #"[{"x":1,"y":1},{"x":1,"y":1}]"#, nil, nil, [.contradiction]),
        ("weighted-density-contours", #"[{"x":1,"y":1,"weight":2},{"x":2,"y":1,"weight":0}]"#, nil, nil, [.contradiction]),
        ("weighted-density-contours", #"[{"x":1,"y":1,"weight":2},{"x":2,"y":1,"weight":0.5}]"#, nil, nil, []),
        ("stem-and-leaf", #"[{"stem":1,"leaf":0},{"stem":100,"leaf":0}]"#, nil, nil, []),
        ("stem-and-leaf", #"[{"stem":1,"leaf":0},{"stem":101,"leaf":0}]"#, nil, nil, [.outsideDomain]),
        ("hypothetical-outcome-swarm", #"[{"frame":1,"value":1},{"frame":2,"value":1}]"#, nil, nil, []),
        ("hypothetical-outcome-swarm", #"[{"frame":1,"value":1},{"frame":2,"value":1},{"frame":2,"value":3}]"#, nil, #"{"frameIndex":0}"#, [.contradiction, .unknownReference]),
        ("regression-interval-scatter", #"[{"x":1,"y":1},{"x":2,"y":1}]"#, nil, nil, [.contradiction]),
        ("regression-interval-scatter", #"[{"x":1,"y":1},{"x":1,"y":2},{"x":1,"y":3}]"#, nil, nil, [.contradiction]),
        ("stratified-regression", #"[{"group":"A","x":1,"y":1},{"group":"A","x":2,"y":1},{"group":"B","x":1,"y":1},{"group":"B","x":1,"y":2}]"#, nil, nil, [.contradiction]),
        ("wiggle-streamgraph", #"[{"series":"A","x":1,"y":1},{"series":"A","x":2,"y":1},{"series":"B","x":1,"y":1}]"#, #"{"xUnit":"a","yUnit":"b","seriesOrder":["A","B"]}"#, nil, [.missingPair]),
        ("wiggle-streamgraph", #"[{"series":"A","x":1,"y":1},{"series":"A","x":2,"y":1},{"series":"A","x":2,"y":1}]"#, #"{"xUnit":"a","yUnit":"b","seriesOrder":["B"]}"#, nil,
         [.unknownReference, .emptySegment, .duplicateKey]),
        ("wiggle-streamgraph", #"[{"series":"A","x":1,"y":1}]"#, #"{"xUnit":"a","yUnit":"b","seriesOrder":["A"]}"#, nil, [.contradiction]),
        ("folded-horizon-series", #"[{"x":1,"value":1},{"x":1,"value":-9}]"#, nil, nil, [.duplicateKey, .contradiction]),
        ("folded-horizon-series", #"[{"x":1,"value":1},{"x":2,"value":-9}]"#, nil, #"{"bandCount":3,"bandWidth":3}"#, []),
        ("folded-horizon-series", #"[{"x":1,"value":1},{"x":2,"value":-9}]"#, nil, #"{"bandCount":2,"bandWidth":3}"#, [.outsideDomain]),
        ("sampled-contours", "[\(grid)]", nil, nil, [.incompleteRange]),
        ("sampled-contours", #"[\#(grid),{"x":1,"y":1,"value":1}]"#, nil, nil, []),
        ("sampled-contours", #"[\#(grid),{"x":1,"y":1,"value":1},{"x":1,"y":1,"value":2}]"#, nil, nil, [.contradiction]),
        ("sampled-contours", #"[{"x":0,"y":0,"value":1},{"x":1,"y":0,"value":1}]"#, nil, nil, [.incompleteRange, .contradiction]),
        ("delaunay-neighborhood", #"[{"x":0,"y":0},{"x":1,"y":1},{"x":3,"y":3}]"#, nil, nil, [.contradiction]),
        ("delaunay-neighborhood", #"[{"x":0.1,"y":0.1},{"x":0.2,"y":0.2},{"x":0.3,"y":0.3}]"#, nil, nil, [.contradiction]),
        ("delaunay-neighborhood", #"[{"x":0,"y":0},{"x":1,"y":1},{"x":3,"y":0}]"#, #"{"xUnit":"km","yUnit":"h"}"#, nil, [.contradiction]),
        ("planar-voronoi", #"[{"site":"A","x":0,"y":0},{"site":"A","x":1,"y":1}]"#, nil, nil, [.duplicateKey]),
        ("planar-voronoi", #"[{"site":"A","x":0,"y":0},{"site":"B","x":-0.0,"y":0}]"#, nil, nil, [.contradiction]),
        ("raincloud-distribution", #"[{"group":"A","value":1},{"group":"A","value":1},{"group":"B","value":1},{"group":"B","value":2}]"#, nil, nil, [.contradiction]),
        ("scatterplot-matrix", #"[{"id":"a","dimension":"P","value":1},{"id":"b","dimension":"P","value":2}]"#, nil, nil, [.contradiction]),
        ("scatterplot-matrix", #"[{"id":"a","dimension":"P","value":1},{"id":"b","dimension":"P","value":1},{"id":"a","dimension":"Q","value":1}]"#, nil, nil, [.contradiction, .missingPair, .contradiction]),
        ("prepared-sankey", #"[{"source":"A","target":"B","weight":0.3},{"source":"B","target":"C","weight":0.1},{"source":"B","target":"D","weight":0.2}]"#, nil, nil, []),
        ("prepared-sankey", #"[{"source":"A","target":"B","weight":3},{"source":"B","target":"C","weight":1}]"#, nil, nil, [.contradiction]),
        ("prepared-sankey", #"[{"source":"A","target":"B","weight":1},{"source":"B","target":"A","weight":1},{"source":"C","target":"C","weight":1}]"#, nil, nil, [.cycle, .cycle]),
        ("prepared-sankey", #"[{"source":"A","target":"B","weight":1},{"source":"A","target":"B","weight":1}]"#, nil, nil, [.duplicateKey]),
        ("prepared-parallel-sets", #"[{"path":"p","stage":"1","category":"A","weight":1},{"path":"p","stage":"2","category":"B","weight":2},{"path":"q","stage":"1","category":"A","weight":1},{"path":"q","stage":"3","category":"B","weight":1}]"#,
         #"{"weightUnit":"t","stageOrder":["1","2"]}"#, nil, [.unknownReference, .contradiction, .missingPair]),
        ("upset-intersections", #"[{"intersection":"p","set":"A","included":1,"count":1},{"intersection":"q","set":"A","included":1,"count":1}]"#, nil, nil, [.contradiction]),
        ("upset-intersections", #"[{"intersection":"p","set":"A","included":1,"count":1},{"intersection":"p","set":"B","included":1,"count":2},{"intersection":"q","set":"A","included":1,"count":1}]"#, nil, nil, [.contradiction, .missingPair]),
        ("frequency-sequence-logo", #"[{"position":1,"symbol":"A","fraction":0.333},{"position":1,"symbol":"C","fraction":0.333},{"position":1,"symbol":"G","fraction":0.333}]"#, nil, nil, []),
        ("frequency-sequence-logo", #"[{"position":1,"symbol":"A","fraction":0.9},{"position":2,"symbol":"X","fraction":1},{"position":2,"symbol":"C","fraction":0.1},{"position":4,"symbol":"A","fraction":1}]"#, nil, nil,
         [.unknownReference, .contradiction, .exceedsWhole, .incompleteRange]),
    ]

    @Test(arguments: cases)
    func theRulesFindWhatTheSchemasMiss(id: String, data: String, context: String?, parameters: String?, kinds: [Kind]) throws {
        let specimen = try #require(catalog.specimen(id))
        let check = catalog.checkSemantics(data: try JSONValue(json: data), context: try context.map { try JSONValue(json: $0) } ?? specimen.example.context,
                                           parameters: try parameters.map { try JSONValue(json: $0) }, for: specimen)
        #expect(check.coverage == .checked)
        #expect(check.violations.map(\.kind) == kinds, "\(id) \(data): \(check.violations)")
        #expect(check.violations.allSatisfy { !$0.path.isEmpty && !$0.suggestion.isEmpty })
    }

    @Test func picturesCountAsOftenAsTheyAreDrawn() throws {
        let context = JSONValue.object(["pictures": .array([.object(["picture": .string("a"), "image": .string(String(repeating: "A", count: 300_000))])])])
        func paths(_ rows: Int) -> [String]? {
            let data = Array(repeating: JSONValue.object(["glyph": .string("a")]), count: rows)
            return SemanticRules.sampleFindings("image-beeswarm", rows: data, context: context, parameters: nil)?.map(\.path)
        }
        #expect(paths(10) == [])
        #expect(paths(11) == ["context.pictures"])
    }
}
