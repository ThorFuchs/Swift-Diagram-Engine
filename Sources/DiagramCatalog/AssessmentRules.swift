// SPDX-License-Identifier: Apache-2.0

/// The rules of ratings, responsibilities, cycles and sensitivities. A row the
/// schemas already reject is skipped here, so nothing is reported twice.
extension SemanticRules {
    /// The findings for a type of this group, or nil for any other specimen.
    static func assessmentFindings(_ id: String, rows: [JSONValue], context: JSONValue?) -> [SemanticDiagnostic]? {
        switch id {
        case "criteria-rating-matrix":
            return repeats(rows, by: ["item", "criterion"])
                + listed(rows, "item", in: "itemOrder", context) + listed(rows, "criterion", in: "criterionOrder", context)
                + listed(rows, "rating", in: "ratingScale", context)
        case "responsibility-assignment-matrix":
            return listed(rows, "task", in: "taskOrder", context) + listed(rows, "role", in: "roleOrder", context) + parts(rows, context)
        case "process-cycle":
            let steps = Set(rows.compactMap { $0["step"]?.stringValue })
            return repeats(rows, by: ["step"]) + listed(rows, "step", in: "stepOrder", context)
                + names(context, "stepOrder").filter { !steps.contains($0) }.map { unused($0, in: "context.stepOrder") }
        case "sensitivity-tornado":
            return repeats(rows, by: ["factor"]) + widestFirst(rows)
        default:
            return nil
        }
    }

    private static func names(_ context: JSONValue?, _ member: String) -> [String] {
        context?[member]?.arrayValue?.compactMap(\.stringValue) ?? []
    }

    /// Values of a field that the declared list leaves out, each once.
    private static func listed(_ rows: [JSONValue], _ field: String, in member: String, _ context: JSONValue?) -> [SemanticDiagnostic] {
        let declared = names(context, member)
        var known = Set(declared)
        return rows.enumerated().compactMap { index, row in
            guard let value = row[field]?.stringValue, known.insert(value).inserted else { return nil }
            return outside(value: value, role: field, path: "data[\(index)].\(field)", declared: declared, domainPath: "context.\(member)")
        }
    }

    /// One role answers for each task, at least one does the work, and only
    /// these two parts can meet in one role.
    private static func parts(_ rows: [JSONValue], _ context: JSONValue?) -> [SemanticDiagnostic] {
        var found: [SemanticDiagnostic] = []
        for (position, task) in names(context, "taskOrder").enumerated() {
            let own = rows.indices.filter { rows[$0]["task"]?.stringValue == task }
            func add(_ kind: SemanticDiagnostic.Kind, _ path: String, _ related: [Int], _ message: String, _ suggestion: String) {
                found.append(SemanticDiagnostic(kind: kind, severity: .violation, path: path, related: related.map { "data[\($0)]" },
                                                message: message, suggestion: suggestion))
            }
            var seen: [String: [Int]] = [:]
            for index in own {
                guard let role = rows[index]["role"]?.stringValue, let part = rows[index]["assignment"]?.stringValue else { continue }
                let earlier = seen[role, default: []]
                let all = (earlier + [index]).compactMap { rows[$0]["assignment"]?.stringValue }
                if !earlier.isEmpty, all.sorted() != ["accountable", "responsible"] {
                    add(.contradiction, "data[\(index)]", earlier, "\(role) is \(all.joined(separator: " and ")) for \(task).",
                        "Keep one part. Only responsible and accountable go together, once each; \(part) is the one too many.")
                }
                seen[role, default: []].append(index)
            }
            let accountable = own.filter { rows[$0]["assignment"]?.stringValue == "accountable" }
            let holders = Set(accountable.compactMap { rows[$0]["role"]?.stringValue })
            if accountable.isEmpty {
                add(.missingPair, "context.taskOrder[\(position)]", [], "Nobody is accountable for \(task).", "Name the one role that answers for it.")
            } else if holders.count > 1 {
                add(.contradiction, "data[\(accountable[1])]", [accountable[0]], "\(holders.count) roles are accountable for \(task).",
                    "Keep the one that answers for the result.")
            }
            if !own.contains(where: { rows[$0]["assignment"]?.stringValue == "responsible" }) {
                add(.missingPair, "context.taskOrder[\(position)]", [], "Nobody is responsible for \(task).", "Name who does the work.")
            }
        }
        return found
    }

    private static func widestFirst(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        let spans = rows.map { row -> Double? in
            guard let low = row["outcomeAtLow"]?.numberValue, let high = row["outcomeAtHigh"]?.numberValue else { return nil }
            return abs(high - low)
        }
        guard let index = spans.indices.dropFirst().first(where: { index in
            guard let span = spans[index], let above = spans[index - 1] else { return false }
            // Equal spans can differ in the last digits.
            return span - above > 1e-9 * span
        }) else { return [] }
        return [SemanticDiagnostic(kind: .outOfOrder, severity: .violation, path: "data[\(index)]", related: ["data[\(index - 1)]"],
                                   message: "\(rows[index]["factor"]?.stringValue ?? "") moves the result further than the row above it.",
                                   suggestion: "Sort the rows by the distance between the two outcomes, widest first.")]
    }
}
