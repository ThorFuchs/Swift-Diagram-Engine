// SPDX-License-Identifier: Apache-2.0
import Testing
@testable import DiagramCatalog

/// What the schemas can't say about observations and samples in a plane.
@Suite struct SampleRulesTests {
    typealias Kind = SemanticDiagnostic.Kind
    let catalog: Catalog

    init() throws {
        catalog = try Catalog.bundled()
    }

    static let grid = #"{"x":0,"y":0,"value":1},{"x":1,"y":0,"value":2},{"x":0,"y":1,"value":3}"#
    static let cases: [(String, String, String?, String?, [Kind])] = [
        ("beeswarm", #"[{"group":"A","value":1},{"group":"A","value":1}]"#, nil, nil, []),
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
}
