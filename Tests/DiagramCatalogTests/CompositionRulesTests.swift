// SPDX-License-Identifier: Apache-2.0
import Testing
@testable import DiagramCatalog

/// What the schemas can't say about cards, boards and freeform compositions.
@Suite struct CompositionRulesTests {
    typealias Kind = SemanticDiagnostic.Kind
    let catalog: Catalog

    init() throws {
        catalog = try bundled.get()
    }

    static let metric = #""card":"metric","title":"M","value":1"#
    static let note = #""card":"note","title":"N","text":"t""#

    static let cases: [(String, String, String?, [Kind])] = [
        ("composition.delta-card", #"[{"title":"T","value":1,"baseline":0}]"#, nil, [.contradiction]),
        ("composition.progress-card", #"[{"title":"T","value":3}]"#, #"{"minimum":0,"maximum":2}"#, [.outsideDomain]),
        ("composition.progress-card", #"[{"title":"T","value":0}]"#, #"{"minimum":0,"maximum":0}"#, [.contradiction]),
        ("composition.range-card", #"[{"title":"T","lower":2,"upper":1,"reference":9}]"#, #"{"minimum":0,"maximum":5}"#, [.outsideDomain, .contradiction]),
        ("composition.trend-card", #"[{"label":"a","value":1},{"label":"a","value":2}]"#, nil, [.duplicateKey]),
        ("composition.comparison-card", #"[{"title":"a","value":1},{"title":"a","value":2}]"#, nil, [.duplicateKey]),
        ("composition.fact-sheet", #"[{"group":"g","label":"a","value":1},{"group":"h","label":"a","value":1},{"group":"g","label":"a","value":null}]"#, nil, [.duplicateKey]),
        ("composition.fact-board", #"[{"group":"g","label":"a","value":1}]"#, #"{"title":"T","cards":[{\#(metric)},{"card":"metric","title":"M"}]}"#, [.contradiction]),
        ("composition.executive-summary", #"[{"title":"a","value":1}]"#, #"{"title":"T","cards":[{\#(note),"value":1}]}"#, [.contradiction]),
        ("composition.profile-sheet", #"[{"label":"a","value":1}]"#, #"{"name":"N","portrait":"p"}"#, [.contradiction]),
        ("composition.explanatory-figure", #"[{"term":"a","text":"t"}]"#, #"{"title":"T","figure":{"card":"trend","title":"M","value":1}}"#, [.contradiction, .contradiction]),
        ("composition.card-collection", #"[{\#(metric),"unit":"m"},{\#(note),"unit":"m"},{"card":"status","title":"S","text":"t"}]"#, nil, [.contradiction, .contradiction]),
        ("composition.side-by-side", #"[{"panel":"a",\#(metric)},{"panel":"a",\#(note)}]"#, nil, [.contradiction]),
        ("composition.side-by-side", #"[{"panel":"a",\#(metric)},{"panel":"b",\#(note)},{"panel":"c",\#(note)}]"#, nil, [.contradiction]),
        ("composition.before-after", #"[{"moment":"after",\#(metric)},{"moment":"after",\#(note)}]"#, nil, [.contradiction]),
        ("composition.small-multiples", #"[{"panel":"p","label":"a","value":1},{"panel":"p","label":"b","value":9},{"panel":"q","label":"b","value":1},{"panel":"q","label":"a","value":1}]"#,
         #"{"minimum":0,"maximum":5}"#, [.contradiction, .outsideDomain]),
        ("composition.freeform", #"[{"node":"r","kind":"row"},{"node":"t","parent":"r","kind":"text"},{"node":"g","parent":"r","kind":"grid"},{"node":"d","parent":"t","kind":"divider","length":4}]"#, nil,
         [.contradiction, .contradiction, .contradiction, .contradiction]),
        ("composition.freeform", #"[{"node":"r","kind":"row"},{"node":"s","kind":"spacer","length":1},{"node":"e","parent":"x","kind":"ellipse","width":1,"height":1}]"#, nil,
         [.contradiction, .unknownReference, .contradiction]),
        ("composition.message-figure", #"[{"part":"point","text":"t"},{"part":"number","text":"t","speaker":"s"}]"#, nil, [.contradiction, .contradiction, .contradiction]),
        ("composition.message-figure", #"[{"part":"diagram","text":"t","value":"1"},{"part":"quote","text":"t","title":"x"}]"#, nil, [.contradiction, .contradiction, .contradiction]),
    ]

    /// A diagram in a figure is held to the contract of its own type, with paths that lead into it.
    @Test func aDiagramInAFigureIsCheckedToo() throws {
        let specimen = try #require(catalog.specimen("composition.message-figure"))
        func rows(_ diagram: String) throws -> JSONValue { try JSONValue(json: #"[{"part":"point","text":"t"},{"part":"diagram","text":"t","diagram":\#(diagram)}]"#) }
        func violations(_ diagram: String) throws -> [String] {
            try catalog.validate(data: rows(diagram), context: specimen.example.context, for: specimen).map(\.description)
        }
        let own = "role-structured/argument/argument-steps"
        #expect(try violations(#"{"type":"\#(own)","data":[{"step":"A"},{"step":"B"}]}"#).isEmpty)
        #expect(try violations(#"{"type":"\#(own)","data":[{"step":"A"},{"step":1}]}"#).contains { $0.hasPrefix("data[1].diagram.data[1].step: ") })
        #expect(try violations(#"{"type":"a/b/c","data":[]}"#) == ["data[1].diagram.type: there is no diagram type a/b/c"])
        #expect(try violations(#"{"type":"\#(specimen.selector)","data":[]}"#) == ["data[1].diagram.type: a message figure can't stand in another one"])
        let findings = try catalog.checkSemantics(data: rows(#"{"type":"\#(own)","data":[{"step":"A"},{"step":"A"}]}"#), context: specimen.example.context, for: specimen).diagnostics
        #expect(findings.map(\.path) == ["data[1].diagram.data[1]"] && findings.first?.related == ["data[1].diagram.data[0]"])
        // Additivity is asked once for the whole figure.
        let stacked = try #require(catalog.specimen("stacked-absolute-column")), encoded = JSONValue.object([
            "type": .string(stacked.selector.description), "data": stacked.example.data, "context": stacked.example.context ?? .object([:])])
        let figure = JSONValue.array([.object(["part": .string("diagram"), "text": .string("t"), "diagram": encoded])])
        #expect(catalog.checkSemantics(data: figure, context: specimen.example.context, for: specimen).missingInformation.map(\.path) == ["qualifications.additive"])
        #expect(catalog.checkSemantics(data: figure, context: specimen.example.context, qualifications: DataQualifications(additive: true), for: specimen).diagnostics.isEmpty)
    }

    @Test(arguments: cases)
    func theRulesFindWhatTheSchemasMiss(id: String, data: String, context: String?, kinds: [Kind]) throws {
        let specimen = try #require(catalog.specimen(id))
        let check = catalog.checkSemantics(data: try JSONValue(json: data), context: try context.map { try JSONValue(json: $0) } ?? specimen.example.context, for: specimen)
        #expect(check.coverage == .checked)
        #expect(check.violations.map(\.kind) == kinds, "\(id) \(data): \(check.violations)")
        #expect(check.violations.allSatisfy { !$0.path.isEmpty && !$0.suggestion.isEmpty })
    }

    @Test func aBoardHasRoomForTwelveGroupsOfTwentyFourRows() throws {
        func kinds(_ groups: Int, _ size: Int) -> [String] {
            let rows = (0..<groups).flatMap { group in (0..<size).map { JSONValue.object(["group": .string("g\(group)"), "label": .string("l\($0)"), "value": .null]) } }
            return (SemanticRules.compositionFindings("composition.fact-sheet", rows: rows, context: nil, parameters: nil) ?? []).map(\.path)
        }
        #expect(kinds(12, 24).isEmpty)
        #expect(kinds(13, 1) == ["data[12].group"])
        #expect(kinds(1, 25) == ["data[24]"])
    }

    @Test func anAbsoluteDifferenceTakesAnyBaseline() throws {
        let rows = try JSONValue(json: #"[{"title":"T","value":1,"baseline":-2}]"#).arrayValue ?? []
        #expect(SemanticRules.compositionFindings("composition.delta-card", rows: rows, context: nil, parameters: .object(["deltaMode": .string("absolute")])) == [])
        #expect(SemanticRules.compositionFindings("composition.delta-card", rows: rows, context: nil, parameters: nil)?.count == 1)
    }
}
