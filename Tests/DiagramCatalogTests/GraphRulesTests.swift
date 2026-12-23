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
