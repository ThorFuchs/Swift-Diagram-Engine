// SPDX-License-Identifier: Apache-2.0
import Foundation

/// The questions that many contracts ask of their rows. As in every rule, a
/// row the schemas already reject is skipped, so nothing is reported twice.
extension SemanticRules {
    /// Shares and edges are often computed or rounded to six places.
    static func near(_ a: Double, _ b: Double, scale: Double = 1) -> Bool {
        abs(a - b) <= 1e-6 * max(1, abs(scale))
    }

    // MARK: What the context declares

    /// An order from the context: a list, or a text such as `A,B,C` or
    /// `0: speed; 1: quality`. Nil if it isn't there.
    static func declaredOrder(_ context: JSONValue?, _ key: String) -> [String]? {
        if let list = context?[key]?.arrayValue { return list.compactMap(\.stringValue) }
        guard let text = context?[key]?.stringValue else { return nil }
        let numbered = text.contains(";")
        return text.split(separator: numbered ? ";" : ",", omittingEmptySubsequences: false).map { part in
            let name = part.trimmingCharacters(in: .whitespaces)
            guard numbered, let colon = name.firstIndex(of: ":"), Int(name[..<colon]) != nil else { return name }
            return name[name.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        }
    }

    /// The names of an order that are empty or appear again.
    static func ambiguous(_ order: [String], _ key: String) -> [SemanticDiagnostic] {
        var seen: Set<String> = []
        return order.compactMap { name in
            if name.isEmpty {
                return chartFinding(.contradiction, "context.\(key)", "An entry of context.\(key) is empty.", "Name it, or remove the separator.")
            }
            return seen.insert(name).inserted ? nil
                : chartFinding(.duplicateKey, "context.\(key)", "\(name) appears twice in context.\(key).", "Keep one of the two.")
        }
    }

    /// A declared order names what `field` holds: nothing is left out, and
    /// nothing is named that has no row.
    static func covers(_ rows: [JSONValue], _ field: String, _ context: JSONValue?, _ key: String) -> [SemanticDiagnostic] {
        guard let order = declaredOrder(context, key) else { return [] }
        let known = Set(order)
        var told: Set<String> = [], used: Set<String> = []
        var found = ambiguous(order, key)
        for (index, row) in rows.enumerated() {
            guard let name = row[field]?.stringValue else { continue }
            used.insert(name)
            guard !known.contains(name), told.insert(name).inserted else { continue }
            found.append(outside(value: name, role: field, path: "data[\(index)].\(field)", declared: order, domainPath: "context.\(key)"))
        }
        var empty: Set<String> = []
        for name in order where !name.isEmpty && !used.contains(name) && empty.insert(name).inserted {
            found.append(chartFinding(.emptySegment, "context.\(key)", "\(name) is declared but has no row.",
                                      "Add its row, with 0 only if zero was measured, or remove \(name) from context.\(key)."))
        }
        return found
    }

    /// A number the contract carries as text, such as a threshold.
    static func declaredNumber(_ context: JSONValue?, _ key: String, above limit: Double? = nil) -> (value: Double?, found: [SemanticDiagnostic]) {
        guard let raw = context?[key], let text = raw.stringValue ?? raw.numberValue.map(format) else { return (nil, []) }
        guard let value = Double(text.trimmingCharacters(in: .whitespaces)), value.isFinite else {
            return (nil, [chartFinding(.contradiction, "context.\(key)", "\"\(text)\" is not a number.", "Write only the number, such as 2.5; the unit has its own place.")])
        }
        if let limit, value <= limit {
            return (nil, [chartFinding(.contradiction, "context.\(key)", "context.\(key) is \(format(value)).", "Give a number above \(format(limit)).")])
        }
        return (value, [])
    }

    // MARK: Tables

    /// Every `first` has a row with every `second`. The names are those that
    /// occur, unless an order is given.
    static func complete(_ rows: [JSONValue], _ first: String, _ second: String,
                         firsts: [String]? = nil, seconds: [String]? = nil) -> [SemanticDiagnostic] {
        func text(_ row: JSONValue, _ field: String) -> String? { row[field]?.stringValue ?? row[field]?.numberValue.map { format($0 + 0) } }
        func distinct(_ names: [String]) -> [String] {
            var seen: Set<String> = []
            return names.filter { !$0.isEmpty && seen.insert($0).inserted }
        }
        let ones = distinct(firsts ?? rows.compactMap { text($0, first) }), others = distinct(seconds ?? rows.compactMap { text($0, second) })
        guard ones.count.multipliedReportingOverflow(by: others.count).partialValue <= maximumGridCells, max(ones.count, others.count) <= maximumGridCells else {
            return [chartFinding(.gridTooLarge, "data", "\(ones.count) × \(others.count) combinations of \(first) and \(second) are too many to check one by one.", "Split the data into several views.")]
        }
        let used = Set(rows.compactMap { row in text(row, first).flatMap { one in text(row, second).map { [one, $0] } } })
        var gaps = 0
        var found: [SemanticDiagnostic] = []
        for one in ones {
            for other in others where !used.contains([one, other]) {
                gaps += 1
                guard gaps <= maximumListedGaps else { continue }
                found.append(chartFinding(.missingPair, "data", "\(first) \(one) has no row for \(second) \(other); a gap is not the same as a measured zero.",
                                          "Add the row with its measured value, or leave \(one) or \(other) out of all rows."))
            }
        }
        if gaps > maximumListedGaps {
            found.append(chartFinding(.missingPair, "data", "\(gaps - maximumListedGaps) more combinations have no row.", "Complete the table, or narrow it."))
        }
        return found
    }

    /// The rows of each name in `key`, in the order in which the names appear.
    static func named(_ rows: [JSONValue], by key: String) -> [(name: String, rows: [(index: Int, row: JSONValue)])] {
        var place: [String: Int] = [:]
        var groups: [(name: String, rows: [(index: Int, row: JSONValue)])] = []
        for (index, row) in rows.enumerated() {
            guard let name = row[key]?.stringValue else { continue }
            if let known = place[name] { groups[known].rows.append((index, row)) } else {
                place[name] = groups.count
                groups.append((name, [(index, row)]))
            }
        }
        return groups
    }

    /// `field` counts 0, 1, 2 … within each name of `key`, in any row order.
    static func counted(_ rows: [JSONValue], _ field: String, within key: String) -> [SemanticDiagnostic] {
        named(rows, by: key).compactMap { group in
            let used = Set(group.rows.compactMap { $0.row[field]?.numberValue })
            guard let gap = (0..<used.count).first(where: { !used.contains(Double($0)) }) else { return nil }
            return chartFinding(.incompleteRange, "data[\(group.rows[0].index)].\(field)", "\(group.name) has no \(field) \(gap), but higher ones.",
                                "Number the \(field)s of \(group.name) from 0 without a gap.")
        }
    }

    // MARK: Sums

    /// The values of each whole add up to more than zero, over at least
    /// `parts` positive ones. Without a key, the rows are one whole.
    static func wholes(_ rows: [JSONValue], _ value: String, of key: String? = nil, parts: Int = 1) -> [SemanticDiagnostic] {
        let groups = key.map { named(rows, by: $0) } ?? [("The data", rows.enumerated().map { ($0, $1) })]
        return groups.compactMap { group in
            let values = group.rows.compactMap { $0.row[value]?.numberValue }
            guard let first = group.rows.first, values.count == group.rows.count else { return nil }
            let path = key == nil ? "data" : "data[\(first.index)]"
            let positive = values.filter { $0 > 0 }.count
            if positive == 0 {
                return chartFinding(.contradiction, path, "\(group.name) adds up to 0, so its parts have no shares.",
                                    key == nil ? "Supply a value above zero, or say so in a text." : "Correct the values, or leave \(group.name) out.")
            }
            guard positive < parts else { return nil }
            return chartFinding(.contradiction, path, "\(group.name) has one part above zero; a comparison of parts needs at least \(parts).", "Add the other parts, or state the value in a text.")
        }
    }

    /// The shares of each whole add up to 1.
    static func sumToOne(_ rows: [JSONValue], _ field: String, of key: String? = nil) -> [SemanticDiagnostic] {
        let groups = key.map { named(rows, by: $0) } ?? [("the data", rows.enumerated().map { ($0, $1) })]
        return groups.compactMap { group in
            let values = group.rows.compactMap { $0.row[field]?.numberValue }
            let sum = values.reduce(0, +)
            guard let first = group.rows.first, values.count == group.rows.count, !near(sum, 1) else { return nil }
            return chartFinding(.contradiction, key == nil ? "data" : "data[\(first.index)].\(field)", "The \(field) values of \(group.name) add up to \(rounded(sum)), not 1.",
                                "Add what is missing, or divide each value by \(rounded(sum)) if these are all.")
        }
    }

    /// Sums and widths without the digits that adding leaves behind.
    static func rounded(_ value: Double) -> String { String(format: "%.7g", value) }

    /// Whether the values add up is known only to the person who has them.
    static func additivity(_ qualifications: DataQualifications, _ what: String) -> [SemanticDiagnostic] {
        switch qualifications.additive {
        case true?: []
        case false?:
            [chartFinding(.notAdditive, "qualifications.additive", "The values are declared not to be additive, but \(what) adds them.",
                          "Choose a type that compares the values side by side, or supply additive values such as counts.")]
        case nil:
            [SemanticDiagnostic(kind: .additivityUnconfirmed, severity: .missingInformation, path: "qualifications.additive",
                                message: "\(what.prefix(1).uppercased() + what.dropFirst()) adds the values; it is not confirmed that they add up.",
                                suggestion: "Confirm that the parts are disjoint and measured in the same unit and period, or choose a type that compares them side by side.")]
        }
    }

    // MARK: Order and distance

    /// `fields` never go down from one row to the next.
    static func neverFalling(_ rows: [(index: Int, row: JSONValue)], _ fields: [String], along: String) -> [SemanticDiagnostic] {
        zip(rows, rows.dropFirst()).flatMap { one, other in
            fields.compactMap { field in
                guard let before = one.row[field]?.numberValue, let after = other.row[field]?.numberValue, after < before else { return nil }
                return chartFinding(.outOfOrder, "data[\(other.index)].\(field)", related: ["data[\(one.index)].\(field)"],
                                    "\(field) falls from \(format(before)) to \(format(after)); it never goes down along \(along).", "Correct one of the two values, or the order.")
            }
        }
    }

    /// The rows whose place isn't `width` or a multiple of it away from the first.
    static func offGrid(_ rows: [JSONValue], _ field: String, width: Double, _ key: String) -> [SemanticDiagnostic] {
        guard let first = rows.lazy.compactMap({ $0[field]?.numberValue }).first else { return [] }
        return rows.enumerated().compactMap { index, row in
            guard let value = row[field]?.numberValue else { return nil }
            let steps = (value - first) / width
            guard !near(steps, steps.rounded(), scale: steps) else { return nil }
            return chartFinding(.contradiction, "data[\(index)].\(field)", related: ["context.\(key)"],
                                "\(field) is \(format(value)), between the places of a grid with the width \(format(width)).", "Correct the value, or context.\(key).")
        }
    }

    /// Sorted places whose distances differ from `step`, or from the first one.
    static func uneven(_ places: [Double], step: Double? = nil) -> (after: Double, distance: Double)? {
        guard places.count > 1 else { return nil }
        let expected = step ?? places[1] - places[0]
        for (one, other) in zip(places, places.dropFirst())
        where abs(other - one - expected) > abs(expected) * 1e-6 + max(abs(one), abs(other)) * 1e-15 {
            return (one, other - one)
        }
        return nil
    }

    /// One place for each name. `ends` are the fields of the name and its place.
    static func onePlace(_ rows: [JSONValue], _ ends: [(name: String, place: [String])]) -> [SemanticDiagnostic] {
        var places: [String: (place: [Double], path: String)] = [:]
        var owners: [[Double]: (name: String, path: String)] = [:]
        var found: [SemanticDiagnostic] = []
        for (index, row) in rows.enumerated() {
            for end in ends {
                let place = end.place.compactMap { row[$0]?.numberValue.map { $0 + 0 } }
                guard let name = row[end.name]?.stringValue, place.count == end.place.count else { continue }
                let path = "data[\(index)].\(end.place[0])", text = place.map(format).joined(separator: ", ")
                if let known = places[name] {
                    guard known.place != place else { continue }
                    found.append(chartFinding(.contradiction, path, related: [known.path],
                                              "\(name) is at \(text) here and at \(known.place.map(format).joined(separator: ", ")) in \(known.path).", "Give \(name) the same place in every row."))
                    continue
                }
                places[name] = (place, path)
                if let owner = owners[place] {
                    found.append(chartFinding(.contradiction, path, related: [owner.path], "\(name) is at \(text), where \(owner.name) already is.", "Give each its own place."))
                } else {
                    owners[place] = (name, path)
                }
            }
        }
        return found
    }

    /// Links from a node to itself, which need a shape that isn't drawn.
    static func selfLinks(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        rows.enumerated().compactMap { index, row in
            guard let name = row["source"]?.stringValue, row["target"]?.stringValue == name else { return nil }
            return chartFinding(.cycle, "data[\(index)].target", "\(name) is linked to itself; there is no line to draw.", "Correct one end, or tell it in a text.")
        }
    }

    // MARK: Rectangles

    struct Box {
        var index: Int
        var name: String?
        var x: (Double, Double)
        var y: (Double, Double)
        var label: String { name ?? "the cell of data[\(index)]" }
    }

    /// Boxes that lie on each other. `slack` is what rounding may leave.
    static func overlaps(_ boxes: [Box], slack: Double, at field: String) -> [SemanticDiagnostic] {
        let sorted = boxes.sorted { ($0.x.0, $0.y.0) < ($1.x.0, $1.y.0) }
        var found: [SemanticDiagnostic] = []
        for (place, one) in sorted.enumerated() {
            for other in sorted[(place + 1)...] {
                if other.x.0 >= one.x.1 - slack { break }
                guard other.y.0 < one.y.1 - slack, one.y.0 < other.y.1 - slack else { continue }
                let (first, second) = one.index < other.index ? (one, other) : (other, one)
                found.append(chartFinding(.contradiction, "data[\(second.index)].\(field)", related: ["data[\(first.index)].\(field)"],
                                          "\(second.name ?? "The cell") overlaps \(first.label).", "Correct the edges of one of the two."))
                if found.count == maximumListedGaps { return found }
            }
        }
        return found
    }
}
