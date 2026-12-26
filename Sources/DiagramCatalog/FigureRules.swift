// SPDX-License-Identifier: Apache-2.0

/// The rules of networks and trees whose nodes, links or places stand for something: sizes, rings, gates, chances.
extension SemanticRules {
    /// The findings for a type of this group, or nil for any other specimen.
    static func figureFindings(_ id: String, rows: [JSONValue], context: JSONValue?) -> [SemanticDiagnostic]? {
        let nodes = context?["nodes"]?.arrayValue ?? []
        switch id {
        case "bipartite-network":
            return repeats(rows, by: ["left", "right"])
        case "bundled-network":
            return repeats(rows, by: ["source", "target"]) + declared(nodes, as: "node", at: "context.nodes", rows)
                + nestedGroups(context?["groups"]?.arrayValue ?? [], nodes)
        case "causal-loop":
            return repeats(rows, by: ["source", "target"]) + toItself(rows) + causalLoops(rows, context?["loops"]?.arrayValue ?? [])
        case "concept-map":
            return repeats(rows, by: ["source", "label", "target"])
        case "neural-network":
            return repeats(rows, by: ["layer"]) + (rows.count > 1 ? [] : [
                contradiction(at: "data", "The network has one layer.", "Add the layer that the data goes to."),
            ])
        case "ring-network":
            return undirectedRepeats(rows) + declared(nodes, as: "node", at: "context.nodes", rows) + rings(nodes, context?["rings"]?.arrayValue ?? [])
        case "valued-network":
            return (context?["directed"]?.boolValue == true ? repeats(rows, by: ["source", "target"]) : undirectedRepeats(rows))
                + declared(nodes, as: "node", at: "context.nodes", rows)
                + allOrNone(rows, "weight", at: "data", what: "links") + allOrNone(nodes, "value", at: "context.nodes", what: "nodes")
        case "data-lineage":
            return repeats(rows, by: ["dataset", "column"]) + lineage(rows, context?["links"]?.arrayValue ?? [])
        case "bow-tie":
            return repeats(rows, by: ["side", "path", "barrier"]) + bowTie(rows)
        case "fault-tree":
            return tree(rows) + faults(rows)
        case "decision-tree":
            return tree(rows) + decisions(rows)
        case "family-tree":
            return repeats(rows, by: ["person"]) + family(rows, context?["partnerships"]?.arrayValue ?? [])
        default:
            return nil
        }
    }

    // MARK: Networks

    /// Links that appear twice, either way round.
    private static func undirectedRepeats(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        repeats(rows.map { row in
            guard let source = row["source"]?.stringValue, let target = row["target"]?.stringValue else { return row }
            return .object(["source": .string(min(source, target)), "target": .string(max(source, target))])
        }, by: ["source", "target"])
    }

    private static func toItself(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        rows.enumerated().compactMap { index, row in
            guard let source = row["source"]?.stringValue, source == row["target"]?.stringValue else { return nil }
            return contradiction(at: "data[\(index)]", "\(source) acts on itself.", "Name what lies in between as a node of its own.")
        }
    }

    /// A member that some have and others don't.
    private static func allOrNone(_ rows: [JSONValue], _ field: String, at path: String, what: String) -> [SemanticDiagnostic] {
        guard let first = rows.first, let other = rows.firstIndex(where: { ($0[field] == nil) != (first[field] == nil) }) else { return [] }
        return [contradiction(at: "\(path)[\(other)]", related: ["\(path)[0]"], "Some \(what) have a \(field) and others don't.", "Give all \(what) a \(field), or none.")]
    }

