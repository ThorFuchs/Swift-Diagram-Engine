// SPDX-License-Identifier: Apache-2.0

/// The rules of graphics that show what a statement rests on.
extension SemanticRules {
    /// The findings for a type of this group, or nil for any other specimen.
    static func argumentFindings(_ id: String, rows: [JSONValue], context: JSONValue?) -> [SemanticDiagnostic]? {
        switch id {
        case "strategy-house":
            return repeats(rows, by: ["title"]) + houseParts(rows) + shortWithoutStatement(rows)
        case "equal-points":
            return repeats(rows, by: ["point"]) + shortWithoutStatement(rows)
        case "argument-steps":
            let order = context?["stepOrder"]?.arrayValue?.compactMap(\.stringValue)
            let steps = Set(rows.compactMap { $0["step"]?.stringValue })
            return repeats(rows, by: ["step"]) + shortWithoutStatement(rows)
                + (order.map { unlisted(rows, "step", in: $0, at: "context.stepOrder") } ?? [])
                + (order ?? []).filter { !steps.contains($0) }.map { unused($0, in: "context.stepOrder") }
        default:
            return nil
        }
    }

    /// One goal, two to six pillars and at most four bases.
    private static func houseParts(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        [("goal", 1...1), ("pillar", 2...6), ("base", 0...4)].compactMap { part, allowed in
            let own = rows.indices.filter { rows[$0]["part"]?.stringValue == part }
            guard !allowed.contains(own.count) else { return nil }
            let few = own.count < allowed.lowerBound
            let expected = allowed.count == 1 ? "exactly \(allowed.lowerBound)" : "\(allowed.lowerBound) to \(allowed.upperBound)"
            return contradiction(at: few ? "data" : "data[\(own[allowed.upperBound])].part",
                                 related: few ? [] : own.prefix(allowed.upperBound).map { "data[\($0)]" },
                                 "The house has \(own.count) rows with the part \(part). It needs \(expected).",
                                 few ? "Add a row with the part \(part)." : "Remove the row, or give it another part.")
        }
    }

    /// A short wording stands in for a statement.
    private static func shortWithoutStatement(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        rows.indices.filter { rows[$0]["short"] != nil && rows[$0]["statement"] == nil }.map {
            contradiction(at: "data[\($0)].short", "The row has a short wording but no statement.",
                          "Add the full statement, or make the short wording the statement.")
        }
    }
}
