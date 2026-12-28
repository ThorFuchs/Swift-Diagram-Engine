// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import DiagramProjection
import JSON
import Pivot

/// Computes `DiagramDocument.Others`: the rows of the smallest members of a role become rows of one member.
///
/// The rows of the other members stay as they are and in their order. The new rows come last, and so
/// does their label in the order of the role.
struct Gathering {
    let specimen: Specimen

    func apply(to document: DiagramDocument, limits: PivotLimits) throws -> DiagramDocument {
        guard let others = document.projection.others, others.entries == nil else { return document }
        let known = specimen.parameters.others
        guard let first = known.first else {
            throw failure("projection.others", "\(specimen.name) has no role whose members can be gathered.", "Remove others.")
        }
        guard let role = known.first(where: { $0.role == others.role ?? first.role }) else {
            throw failure("projection.others.role", "\(specimen.name) can't gather members of \(others.role ?? "").",
                          "Use \(known.map(\.role).joined(separator: ", ")).")
        }
        guard case .rows(let rows) = document.source.content else {
            throw failure("projection.others", "The source isn't a table, so nothing can be gathered.", "Give the source rows, or remove others.", ["source.value"])
        }
        guard document.projection.additive == true else {
            throw failure("projection.others", document.projection.additive == nil
                ? "Gathering adds values up, and nothing says that these can be added." : "These values can't be added up, so they can't be gathered.",
                          document.projection.additive == nil ? "Set additive to true if the values are parts of one whole, or remove others." : "Remove others.",
                          ["projection.additive"])
        }
        guard let measure = specimen.input.roles.first(where: { $0.kind == .measure })?.name else { return document }
        func column(_ role: String) -> String { document.projection.roles[role] ?? role }

        let members = column(role.role), values = column(measure)
        let dimensions = specimen.input.roles.filter { $0.kind == .dimension && $0.name != role.role }.map { column($0.name) }
            .filter { name in rows.contains { $0.objectValue?[name] != nil } }
        let names = try rows.enumerated().map { index, row in
            guard let name = row.objectValue?[members]?.stringValue else {
                throw failure("source.rows[\(index)].\(members)", "This has to be a text, so that its member can be gathered.", "Give the row a name in \(members).",
                              ["projection.others"])
            }
            return name
        }
        let label = others.label ?? document.source.context["restCategory"]?.stringValue ?? "Other"
        let count = Set(names).count
        var gathered: Set<String> = [], entries: [DiagramDocument.Others.Entry] = []
        if count > others.max ?? role.limit {
            try check(rows, names, members: members, dimensions: dimensions, values: values)
            let sums = try sum(rows, by: [members], of: values, sorted: true, limits: limits)
            let all = try sums.map { row in
                guard let name = row[members]?.stringValue, let value = row[values] else {
                    throw failure("projection.others", "The sum of a member is missing.", "Give each row a number in \(values).")
                }
                return DiagramDocument.Others.Entry(name: name, value: value)
            }
            let kept = Set(all.lazy.filter { $0.name != label }.prefix((others.max ?? role.limit) - 1).map(\.name))
            entries = all.filter { !kept.contains($0.name) }
            gathered = Set(entries.map(\.name))
        } else if !names.contains(label) {
            // Every member is shown, and none stands for others.
            var result = document
            result.projection.others = nil
            return result
        }

        var result = document
        result.projection.others = DiagramDocument.Others(max: others.max ?? role.limit, label: label, role: role.role, entries: entries)
        let places = zip(rows, names)
        let last = gathered.isEmpty
            ? places.filter { $0.1 == label }.map(\.0)
            : try sum(places.filter { gathered.contains($0.1) }.map(\.0), by: dimensions, of: values, sorted: false, limits: limits).map { row in
                .object(try JSONObject(members: [JSONMember(members, value: .string(label))] + row.map { JSONMember($0.key.string, value: $0.value) }))
            }
        result.source.content = .rows(places.filter { !gathered.contains($0.1) && $0.1 != label }.map(\.0) + last)

        func ordered(_ order: [JSON]) -> [JSON] {
            order.filter { name in name.stringValue.map { $0 != label && !gathered.contains($0) } ?? true } + [.string(label)]
        }
        if let order = result.source.columns[members]?.order { result.source.columns[members]?.order = ordered(order) }
        // Not every contract says which member of the context has the order, but all of them name it alike.
        let name = specimen.input.roles.first { $0.name == role.role }?.order ?? "\(role.role)Order"
        if let order = result.source.context[name]?.arrayValue {
            result.source.context[name] = .array(ordered(Array(order)))
        }
        // A type that has a word of its own for this member gets it.
        if specimen.input.contextSchema?["properties"]?["restCategory"] != nil { result.source.context["restCategory"] = .string(label) }
        return result
    }

    /// Sums only say something about amounts, and a data point that is there twice is a mistake that a sum would hide.
    private func check(_ rows: [JSON], _ names: [String], members: String, dimensions: [String], values: String) throws {
        var points: [[JSON?]: Int] = [:]
        for (index, row) in rows.enumerated() {
            guard let value = row.objectValue?[values], value.numberValue != nil else {
                throw failure("source.rows[\(index)].\(values)", "This has to be a number, so that it can be gathered.", "Give the row a number, or leave it out.",
                              ["projection.others"])
            }
            guard (value.doubleValue ?? 0) >= 0 else {
                throw failure("source.rows[\(index)].\(values)", "A value below zero can't be gathered: the sum would hide it.", "Remove others.", ["projection.others"])
            }
            let point = [.string(names[index])] + dimensions.map { row.objectValue?[$0] }
            if let earlier = points.updateValue(index, forKey: point) {
                throw failure("source.rows[\(index)]", "\(names[index]) is already there in the same place.",
                              "Leave one of the rows out, or add them up with prepare.", ["source.rows[\(earlier)]"])
            }
        }
    }

    private func sum(_ rows: [JSON], by columns: [String], of values: String, sorted: Bool, limits: PivotLimits) throws -> [JSONObject] {
        let definition = PivotDefinition(groupBy: columns, measures: [.init(values, .sum, of: values)], sort: sorted ? [.init(values, descending: true)] : [])
        do {
            return try definition.evaluate(PivotSource(json: .array(rows)), limits: limits).objects()
        } catch let error as PivotError {
            throw failure("projection.others", error.message, "Change the row, or remove others.", error.row.map { ["source.rows[\($0)]"] } ?? [])
        }
    }

    private func failure(_ path: String, _ message: String, _ suggestion: String, _ related: [String] = []) -> DiagramDocumentError {
        DiagramDocumentError(findings: [SelectionFinding(rule: "others", path: path, related: related, message: message, suggestion: suggestion)])
    }
}
