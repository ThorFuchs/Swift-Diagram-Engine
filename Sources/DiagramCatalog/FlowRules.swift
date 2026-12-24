// SPDX-License-Identifier: Apache-2.0

/// The rules of flows, paths, sets and sequences, where rows that belong
/// together have to agree. A row the schemas already reject is skipped here,
/// so nothing is reported twice.
extension SemanticRules {
    /// The findings for a type of this group, or nil for any other specimen.
    static func flowFindings(_ id: String, rows: [JSONValue], context: JSONValue?) -> [SemanticDiagnostic]? {
        switch id {
        case "prepared-sankey":
            return flows(rows)
        case "prepared-parallel-sets":
            return paths(rows, order: context?["stageOrder"]?.arrayValue?.compactMap(\.stringValue) ?? [])
        case "upset-intersections":
            return intersections(rows)
        case "frequency-sequence-logo":
            return sequence(rows, alphabet: context?["alphabet"]?.arrayValue?.compactMap(\.stringValue) ?? [])
        default:
            return nil
        }
    }

    private static func flowFinding(_ kind: SemanticDiagnostic.Kind, _ path: String, related: [String] = [],
                                    _ message: String, _ suggestion: String) -> SemanticDiagnostic {
        SemanticDiagnostic(kind: kind, severity: .violation, path: path, related: related, message: message, suggestion: suggestion)
    }

    // MARK: Flows

    private static func flows(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        var found = repeats(rows, by: ["source", "target"])
        var next: [String: [String]] = [:]
        var into: [String: Double] = [:], out: [String: Double] = [:]
        var names: [String] = []
        for (index, row) in rows.enumerated() {
            guard let source = row["source"]?.stringValue, let target = row["target"]?.stringValue, let weight = row["weight"]?.numberValue else { continue }
            if source == target || reaches(source, from: target, along: next) {
                found.append(flowFinding(.cycle, "data[\(index)]", "The flow from \(source) to \(target) leads back to where it came from.", "Remove it, or give the way back a node of its own."))
                continue
            }
            next[source, default: []].append(target)
            for name in [source, target] where into[name] == nil && out[name] == nil { names.append(name) }
            out[source, default: 0] += weight
            into[target, default: 0] += weight
        }
        // A cycle already explains why the amounts differ.
        if found.contains(where: { $0.kind == .cycle }) { return found }
        for name in names {
            guard let arriving = into[name], let leaving = out[name], abs(arriving - leaving) > 1e-6 * max(arriving, leaving) else { continue }
            found.append(flowFinding(.contradiction, "data", "\(format(arriving)) flow into \(name) and \(format(leaving)) out of it.",
                                     arriving > leaving ? "Name where the rest goes, such as a loss." : "Name where the rest comes from."))
        }
        return found
    }

    private static func reaches(_ goal: String, from start: String, along next: [String: [String]]) -> Bool {
        var open = [start], seen: Set = [start]
        while let name = open.popLast() {
            if name == goal { return true }
            for other in next[name] ?? [] where seen.insert(other).inserted { open.append(other) }
        }
        return false
    }

    // MARK: Paths and sets

    private static func paths(_ rows: [JSONValue], order: [String]) -> [SemanticDiagnostic] {
        var found = repeats(rows, by: ["path", "stage"])
        var unknown: Set<String> = []
        for (index, row) in rows.enumerated() {
            guard let stage = row["stage"]?.stringValue, !order.contains(stage), unknown.insert(stage).inserted else { continue }
            found.append(flowFinding(.unknownReference, "data[\(index)].stage", "\(stage) is not in the declared order of the stages.", "Add it to the order, or correct the name."))
        }
        return found + agreeing(rows, on: "weight", within: "path") + complete(rows, "path", "stage", all: order)
    }

    private static func intersections(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        let sets = distinct(rows, "set")
        var found = repeats(rows, by: ["intersection", "set"]) + agreeing(rows, on: "count", within: "intersection") + complete(rows, "intersection", "set", all: sets)
        guard found.isEmpty else { return found }
        var members: [String: Set<String>] = [:]
        for row in rows where row["included"]?.numberValue == 1 {
            if let name = row["intersection"]?.stringValue, let set = row["set"]?.stringValue { members[name, default: []].insert(set) }
        }
        var first: [Set<String>: String] = [:]
        for name in distinct(rows, "intersection") {
            let own = members[name] ?? []
            if let earlier = first[own] {
                found.append(flowFinding(.contradiction, "data", "\(earlier) and \(name) are in the same sets.", "Join them and add their counts."))
            } else {
                first[own] = name
            }
        }
        return found
    }

    private static func distinct(_ rows: [JSONValue], _ field: String) -> [String] {
        var seen: Set<String> = []
        return rows.compactMap { $0[field]?.stringValue }.filter { seen.insert($0).inserted }
    }

    /// One amount for all rows of the same name; the first difference counts.
    private static func agreeing(_ rows: [JSONValue], on field: String, within key: String) -> [SemanticDiagnostic] {
        var first: [String: (index: Int, value: Double)] = [:]
        var told: Set<String> = []
        return rows.enumerated().compactMap { index, row in
            guard let name = row[key]?.stringValue, let value = row[field]?.numberValue else { return nil }
            guard let earlier = first[name] else { first[name] = (index, value); return nil }
            guard earlier.value != value, told.insert(name).inserted else { return nil }
            return flowFinding(.contradiction, "data[\(index)].\(field)", related: ["data[\(earlier.index)].\(field)"],
                               "\(name) has the \(field) \(format(earlier.value)) and \(format(value)).", "Use one \(field) in all its rows.")
        }
    }

    private static func complete(_ rows: [JSONValue], _ key: String, _ field: String, all: [String]) -> [SemanticDiagnostic] {
        var own: [String: Set<String>] = [:]
        for row in rows { if let name = row[key]?.stringValue, let value = row[field]?.stringValue { own[name, default: []].insert(value) } }
        return distinct(rows, key).compactMap { name in
            guard let missing = all.first(where: { own[name]?.contains($0) != true }) else { return nil }
            return flowFinding(.missingPair, "data", "\(name) has no row for \(missing).", "Add it, or the drawing would guess.")
        }
    }

    // MARK: Sequences

    private static func sequence(_ rows: [JSONValue], alphabet: [String]) -> [SemanticDiagnostic] {
        var found = repeats(rows, by: ["position", "symbol"])
        var totals: [Double: Double] = [:]
        for (index, row) in rows.enumerated() {
            guard let position = row["position"]?.numberValue, let symbol = row["symbol"]?.stringValue, let fraction = row["fraction"]?.numberValue else { continue }
            totals[position, default: 0] += fraction
            if !alphabet.contains(symbol) {
                found.append(flowFinding(.unknownReference, "data[\(index)].symbol", "\(symbol) is not in the alphabet.", "Add it to the alphabet, or correct the symbol."))
            }
        }
        let positions = totals.sorted { $0.key < $1.key }
        for (position, total) in positions where abs(total - 1) > 0.005 + 1e-9 {
            found.append(flowFinding(total > 1 ? .exceedsWhole : .contradiction, "data", "The fractions at position \(format(position)) add up to \(format(total)), not to 1.",
                                     "Divide by the number of symbols at this position."))
        }
        if let gap = zip(positions, positions.dropFirst()).first(where: { $1.key - $0.key > 1 }) {
            found.append(flowFinding(.incompleteRange, "data", "Position \(format(gap.0.key + 1)) is missing.", "Add its symbols. A gap is not the same as an unknown symbol."))
        }
        return found
    }
}
