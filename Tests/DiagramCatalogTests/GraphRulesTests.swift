// SPDX-License-Identifier: Apache-2.0
import Testing
@testable import DiagramCatalog

/// What the schemas can't say about links, trees and structures.
@Suite struct GraphRulesTests {
    typealias Kind = SemanticDiagnostic.Kind
    let catalog: Catalog

    init() throws {
        catalog = try Catalog.bundled()
    }

    static let cases: [(String, String, String, [Kind])] = [
        ("control-flow", #"[{"source":"A","target":"B"},{"source":"A","target":"B"}]"#, "{}", [.duplicateKey]),
        ("control-flow", #"[{"source":"A","target":"B","label":"x"},{"source":"A","target":"B","label":"y"}]"#, "{}", []),
        ("control-flow", #"[{"source":"A","target":"B"}]"#, #"{"nodes":[{"node":"A"}]}"#, [.unknownReference]),
        ("control-flow", #"[{"source":"A","target":"B"}]"#, #"{"nodes":[{"node":"A"},{"node":"B"},{"node":"A"}]}"#, [.duplicateKey]),
        ("control-flow", #"[{"source":"A","target":"B"}]"#, #"{"nodes":[{"node":"A","kind":"end"},{"node":"B","kind":"start"}]}"#,
         [.contradiction, .contradiction]),
        ("control-flow", #"[{"source":"A","target":"B"}]"#, #"{"nodes":[{"node":"A","kind":"decision"},{"node":"B"}]}"#, [.contradiction]),
        ("control-flow", #"[{"source":"A","target":"B","label":"x"},{"source":"A","target":"C","label":"x"}]"#,
         #"{"nodes":[{"node":"A","kind":"decision"},{"node":"B"},{"node":"C"}]}"#, [.contradiction]),
        ("state-transition", #"[{"source":"A","target":"B","event":"e"},{"source":"A","target":"C","event":"e"}]"#, #"{"initial":"A"}"#, [.duplicateKey]),
        ("state-transition", #"[{"source":"A","target":"B","event":"e","guard":"x"},{"source":"A","target":"C","event":"e"}]"#, #"{"initial":"A"}"#, []),
        ("state-transition", #"[{"source":"A","target":"B"}]"#, #"{"initial":"X","final":["Y"]}"#, [.unknownReference, .unknownReference]),
        ("state-transition", #"[{"source":"A","target":"B"},{"source":"B","target":"A"}]"#, #"{"initial":"A","final":["B"]}"#, [.contradiction]),
        ("state-transition", #"[{"source":"A","target":"B"},{"source":"C","target":"A"}]"#, #"{"initial":"A"}"#, [.unreachable]),
        ("sequence-interaction", #"[{"source":"A","target":"B","text":"x"},{"source":"B","target":"A","text":"y","kind":"reply"},{"source":"B","target":"A","text":"z","kind":"reply"}]"#,
         "{}", [.contradiction]),
        ("sequence-interaction", #"[{"source":"A","target":"B","text":"x","kind":"message"},{"source":"B","target":"A","text":"y","kind":"reply"}]"#, "{}", [.contradiction]),
        ("sequence-interaction", #"[{"source":"A","target":"B","text":"x"}]"#, #"{"participants":[{"participant":"A"}]}"#, [.unknownReference]),
        ("entity-relationship", #"[{"entity":"A","attribute":"id","type":"int"},{"entity":"A","attribute":"id","type":"text"},{"entity":"B","attribute":"id","type":"int"}]"#,
         #"{"relationships":[{"source":"A","target":"C","sourceCount":"one","targetCount":"one"}]}"#, [.duplicateKey, .unknownReference]),
        ("uml-class", #"[{"class":"A","member":"f","section":"operation"},{"class":"A","member":"f","section":"operation","parameters":"x"}]"#, "{}", []),
        ("uml-class", #"[{"class":"A","member":"f","parameters":"x"},{"class":"A","member":"v","section":"value"}]"#, "{}", [.contradiction, .contradiction]),
        ("uml-class", "[]", #"{"classes":[{"class":"A"},{"class":"B"}],"relations":[{"source":"A","target":"B","kind":"inheritance"},{"source":"B","target":"A","kind":"inheritance"}]}"#,
         [.cycle]),
        ("uml-class", "[]", #"{"classes":[{"class":"A"}],"relations":[{"source":"A","target":"A","kind":"association"},{"source":"A","target":"A","kind":"inheritance"}]}"#, [.cycle]),
        ("uml-class", "[]", #"{"classes":[{"class":"A"},{"class":"B"}],"relations":[{"source":"A","target":"B","kind":"realization"}]}"#, [.contradiction]),
        ("mindmap", #"[{"node":"A"},{"node":"B","parent":"A"},{"node":"B","parent":"A"}]"#, "{}", [.duplicateKey]),
        ("mindmap", #"[{"node":"A"},{"node":"B"}]"#, "{}", [.contradiction]),
        ("mindmap", #"[{"node":"A"},{"node":"B","parent":"X"}]"#, "{}", [.unknownReference]),
        // The rows below a circle are fine once the circle is.
        ("work-breakdown", #"[{"node":"R"},{"node":"A","parent":"B"},{"node":"B","parent":"A"},{"node":"C","parent":"A"}]"#, "{}", [.cycle, .cycle]),
        ("work-breakdown", #"[{"node":"A","parent":"B"},{"node":"B","parent":"A"}]"#, "{}", [.contradiction, .cycle, .cycle]),
        ("user-journey", #"[{"section":"A","step":"x","score":1},{"section":"B","step":"x","score":1},{"section":"A","step":"x","score":2}]"#, "{}",
         [.duplicateKey, .contradiction]),
        ("user-journey", #"[{"section":"A","step":"x","score":1},{"section":"A","step":"y","score":1},{"section":"B","step":"x","score":1}]"#, "{}", []),
        ("kanban-workflow", #"[{"column":"A","card":"x"},{"column":"B","card":"x"}]"#, #"{"columns":["A","C"]}"#, [.duplicateKey, .unknownReference]),
        ("packet-layout", #"[{"field":"x","bits":1},{"field":"x","bits":2}]"#, "{}", []),
        ("ishikawa-cause-effect", #"[{"node":"A"}]"#, "{}", [.contradiction]),
        ("radial-node-tree", #"[{"node":"A"},{"node":"B"}]"#, "{}", [.contradiction]),
        ("packed-containment", #"[{"node":"A"},{"node":"B","parent":"X"}]"#, "{}", [.unknownReference]),
        ("force-network", #"[{"source":"A","target":"B"},{"source":"B","target":"A"}]"#, "{}", [.duplicateKey]),
        ("circular-network", #"[{"source":"A","target":"B"},{"source":"B","target":"A"}]"#, #"{"directed":true}"#, []),
        ("radial-network", #"[{"source":"A","target":"B"},{"source":"C","target":"B"}]"#, #"{"center":"A"}"#, []),
        ("radial-network", #"[{"source":"A","target":"B"},{"source":"C","target":"D"}]"#, #"{"center":"A"}"#, [.unreachable]),
        ("radial-network", #"[{"source":"A","target":"B"}]"#, #"{"center":"X"}"#, [.unknownReference]),
        ("clustered-network", #"[{"source":"A","target":"B"}]"#, #"{"nodes":[{"node":"A"},{"node":"A"}]}"#, [.duplicateKey, .unknownReference, .contradiction]),
        ("rank-constrained-network", #"[{"source":"A","target":"B"}]"#, #"{"levels":["x"],"nodes":[{"node":"A","level":"x"},{"node":"B","level":"y"}]}"#, [.unknownReference]),
        ("network-topology", #"[{"network":"N","host":"A"},{"network":"N","host":"B"},{"network":"M","host":"A"}]"#, #"{"networks":[{"network":"N"}]}"#, [.unknownReference]),
        ("network-topology", #"[{"network":"N","host":"A","address":".1"},{"network":"N","host":"B","address":".1"},{"network":"M","host":"B","address":".1"}]"#, "{}", [.duplicateKey]),
        ("swimlane-process", #"[{"source":"A","target":"B"}]"#, #"{"nodes":[{"node":"A","lane":"L","kind":"end"}]}"#, [.unknownReference, .contradiction]),
        ("use-case", #"[{"source":"A","target":"B"},{"source":"A","target":"x"},{"source":"x","target":"y"}]"#, #"{"actors":[{"actor":"A"},{"actor":"B"}]}"#,
         [.contradiction, .contradiction]),
        ("use-case", #"[{"source":"x","target":"y","kind":"include"},{"source":"A","target":"x","kind":"extend"},{"source":"x","target":"x","kind":"include"}]"#,
         #"{"actors":[{"actor":"A"}]}"#, [.contradiction, .contradiction]),
        ("requirement-traceability", #"[{"requirement":"R","text":"r"},{"requirement":"S","text":"s"}]"#,
         #"{"elements":[{"element":"E"}],"relations":[{"source":"R","target":"S","kind":"contains"},{"source":"S","target":"R","kind":"contains"},{"source":"E","target":"R","kind":"satisfies"},{"source":"R","target":"E","kind":"verifies"},{"source":"R","target":"E","kind":"traces"}]}"#,
         [.cycle, .contradiction]),
        ("requirement-traceability", #"[{"requirement":"R","text":"r"}]"#, #"{"elements":[{"element":"R"}],"relations":[{"source":"X","target":"R","kind":"satisfies"}]}"#,
         [.contradiction, .unknownReference]),
        ("c4-system-context", #"[{"source":"A","target":"B","label":"x"}]"#, #"{"elements":[{"element":"A","kind":"person"},{"element":"B","kind":"externalSystem"}]}"#, [.contradiction]),
        ("c4-container", #"[{"source":"A","target":"B","label":"x"}]"#,
         #"{"system":"S","elements":[{"element":"A","kind":"person","technology":"t"},{"element":"B","kind":"queue","technology":"t"}]}"#, [.contradiction]),
        ("component-interface", #"[{"component":"A","interface":"I","role":"provides"},{"component":"A","interface":"I","role":"requires"},{"component":"B","interface":"J","role":"requires"}]"#,
         #"{"components":[{"component":"C"}]}"#, [.duplicateKey, .unknownReference, .contradiction]),
        ("deployment-topology", #"[{"node":"A","kind":"artifact"},{"node":"B","parent":"A","kind":"node"},{"node":"C","kind":"node"}]"#,
         #"{"links":[{"source":"C","target":"X"}]}"#, [.contradiction, .unknownReference]),
        ("object-instance", #"[{"object":"A","attribute":"x","value":1},{"object":"A","attribute":"x","value":2}]"#,
         #"{"objects":[{"object":"B"}],"links":[{"source":"A","target":"B"},{"source":"A","target":"C"}]}"#, [.duplicateKey, .unknownReference]),
        ("gantt-task-schedule", #"[{"task":"A","start":"2027-02-30"},{"task":"B","start":"2027-03-02","end":"2027-03-01"},{"task":"B","start":"2027-03-02"}]"#, "{}",
         [.duplicateKey, .invalidDate, .contradiction]),
        ("gantt-task-schedule", #"[{"task":"A","section":"S","start":"2027-03-01"},{"task":"A","start":"2027-03-01"},{"task":"B","section":"S","start":"2027-03-01"}]"#, "{}",
         [.contradiction, .contradiction]),
        ("ordered-event-timeline", #"[{"period":"1","event":"A"},{"period":"2","event":"A"},{"period":"1","event":"A"}]"#, "{}", [.duplicateKey, .contradiction]),
        ("ordered-event-timeline", #"[{"section":"S","period":"1","event":"A"},{"section":"T","period":"1","event":"B"}]"#, "{}", [.contradiction]),
        ("rank-constrained-event-timeline", #"[{"period":"1","event":"A"},{"period":"2","event":"B"}]"#, #"{"links":[{"source":"B","target":"A"},{"source":"A","target":"X"}]}"#,
         [.unknownReference, .contradiction]),
        ("rank-constrained-event-timeline", #"[{"period":"1","event":"A"},{"period":"2","event":"B"}]"#, #"{"periods":["2"],"links":[{"source":"B","target":"A"}]}"#, [.unknownReference]),
        ("rank-constrained-event-timeline", #"[{"period":"1","event":"A"},{"period":"2","event":"B"}]"#, #"{"periods":["2","1"],"links":[{"source":"B","target":"A"}]}"#, []),
        ("state-timing-traces", #"[{"signal":"A","time":0,"state":"x"},{"signal":"A","time":0,"state":"y"},{"signal":"B","time":2,"state":"x"},{"signal":"A","time":9,"state":"y"},{"signal":"A","time":5,"state":"x"}]"#,
         #"{"unit":"s","end":8}"#, [.duplicateKey, .contradiction, .contradiction, .contradiction]),
        ("commit-history", #"[{"commit":"1","branch":"a"},{"commit":"2","branch":"b"},{"commit":"3","branch":"c"},{"commit":"3","branch":"a","merges":"a"}]"#,
         #"{"branches":[{"branch":"c","from":"d"},{"branch":"d","from":"a"}]}"#, [.duplicateKey, .unknownReference, .contradiction, .contradiction, .unknownReference]),
        ("commit-history", #"[{"commit":"1","branch":"a","merges":"b"},{"commit":"2","branch":"b"}]"#, #"{"branches":[{"branch":"a","from":"b"},{"branch":"b","from":"a"}]}"#,
         [.contradiction, .contradiction]),
        ("c4-deployment", #"[{"node":"N","kind":"node"},{"node":"A","kind":"container"},{"node":"B","kind":"container","parent":"N"},{"node":"C","kind":"queue","parent":"B"}]"#,
         #"{"links":[{"source":"B","target":"N","label":"x"}]}"#, [.contradiction, .contradiction, .unknownReference]),
        ("enterprise-architecture", #"[{"source":"A","target":"B"},{"source":"A","target":"C"}]"#,
         #"{"elements":[{"element":"A","layer":"business","kind":"actor"},{"element":"B","layer":"technology","kind":"actor"}]}"#, [.unknownReference, .contradiction]),
        ("block-layout", #"[{"block":"A"},{"block":"B","span":2},{"block":"C","gap":1}]"#, #"{"columns":2,"links":[{"source":"A","target":"X"}]}"#,
         [.contradiction, .unknownReference]),
        ("block-layout", #"[{"block":"A"},{"block":"B","gap":1,"span":2}]"#, #"{"columns":2}"#, []),
        ("agent-workflow", #"[{"source":"A","target":"B"},{"source":"B","target":"A"}]"#, #"{"nodes":[{"node":"A","kind":"input"},{"node":"B","kind":"decision"}]}"#,
         [.contradiction, .contradiction]),
        ("entity-relationship-chen", #"[{"owner":"A","attribute":"x"},{"owner":"A","attribute":"x"},{"owner":"X","attribute":"x"}]"#,
         #"{"weak":["Y"],"relationships":[{"relationship":"A","source":"A","target":"B","sourceCount":"1","targetCount":"1"}]}"#,
         [.duplicateKey, .contradiction, .unknownReference, .unknownReference]),
        ("record-port-network", #"[{"node":"A","port":"i","side":"in"},{"node":"B","port":"o","side":"out"},{"node":"B","port":"o"}]"#,
         #"{"links":[{"source":"A","sourcePort":"i","target":"B","targetPort":"x"}]}"#, [.duplicateKey, .contradiction, .unknownReference]),
        ("linked-data-structure", #"[{"node":"A","field":"x","value":1,"target":"A"},{"node":"A","field":"y","target":"B"},{"node":"A","field":"z"},{"node":"A","field":"n","target":"A"}]"#, "{}",
         [.contradiction, .unknownReference]),
        ("cynefin-context-framework", #"[{"domain":"clear","item":"x"},{"domain":"complex","item":"x"}]"#, #"{"moves":[{"source":"clear","target":"clear"}]}"#,
         [.duplicateKey, .contradiction]),
        ("wardley-map", #"[{"component":"A","visibility":0.5,"evolution":0.5,"evolvesTo":0.4}]"#, #"{"links":[{"source":"A","target":"B"}]}"#,
         [.contradiction, .contradiction, .unknownReference]),
        ("venn-membership-regions", #"[{"sets":["A"],"size":2},{"sets":["B"],"size":5},{"sets":["B","A"],"size":3},{"sets":["A","B"],"size":1}]"#, "{}", [.duplicateKey, .contradiction]),
        ("venn-membership-regions", #"[{"sets":["A"],"size":5},{"sets":["B"],"size":5},{"sets":["C"],"size":5},{"sets":["A","B","C"],"size":1}]"#, "{}",
         [.contradiction, .contradiction, .contradiction]),
        ("venn-membership-regions", #"[{"sets":["A"],"size":5},{"sets":["A","X"],"size":1}]"#, "{}", [.unknownReference, .contradiction]),
        ("tournament-bracket", #"[{"match":"1","first":"A","second":"B","winner":"A","next":"F"},{"match":"2","first":"C","second":"D","winner":"D","next":"F"},{"match":"F","first":"A","second":"C","winner":"X"}]"#, "{}",
         [.contradiction, .contradiction]),
        ("tournament-bracket", #"[{"match":"1","next":"F"},{"match":"2","next":"F"},{"match":"3","next":"F"},{"match":"4","next":"X"},{"match":"F"},{"match":"G"}]"#, "{}",
         [.contradiction, .unknownReference, .contradiction]),
        ("tournament-bracket", #"[{"match":"1","next":"2"},{"match":"2","next":"1"}]"#, "{}", [.contradiction, .cycle, .cycle]),
    ]

    @Test(arguments: cases.indices)
    func structuresKeepTheirRules(index: Int) throws {
        let (id, data, context, expected) = Self.cases[index]
        let specimen = try #require(catalog.specimen(id))
        let input = try JSONValue(json: data), extra = try specimen.input.contextSchema == nil ? nil : JSONValue(json: context)
        #expect(catalog.validate(data: input, context: extra, parameters: nil, for: specimen).isEmpty, "the schemas accept it")
        let check = catalog.checkSemantics(data: input, context: extra, for: specimen)
        #expect(check.coverage == .checked)
        #expect(check.violations.map(\.kind) == expected, "\(id) \(index): \(check.violations)")
    }

    @Test func theExamplesFollowTheirRules() throws {
        for id in Set(Self.cases.map(\.0)) {
            let specimen = try #require(catalog.specimen(id))
            #expect(catalog.checkSemantics(data: specimen.example.data, context: specimen.example.context, for: specimen).violations == [], "\(id)")
        }
    }
}
