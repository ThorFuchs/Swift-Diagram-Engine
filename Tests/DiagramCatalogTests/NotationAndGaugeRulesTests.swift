// SPDX-License-Identifier: Apache-2.0
import Testing
@testable import DiagramCatalog

/// What the schemas can't say about notations, gauges, tables and plans.
@Suite struct NotationAndGaugeRulesTests {
    typealias Kind = SemanticDiagnostic.Kind
    let catalog: Catalog

    init() throws {
        catalog = try bundled.get()
    }

    static let services = #"{"services":[{"service":"A"},{"service":"B","group":"G"}],"groups":[{"group":"G"}]}"#
    static let link = #"[{"source":"A","sourceSide":"left","target":"B","targetSide":"top"}]"#
    static let stops = #"{"unit":"m","stops":[{"stop":"A","x":0,"y":0},{"stop":"B","x":1,"y":0}]}"#
    static let square = "[[0,0],[1,0],[1,1],[0,1]]"

    static let cases: [(String, String, String?, [Kind])] = [
        ("event-model", #"[{"step":1,"kind":"event","name":"E"},{"step":2,"kind":"processor","name":"P","after":[1]},{"step":4,"kind":"command","name":"C","after":[2]}]"#, nil, []),
        ("event-model", #"[{"step":1,"kind":"event","name":"E"},{"step":1,"kind":"command","name":"C","after":[1]},{"step":0,"kind":"event","name":"F","after":[7]}]"#, nil,
         [.duplicateKey, .contradiction, .outOfOrder, .unknownReference]),
        ("railroad-grammar", #"[{"node":"r","kind":"rule","text":"a-b"},{"node":"t","parent":"r","kind":"terminal","text":"\""}]"#, nil, []),
        ("railroad-grammar", #"[{"node":"r","kind":"rule","text":"1"},{"node":"t","parent":"r","kind":"terminal"},{"node":"u","parent":"t","kind":"reference","text":"x"}]"#, nil,
         [.contradiction, .contradiction, .contradiction]),
        ("railroad-grammar", #"[{"node":"r","kind":"rule","text":"a"},{"node":"s","parent":"r","kind":"choice","text":"x"},{"node":"q","kind":"rule","text":"a"},{"node":"o","kind":"reference","text":"a"},{"node":"p","parent":"q","kind":"rule","text":"p"}]"#, nil,
         [.contradiction, .contradiction, .duplicateKey, .contradiction, .contradiction, .contradiction]),
        ("railroad-regex", #"[{"pattern":"[(]a\\)(?:b|c)?"},{"pattern":"(d)+","name":"d"}]"#, nil, []),
        ("railroad-regex", #"[{"pattern":"(a"},{"pattern":"a)"},{"pattern":"[a"},{"pattern":"a\\"},{"pattern":"(?=a)"},{"pattern":"(a)\\1"}]"#, nil, Array(repeating: .contradiction, count: 6)),
        ("railroad-regex", #"[{"pattern":"a","name":"n"},{"pattern":"b","name":"n"}]"#, nil, [.duplicateKey]),
        ("structured-data-inspection", #"[{"node":"l","kind":"list"},{"node":"v","parent":"l","kind":"value","value":null}]"#, nil, []),
        ("structured-data-inspection", #"[{"node":"o","kind":"object"},{"node":"a","parent":"o","kind":"value","key":"k","value":1},{"node":"b","parent":"o","kind":"list","key":"k","value":2},{"node":"c","parent":"b","kind":"value","key":"x","value":1},{"node":"d","parent":"a","kind":"value"},{"node":"e","parent":"o","kind":"object"}]"#, nil,
         [.contradiction, .duplicateKey, .contradiction, .contradiction, .contradiction, .contradiction]),
        ("architecture-topology", link, services, []),
        ("architecture-topology", #"[{"source":"A","sourceSide":"left","target":"A","targetSide":"top"},{"source":"A","sourceSide":"left","target":"C","targetSide":"top"}]"#, services, [.unknownReference, .cycle]),
        ("architecture-topology", link, #"{"services":[{"service":"A"},{"service":"B","group":"X"}],"groups":[{"group":"G","parent":"H"},{"group":"H","parent":"G"},{"group":"E"}]}"#,
         [.unknownReference, .cycle, .cycle, .emptySegment]),
        ("typed-component-network", #"[{"source":"A","target":"C","type":"call"},{"source":"A","target":"A","type":"call"}]"#, #"{"components":[{"component":"A","type":"file"},{"component":"A","type":"node"}]}"#,
         [.duplicateKey, .unknownReference, .cycle]),
        ("styled-network", #"[{"source":"A","target":"B","kind":"k"},{"source":"A","target":"B","kind":"l"}]"#, #"{"kinds":[{"kind":"k","line":"solid"},{"kind":"k","line":"bold"}],"nodes":[{"node":"C","shape":"box"}]}"#,
         [.duplicateKey, .unknownReference, .unknownReference]),
        ("process-chain", #"[{"step":"b","after":["a"]},{"step":"a"}]"#, nil, []),
        ("process-chain", #"[{"step":"a","after":["b"]},{"step":"b","after":["a"]},{"step":"c","after":["a","x"]}]"#, nil, [.cycle, .cycle, .unknownReference]),
        ("bounded-value-gauge", #"[{"label":"L","value":0}]"#, #"{"minimum":0,"maximum":1,"unit":"m"}"#, []),
        ("bounded-value-gauge", #"[{"label":"L","value":2}]"#, #"{"minimum":0,"maximum":1,"unit":"m","zones":[{"upTo":0.5},{"upTo":0.5}]}"#, [.outsideDomain, .outOfOrder, .incompleteRange]),
        ("bounded-value-gauge", #"[{"label":"L","value":1}]"#, #"{"minimum":0,"maximum":1,"unit":"m","zones":[{"upTo":2}]}"#, [.outsideDomain]),
        ("bounded-value-gauge", #"[{"label":"L","value":1}]"#, #"{"minimum":1,"maximum":1,"unit":"m"}"#, [.contradiction]),
        ("concentric-progress-rings", #"[{"category":"A","value":2,"maximum":1},{"category":"A","value":1,"maximum":1}]"#, nil, [.duplicateKey, .outsideDomain]),
        ("liquid-fill-gauge", #"[{"label":"L","value":2}]"#, #"{"maximum":1,"unit":"l"}"#, [.outsideDomain]),
        ("proportional-tile-composition", #"[{"category":"A","value":2},{"category":"A","value":1}]"#, nil, [.duplicateKey]),
        ("regression-with-marginals", #"[{"x":1,"y":2},{"x":1,"y":3}]"#, nil, [.contradiction]),
        ("typed-data-table", #"[{"cells":["a",1,0.5,true]},{"cells":[null,null,null,null]}]"#, #"{"columns":[{"name":"a","type":"text"},{"name":"b","type":"number"},{"name":"c","type":"percent"},{"name":"d","type":"flag"}]}"#, []),
        ("typed-data-table", #"[{"cells":[1,1]},{"cells":["a","1"]},{"cells":["a"]}]"#, #"{"columns":[{"name":"a","type":"text"},{"name":"a","type":"number"}]}"#, [.duplicateKey, .contradiction, .contradiction, .contradiction]),
        ("typed-data-table", #"[{"cells":["a",4,0.5]},{"cells":["b",null,1]}]"#, #"{"columns":[{"name":"a","type":"text"},{"name":"b","type":"number","display":"filledCircle"},{"name":"c","type":"percent","display":"filledCircleWithValue"}]}"#, []),
        ("typed-data-table", #"[{"cells":["a",5,1.5]}]"#, #"{"columns":[{"name":"a","type":"text","display":"filledCircle"},{"name":"b","type":"number","display":"filledCircle"},{"name":"c","type":"percent","display":"filledCircle"}]}"#, [.contradiction, .outsideDomain, .outsideDomain]),
        ("typed-data-table", #"[{"cells":[5]}]"#, #"{"columns":[{"name":"a","type":"number","maximum":5}]}"#, [.contradiction]),
        ("hierarchical-index-table", #"[{"rowGroup":"g","row":"r","columnGroup":"h","column":"c","value":1},{"rowGroup":"g","row":"r","columnGroup":"h","column":"c","value":2}]"#, nil, [.duplicateKey]),
        ("consistent-hash-ring", #"[{"key":"k","position":10},{"key":"k","position":1}]"#, #"{"size":10,"nodes":[{"node":"A","position":1},{"node":"B","position":1},{"node":"A","position":11}]}"#,
         [.duplicateKey, .duplicateKey, .outsideDomain, .outsideDomain]),
        ("venn-weighted-overlap", #"[{"sets":["A"],"size":1},{"sets":["B"],"size":2},{"sets":["A","B"],"size":2}]"#, nil, [.contradiction]),
        ("radial-hierarchy", #"[{"node":"a","value":1},{"node":"b","parent":"a","value":1},{"node":"c"}]"#, nil, [.contradiction, .contradiction]),
        ("weighted-packed-containment", #"[{"node":"a"},{"node":"b","parent":"a","value":1}]"#, nil, []),
        ("chord-flow", #"[{"source":"A","target":"B","value":1},{"source":"B","target":"A","value":1},{"source":"A","target":"B","value":1},{"source":"A","target":"A","value":1}]"#, nil, [.duplicateKey, .cycle]),
        ("weighted-schematic-routes", #"[{"source":"A","target":"B","route":"1","value":1},{"source":"B","target":"A","route":"2","value":1},{"source":"B","target":"C","route":"2","value":1}]"#, stops, [.unknownReference, .duplicateKey]),
        ("planar-region-map", #"[{"region":"R","value":1}]"#, #"{"unit":"m","regions":[{"region":"R","parts":[\#(square)]}]}"#, []),
        ("planar-region-map", #"[{"region":"S","value":1}]"#, #"{"unit":"m","regions":[{"region":"R","parts":[[[0,0],[1,1],[2,2]]]},{"region":"R","parts":[\#(square)]}]}"#, [.duplicateKey, .unknownReference, .contradiction]),
    ]

    @Test(arguments: cases)
    func theRulesFindWhatTheSchemasMiss(id: String, data: String, context: String?, kinds: [Kind]) throws {
        let specimen = try #require(catalog.specimen(id))
        let check = catalog.checkSemantics(data: try JSONValue(json: data), context: try context.map { try JSONValue(json: $0) } ?? specimen.example.context, for: specimen)
        #expect(check.coverage == .checked)
        #expect(check.violations.map(\.kind) == kinds, "\(id) \(data): \(check.violations)")
        #expect(check.violations.allSatisfy { !$0.path.isEmpty && !$0.suggestion.isEmpty })
    }
}