    private static func nestedGroups(_ groups: [JSONValue], _ nodes: [JSONValue]) -> [SemanticDiagnostic] {
        var found = repeats(groups, by: ["group"], at: "context.groups")
        let parents = Dictionary(groups.compactMap { entry in entry["group"]?.stringValue.map { ($0, entry["parent"]?.stringValue) } }, uniquingKeysWith: { first, _ in first })
        func above(_ group: String) -> [String] {
            var path: [String] = [], next = parents[group] ?? nil
            while let name = next, !path.contains(name) { path.append(name); next = parents[name] ?? nil }
            return path
        }
        let own = names(nodes, "group"), used = own.union(own.flatMap(above))
        for (index, entry) in groups.enumerated() {
            guard let group = entry["group"]?.stringValue else { continue }
            if above(group).contains(group) {
                found.append(SemanticDiagnostic(kind: .cycle, severity: .violation, path: "context.groups[\(index)].parent",
                                                message: "\(group) is inside itself.", suggestion: "Give one group of the circle another parent."))
            } else if !used.contains(group) {
                found.append(SemanticDiagnostic(kind: .emptySegment, severity: .violation, path: "context.groups[\(index)].group",
                                                message: "The group \(group) has no node.", suggestion: "Correct the name, or remove the group."))
            }
        }
        return found
    }

    private static func causalLoops(_ rows: [JSONValue], _ loops: [JSONValue]) -> [SemanticDiagnostic] {
        let links = Set(rows.map { [$0["source"]?.stringValue, $0["target"]?.stringValue] }), known = names(rows, "source").union(names(rows, "target"))
        return loops.enumerated().flatMap { index, loop -> [SemanticDiagnostic] in
            let path = (loop["nodes"]?.arrayValue ?? []).map(\.stringValue)
            return path.indices.compactMap { position in
                let place = "context.loops[\(index)].nodes[\(position)]"
                guard let node = path[position], let next = path[(position + 1) % path.count] else { return nil }
                guard known.contains(node) else {
                    return SemanticDiagnostic(kind: .unknownReference, severity: .violation, path: place, message: "\(node) is not a node of the rows.",
                                              suggestion: "Correct the name, or add a row with \(node).")
                }
                guard known.contains(next), !links.contains([node, next]) else { return nil }
                return contradiction(at: place, "No row leads from \(node) to \(next), so this is no loop.", "Name the nodes along their links, or add the row.")
            }
        }
    }

    private static func rings(_ nodes: [JSONValue], _ rings: [JSONValue]) -> [SemanticDiagnostic] {
        let limits = rings.compactMap { $0["from"]?.numberValue }
        guard limits.count == rings.count, let last = limits.last else { return [] }
        if let index = limits.indices.dropFirst().first(where: { limits[$0] >= limits[$0 - 1] }) {
            return [SemanticDiagnostic(kind: .outOfOrder, severity: .violation, path: "context.rings[\(index)].from", related: ["context.rings[\(index - 1)].from"],
                                       message: "The limit \(format(limits[index])) isn't below \(format(limits[index - 1])).",
                                       suggestion: "Order the rings from the inside to the outside, the highest limit first.")]
        }
        let values = nodes.compactMap { $0["value"]?.numberValue }
        let outside = nodes.enumerated().compactMap { index, node -> SemanticDiagnostic? in
            guard let value = node["value"]?.numberValue, value < last else { return nil }
            return SemanticDiagnostic(kind: .incompleteRange, severity: .violation, path: "context.nodes[\(index)].value", related: ["context.rings"],
                                      message: "\(node["node"]?.stringValue ?? "The node") has the value \(format(value)), below the last ring.",
                                      suggestion: "Lower the limit of the last ring to \(format(value)) or less.")
        }
        let empty = limits.indices.compactMap { index -> SemanticDiagnostic? in
            guard !values.contains(where: { value in limits.firstIndex { value >= $0 } == index }) else { return nil }
            return SemanticDiagnostic(kind: .emptySegment, severity: .violation, path: "context.rings[\(index)]",
                                      message: "No node lies on the ring from \(format(limits[index])).", suggestion: "Remove the ring, or change its limit.")
        }
        return outside + empty
    }

