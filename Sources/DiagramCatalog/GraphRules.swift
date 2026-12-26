// SPDX-License-Identifier: Apache-2.0

/// The rules of links, trees and structures written as rows. A row the schemas
/// already reject is skipped here, so nothing is reported twice.
extension SemanticRules {
    /// The findings for such a profile, or nil for any other specimen.
    static func graphFindings(_ id: String, data: JSONValue, context: JSONValue?) -> [SemanticDiagnostic]? {
        let rows = data.arrayValue ?? []
        switch id {
        case "control-flow":
            return repeats(rows, by: ["source", "target", "label"]) + flow(rows, nodes: context?["nodes"]?.arrayValue)
        case "state-transition":
            return repeats(rows, by: ["source", "event", "guard"]) + states(rows, context: context)
        case "sequence-interaction":
            return declared(context?["participants"]?.arrayValue, as: "participant", at: "context.participants", rows)
                + replies(rows)
        case "entity-relationship":
            return repeats(rows, by: ["entity", "attribute"])
                + unknownEnds(of: context?["relationships"]?.arrayValue ?? [], at: "context.relationships",
                              names: Set(rows.compactMap { $0["entity"]?.stringValue }), what: "an entity of the rows")
        case "uml-class":
            return classes(rows, context: context)
        case "mindmap", "work-breakdown", "radial-node-tree", "packed-containment":
            return tree(rows)
        default:
            return systemFindings(id, rows: rows, context: context)
        }
    }

    // MARK: Rows

    /// Rows that agree in every field; a field left out counts as its own value.
    static func repeats(_ rows: [JSONValue], by fields: [String], at path: String = "data") -> [SemanticDiagnostic] {
        var first: [[String?]: Int] = [:]
        var found: [SemanticDiagnostic] = []
        for (index, row) in rows.enumerated() {
            let key = fields.map { row[$0]?.stringValue ?? row[$0]?.numberValue.map { format($0 + 0) } }
            guard key[0] != nil else { continue }
            if let earlier = first[key] {
                found.append(SemanticDiagnostic(
                    kind: .duplicateKey, severity: .violation, path: "\(path)[\(index)]", related: ["\(path)[\(earlier)]"],
                    message: "\(path)[\(earlier)] and \(path)[\(index)] have the same \(fields.joined(separator: ", ")): \(key.compactMap(\.self).joined(separator: " / ")).",
                    suggestion: "Keep one of the two, or tell them apart."))
            } else {
                first[key] = index
            }
        }
        return found
    }

    /// Sources and targets that aren't among `names`.
    static func unknownEnds(of links: [JSONValue], at path: String, names: Set<String>, what: String) -> [SemanticDiagnostic] {
        links.enumerated().flatMap { index, link in
            ["source", "target"].compactMap { end in
                guard let name = link[end]?.stringValue, !names.contains(name) else { return nil }
                return SemanticDiagnostic(kind: .unknownReference, severity: .violation, path: "\(path)[\(index)].\(end)",
                                          message: "\(name) is not \(what).",
                                          suggestion: "Correct the name, or add \(name).")
            }
        }
    }

    /// A declared list names each thing once and leaves none of the rows' out.
    static func declared(_ list: [JSONValue]?, as field: String, at path: String, _ rows: [JSONValue]) -> [SemanticDiagnostic] {
        guard let list else { return [] }
        return repeats(list, by: [field], at: path)
            + unknownEnds(of: rows, at: "data", names: Set(list.compactMap { $0[field]?.stringValue }), what: "listed in \(path)")
    }

    // MARK: Flows and states

