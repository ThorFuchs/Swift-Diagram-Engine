// SPDX-License-Identifier: Apache-2.0
import Testing
@testable import DiagramCatalog

/// What the schemas can't say about ratings, responsibilities, cycles and sensitivities.
@Suite struct AssessmentRulesTests {
    typealias Kind = SemanticDiagnostic.Kind
    let catalog: Catalog

    init() throws {
        catalog = try Catalog.bundled()
    }

    static let rating = #"{"itemOrder":["A","B"],"criterionOrder":["Cost"],"ratingScale":["low","high"]}"#
    static let raci = #"{"taskOrder":["Plan"],"roleOrder":["Lead","Team"]}"#
    static func part(_ role: String, _ assignment: String, _ task: String = "Plan") -> String {
        #"{"task":"\#(task)","role":"\#(role)","assignment":"\#(assignment)"}"#
    }

    static let cases: [(String, String, String?, [Kind])] = [
        ("criteria-rating-matrix", #"[{"item":"A","criterion":"Cost","rating":"low"}]"#, rating, []),
        ("criteria-rating-matrix", #"[{"item":"A","criterion":"Cost","rating":"low"},{"item":"A","criterion":"Cost","rating":"high"}]"#, rating, [.duplicateKey]),
        ("criteria-rating-matrix", #"[{"item":"C","criterion":"Price","rating":"medium"},{"item":"C","criterion":"Cost","rating":"low"}]"#, rating, [.outsideDomain, .outsideDomain, .outsideDomain]),
        ("responsibility-assignment-matrix", "[\(part("Lead", "accountable")),\(part("Lead", "responsible"))]", raci, []),
        ("responsibility-assignment-matrix", "[\(part("Lead", "accountable")),\(part("Team", "responsible"))]", raci, []),
        ("responsibility-assignment-matrix", "[\(part("Lead", "accountable")),\(part("Team", "accountable"))]", raci, [.contradiction, .missingPair]),
        ("responsibility-assignment-matrix", "[\(part("Team", "consulted"))]", raci, [.missingPair, .missingPair]),
        ("responsibility-assignment-matrix", "[\(part("Lead", "accountable")),\(part("Team", "responsible")),\(part("Team", "informed"))]", raci, [.contradiction]),
        ("responsibility-assignment-matrix", "[\(part("Lead", "accountable")),\(part("Lead", "accountable")),\(part("Team", "responsible"))]", raci, [.contradiction]),
        ("responsibility-assignment-matrix", "[\(part("Lead", "accountable")),\(part("Team", "responsible")),\(part("Guest", "informed", "Party"))]", raci, [.outsideDomain, .outsideDomain]),
        ("process-cycle", #"[{"step":"A"},{"step":"B"}]"#, #"{"stepOrder":["B","A"]}"#, []),
        ("process-cycle", #"[{"step":"A"},{"step":"A"},{"step":"C"}]"#, #"{"stepOrder":["A","B"]}"#, [.duplicateKey, .outsideDomain, .emptySegment]),
        ("sensitivity-tornado", #"[{"factor":"A","outcomeAtLow":1,"outcomeAtHigh":9},{"factor":"B","outcomeAtLow":9,"outcomeAtHigh":1}]"#, nil, []),
        ("sensitivity-tornado", #"[{"factor":"A","outcomeAtLow":0.1,"outcomeAtHigh":0.3},{"factor":"B","outcomeAtLow":0.3,"outcomeAtHigh":0.5}]"#, nil, []),
        ("sensitivity-tornado", #"[{"factor":"A","outcomeAtLow":1,"outcomeAtHigh":2},{"factor":"A","outcomeAtLow":9,"outcomeAtHigh":1}]"#, nil, [.duplicateKey, .outOfOrder]),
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
