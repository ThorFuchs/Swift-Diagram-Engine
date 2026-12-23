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