    static func flow(_ rows: [JSONValue], nodes: [JSONValue]?) -> [SemanticDiagnostic] {
        var found = declared(nodes, as: "node", at: "context.nodes", rows)
        for (index, node) in (nodes ?? []).enumerated() {
            guard let name = node["node"]?.stringValue else { continue }
            let path = "context.nodes[\(index)]"
            func against(_ end: String, _ message: String, _ suggestion: String) {
                guard let row = rows.firstIndex(where: { $0[end]?.stringValue == name }) else { return }
                found.append(SemanticDiagnostic(kind: .contradiction, severity: .violation, path: "data[\(row)].\(end)",
                                                related: [path], message: message, suggestion: suggestion))
            }
            switch node["kind"]?.stringValue {
            case "start":
                against("target", "A way leads into the start \(name).", "Turn the way around, or make \(name) a step.")
            case "end":
                against("source", "A way leads out of the end \(name).", "Turn the way around, or make \(name) a step.")
            case "decision":
                let ways = rows.filter { $0["source"]?.stringValue == name }
                let labels = ways.compactMap { $0["label"]?.stringValue }
                guard ways.count < 2 || Set(labels).count < ways.count else { continue }
                found.append(SemanticDiagnostic(
                    kind: .contradiction, severity: .violation, path: path,
                    message: ways.count < 2 ? "The decision \(name) has \(ways.count) ways out."
                        : "The ways out of the decision \(name) don't all have their own label.",
                    suggestion: "Give it at least two ways out and say for each when it is taken, or make \(name) a step."))
            default:
                continue
            }
        }
        return found
    }

    static func states(_ rows: [JSONValue], context: JSONValue?) -> [SemanticDiagnostic] {
        var next: [String: [String]] = [:]
        var known: [String] = []
        for row in rows {
            guard let source = row["source"]?.stringValue, let target = row["target"]?.stringValue else { continue }
            next[source, default: []].append(target)
            for name in [source, target] where !known.contains(name) { known.append(name) }
        }
        var found: [SemanticDiagnostic] = []
        func unknown(_ name: String, _ path: String) {
            found.append(SemanticDiagnostic(kind: .unknownReference, severity: .violation, path: path,
                                            message: "\(name) is not a state of the rows.",
                                            suggestion: "Correct the name, or add a transition of \(name)."))
        }
        for (index, name) in (context?["final"]?.arrayValue ?? []).enumerated() {
            guard let name = name.stringValue else { continue }
            if !known.contains(name) {
                unknown(name, "context.final[\(index)]")
            } else if let row = rows.firstIndex(where: { $0["source"]?.stringValue == name }) {
                found.append(SemanticDiagnostic(kind: .contradiction, severity: .violation, path: "data[\(row)].source",
                                                related: ["context.final[\(index)]"],
                                                message: "A transition leaves the final state \(name).",
                                                suggestion: "Remove the transition, or take \(name) off the final states."))
            }
        }
        guard let initial = context?["initial"]?.stringValue else { return found }
        guard known.contains(initial) else {
            unknown(initial, "context.initial")
            return found
        }
        var reached: Set = [initial]
        var pending = [initial]
        while let state = pending.popLast() {
            for target in next[state] ?? [] where reached.insert(target).inserted { pending.append(target) }
        }
        let missed = known.filter { !reached.contains($0) }
        if !missed.isEmpty {
            found.append(SemanticDiagnostic(kind: .unreachable, severity: .violation, path: "data", related: ["context.initial"],
                                            message: "No transitions lead from \(initial) to \(missed.joined(separator: ", ")).",
                                            suggestion: "Add the missing transition, or choose another initial state."))
        }
        return found
    }

    // MARK: Messages

    static func replies(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        var open: [[String]: Int] = [:]
        var found: [SemanticDiagnostic] = []
        for (index, row) in rows.enumerated() {
            guard let source = row["source"]?.stringValue, let target = row["target"]?.stringValue else { continue }
            switch row["kind"]?.stringValue ?? "call" {
            case "call":
                open[[source, target], default: 0] += 1
            case "reply" where open[[target, source], default: 0] > 0:
                open[[target, source], default: 0] -= 1
            case "reply":
                found.append(SemanticDiagnostic(kind: .contradiction, severity: .violation, path: "data[\(index)].kind",
                                                message: "\(source) replies to \(target), but no call from there is waiting.",
                                                suggestion: "Add the call before it, or make this a message."))
            default:
                continue
            }
        }
        return found
    }

    // MARK: Classes