    private static func lineage(_ rows: [JSONValue], _ links: [JSONValue]) -> [SemanticDiagnostic] {
        let sets = names(rows, "dataset"), columns = Set(rows.map { [$0["dataset"]?.stringValue, $0["column"]?.stringValue] })
        var seen: [[String?]: Int] = [:]
        return links.enumerated().flatMap { index, link -> [SemanticDiagnostic] in
            var found = ["source", "target"].compactMap { side -> SemanticDiagnostic? in
                guard let set = link[side]?["dataset"]?.stringValue else { return nil }
                let column = link[side]?["column"]?.stringValue, path = "context.links[\(index)].\(side)"
                guard sets.contains(set) else {
                    return SemanticDiagnostic(kind: .unknownReference, severity: .violation, path: path + ".dataset", related: ["data"],
                                              message: "\(set) is not a data set of the rows.", suggestion: "Correct the name, or add the columns of \(set).")
                }
                guard let column, !columns.contains([set, column]) else { return nil }
                return SemanticDiagnostic(kind: .unknownReference, severity: .violation, path: path + ".column", related: ["data"],
                                          message: "\(set) has no column \(column).", suggestion: "Correct the name, or add a row for the column.")
            }
            let key = ["source", "target"].flatMap { [link[$0]?["dataset"]?.stringValue, link[$0]?["column"]?.stringValue] } + [link["label"]?.stringValue]
            if let earlier = seen[key] {
                found.append(SemanticDiagnostic(kind: .duplicateKey, severity: .violation, path: "context.links[\(index)]", related: ["context.links[\(earlier)]"],
                                                message: "The link is there twice.", suggestion: "Keep one of the two."))
            } else {
                seen[key] = index
            }
            return found
        }
    }

    // MARK: Trees

    private static func bowTie(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        let missing = ["threat", "consequence"].filter { side in !rows.contains { $0["side"]?.stringValue == side } }.map { (side: String) in
            contradiction(at: "data", "There is no \(side).", "Add a row with the side \(side).")
        }
        // A row without a barrier says that the path is open.
        let open = rows.enumerated().compactMap { index, row -> SemanticDiagnostic? in
            guard row["barrier"] == nil, let path = row["path"]?.stringValue,
                  let other = rows.firstIndex(where: { $0["barrier"] != nil && $0["path"] == row["path"] && $0["side"] == row["side"] }) else { return nil }
            return contradiction(at: "data[\(index)]", related: ["data[\(other)]"], "\(path) has a row without a barrier and one with a barrier.", "Remove the row without a barrier, or name the barrier.")
        }
        return missing + open
    }

    private static func faults(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        let causes = names(rows, "parent"), basic = rows.indices.filter { !causes.contains(rows[$0]["node"]?.stringValue ?? "") }
        let first = basic.first.map { rows[$0]["probability"] != nil }
        return rows.enumerated().compactMap { index, row in
            guard let node = row["node"]?.stringValue else { return nil }
            let path = "data[\(index)]"
            if causes.contains(node) {
                if row["gate"] == nil { return contradiction(at: path, "\(node) has causes but no gate.", "Say with the gate whether one cause is enough (or) or all are needed (and).") }
                if row["probability"] != nil { return contradiction(at: path + ".probability", "The probability of \(node) follows from its causes.", "Remove it.") }
            } else {
                if row["gate"] != nil { return contradiction(at: path + ".gate", "\(node) has a gate but no causes.", "Add its causes, or remove the gate.") }
                if (row["probability"] != nil) != first {
                    return contradiction(at: path, related: basic.first.map { ["data[\($0)]"] } ?? [], "Some events without causes have a probability and others don't.", "Give all of them a probability, or none.")
                }
            }
            return nil
        }
    }