    static func classes(_ rows: [JSONValue], context: JSONValue?) -> [SemanticDiagnostic] {
        let list = context?["classes"]?.arrayValue ?? []
        let relations = context?["relations"]?.arrayValue ?? []
        let kinds = Dictionary(list.compactMap { entry in entry["class"]?.stringValue.map { ($0, entry["kind"]?.stringValue ?? "class") } },
                               uniquingKeysWith: { first, _ in first })
        var found = repeats(rows, by: ["class", "member", "parameters"]) + repeats(list, by: ["class"], at: "context.classes")
        for (index, row) in rows.enumerated() {
            guard let name = row["class"]?.stringValue else { continue }
            let section = row["section"]?.stringValue ?? "attribute"
            func contradiction(_ field: String, _ message: String, _ suggestion: String) {
                found.append(SemanticDiagnostic(kind: .contradiction, severity: .violation, path: "data[\(index)].\(field)",
                                                message: message, suggestion: suggestion))
            }
            if row["parameters"] != nil, section != "operation" {
                contradiction("parameters", "Only an operation has parameters.", "Make the member an operation, or remove its parameters.")
            }
            if section == "value", kinds[name] != "enumeration" {
                contradiction("section", "\(name) has a value but is not an enumeration.",
                              "List \(name) in context.classes as an enumeration, or make the member an attribute.")
            }
        }
        found += unknownEnds(of: relations, at: "context.relations",
                             names: Set(rows.compactMap { $0["class"]?.stringValue }).union(kinds.keys), what: "a class of the rows or of context.classes")
        var above: [String: [String]] = [:]
        for (index, relation) in relations.enumerated() {
            guard let kind = relation["kind"]?.stringValue, ["inheritance", "realization"].contains(kind),
                  let source = relation["source"]?.stringValue, let target = relation["target"]?.stringValue else { continue }
            if kind == "realization", kinds[target] != "interface" {
                found.append(SemanticDiagnostic(kind: .contradiction, severity: .violation, path: "context.relations[\(index)].target",
                                                message: "\(source) realizes \(target), which is not an interface.",
                                                suggestion: "List \(target) in context.classes as an interface, or use inheritance."))
            }
            if source == target || isAbove(source, target, in: above) {
                found.append(SemanticDiagnostic(kind: .cycle, severity: .violation, path: "context.relations[\(index)]",
                                                message: "\(source) would be above itself through \(target).",
                                                suggestion: "Turn one of these relations around, or remove it."))
            } else {
                above[source, default: []].append(target)
            }
        }
        return found
    }

    /// Whether `name` is found by going up from `start`.
    static func isAbove(_ name: String, _ start: String, in above: [String: [String]]) -> Bool {
        var seen: Set = [start]
        var pending = [start]
        while let next = pending.popLast() {
            if next == name { return true }
            pending += (above[next] ?? []).filter { seen.insert($0).inserted }
        }
        return false
    }

    // MARK: Trees

    /// One root and everything else below it.
    static func tree(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        let roots = rows.indices.filter { rows[$0]["parent"] == nil && rows[$0]["node"]?.stringValue != nil }
        let root = roots.count == 1 ? [] : [SemanticDiagnostic(
            kind: .contradiction, severity: .violation, path: roots.count > 1 ? "data[\(roots[1])].parent" : "data",
            related: roots.first.map { ["data[\($0)]"] } ?? [],
            message: roots.isEmpty ? "Every row has a parent, so nothing is at the top." : "\(roots.count) rows have no parent.",
            suggestion: "Leave the parent out for the root only.")]
        return repeats(rows, by: ["node"]) + root + parents(rows)
    }

    /// Parents that aren't nodes, and nodes below themselves.
    static func parents(_ rows: [JSONValue], of field: String = "node") -> [SemanticDiagnostic] {
        var found: [SemanticDiagnostic] = []
        let parents = Dictionary(rows.compactMap { row in row[field]?.stringValue.map { ($0, row["parent"]?.stringValue) } },
                                 uniquingKeysWith: { first, _ in first })
        for (index, row) in rows.enumerated() {
            guard let node = row[field]?.stringValue, let parent = row["parent"]?.stringValue else { continue }
            guard parents.keys.contains(parent) else {
                found.append(SemanticDiagnostic(kind: .unknownReference, severity: .violation, path: "data[\(index)].parent",
                                                message: "\(parent) is not a \(field) of the rows.",
                                                suggestion: "Correct the name, or add a row for \(parent)."))
                continue
            }
            // Up from here: a circle ends where it began, or goes on without this row.
            var seen: Set = [node]
            var next = parents[node] ?? nil
            while let name = next, seen.insert(name).inserted { next = parents[name] ?? nil }
            if next == node {
                found.append(SemanticDiagnostic(kind: .cycle, severity: .violation, path: "data[\(index)].parent",
                                                message: "\(node) is below itself.",
                                                suggestion: "Give one \(field) of the circle another parent."))
            }
        }
        return found
    }
}