    private static func decisions(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        let parents = names(rows, "parent")
        let kinds = Dictionary(rows.compactMap { row in row["node"]?.stringValue.map { ($0, row["kind"]?.stringValue) } }, uniquingKeysWith: { first, _ in first })
        return rows.enumerated().flatMap { index, row -> [SemanticDiagnostic] in
            guard let node = row["node"]?.stringValue, let kind = row["kind"]?.stringValue else { return [] }
            let path = "data[\(index)]", parent = row["parent"]?.stringValue
            var found: [SemanticDiagnostic] = []
            if kind == "result" {
                if parents.contains(node) { found.append(contradiction(at: path + ".kind", "The result \(node) has branches.", "Make it a decision or a chance.")) }
                if row["value"] == nil { found.append(contradiction(at: path, "The result \(node) has no value.", "Say what it is worth, 0 if nothing.")) }
            } else if !parents.contains(node) {
                found.append(contradiction(at: path + ".kind", "\(node) has no branches.", "Add them, or make it a result with a value."))
            }
            if parent == nil, let field = ["branch", "probability", kind == "result" ? "" : "value"].first(where: { row[$0] != nil }) {
                found.append(contradiction(at: "\(path).\(field)", "No branch leads to the first point, so it can't have a \(field).", "Move it to the branches that follow, or remove it."))
            }
            let isAfterChance = parent.flatMap { kinds[$0] ?? nil } == "chance"
            if isAfterChance, row["probability"] == nil {
                found.append(contradiction(at: path, "\(node) comes after a chance and has no probability.", "Say how likely the branch is."))
            } else if parent != nil, !isAfterChance, row["probability"] != nil {
                found.append(contradiction(at: path + ".probability", "\(node) doesn't come after a chance.", "Remove the probability, or make the point before it a chance."))
            }
            let shares = rows.filter { $0["parent"]?.stringValue == node }.map { $0["probability"]?.numberValue }
            if kind == "chance", !shares.isEmpty, !shares.contains(nil) {
                let sum = shares.reduce(0) { $0 + ($1 ?? 0) }
                if !near(sum, 1) { found.append(contradiction(at: path, "The probabilities after \(node) add up to \(format(sum)).", "They have to add up to 1.")) }
            }
            return found
        }
    }

    private static func family(_ rows: [JSONValue], _ partnerships: [JSONValue]) -> [SemanticDiagnostic] {
        let people = names(rows, "person")
        func list(_ value: JSONValue?) -> [String] { value?.arrayValue?.compactMap(\.stringValue) ?? [] }
        func unknown(_ names: [String], at path: String) -> [SemanticDiagnostic] {
            names.enumerated().filter { !people.contains($0.element) }.map { index, name in
                SemanticDiagnostic(kind: .unknownReference, severity: .violation, path: "\(path)[\(index)]", message: "\(name) is not a person of the rows.",
                                   suggestion: "Correct the name, or add a row for \(name).")
            }
        }
        let parents = Dictionary(rows.compactMap { row in row["person"]?.stringValue.map { ($0, list(row["parents"])) } }, uniquingKeysWith: { first, _ in first })
        var found: [SemanticDiagnostic] = [], couples: [(Set<String>, String)] = [], listed: [Set<String>: Int] = [:]
        for (index, entry) in partnerships.enumerated() {
            let pair = Set(list(entry["partners"])), path = "context.partnerships[\(index)]"
            found += unknown(list(entry["partners"]), at: path + ".partners")
            if let earlier = listed[pair] {
                found.append(SemanticDiagnostic(kind: .duplicateKey, severity: .violation, path: path, related: ["context.partnerships[\(earlier)]"],
                                                message: "The partnership of \(pair.sorted().joined(separator: " and ")) is there twice.", suggestion: "Keep one of the two."))
            }
            listed[pair] = listed[pair] ?? index
            couples.append((pair, path + ".partners"))
        }
        func ancestors(_ person: String) -> Set<String> {
            var above: Set<String> = [], open = parents[person] ?? []
            while let name = open.popLast() { if above.insert(name).inserted { open += parents[name] ?? [] } }
            return above
        }
        var above: [String: Set<String>] = [:]
        for (index, row) in rows.enumerated() {
            guard let person = row["person"]?.stringValue else { continue }
            let own = list(row["parents"]), path = "data[\(index)].parents"
            found += unknown(own, at: path)
            above[person] = ancestors(person)
            if above[person]?.contains(person) == true {
                found.append(SemanticDiagnostic(kind: .cycle, severity: .violation, path: path, message: "\(person) is their own ancestor.", suggestion: "Correct the parents of one person in the circle."))
            }
            if own.count == 2, listed[Set(own)] == nil { couples.append((Set(own), path)) }
        }
        var told: Set<Set<String>> = []
        for (pair, path) in couples where told.insert(pair).inserted {
            guard let younger = pair.sorted().first(where: { !(above[$0] ?? []).isDisjoint(with: pair.subtracting([$0])) }), above[younger]?.contains(younger) != true else { continue }
            found.append(contradiction(at: path, "\(pair.subtracting([younger]).joined()) is an ancestor and a partner of \(younger).", "Correct the parents or the partners."))
        }
        return found
    }
}
