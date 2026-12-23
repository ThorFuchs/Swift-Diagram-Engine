// SPDX-License-Identifier: Apache-2.0

/// The rules of networks, systems and records with roles, written as rows.
extension SemanticRules {
    /// The findings for such a profile, or nil for any other specimen.
    static func systemFindings(_ id: String, rows: [JSONValue], context: JSONValue?) -> [SemanticDiagnostic]? {
        func list(_ name: String) -> [JSONValue]? { context?[name]?.arrayValue }
        switch id {
        case "user-journey":
            return repeats(rows, by: ["section", "step"]) + interrupted(rows, by: "section")
        case "kanban-workflow":
            return repeats(rows, by: ["card"])
                + (list("columns").map { unlisted(rows, "column", in: $0.compactMap(\.stringValue), at: "context.columns") } ?? [])
        case "packet-layout":
            // The lengths alone place the fields, so they can't overlap or leave a gap.
            return []
        case "ishikawa-cause-effect":
            return tree(rows) + (rows.count > 1 ? [] : [
                contradiction(at: "data", "The effect has no group of causes.", "Add a row with the effect as its parent."),
            ])
        case "force-network", "circular-network":
            return links(rows, context)
        case "radial-network":
            return links(rows, context) + unlinked(rows, center: context?["center"]?.stringValue)
        case "clustered-network":
            let nodes = list("nodes") ?? []
            return links(rows, context) + declared(nodes, as: "node", at: "context.nodes", rows)
                + (nodes.contains { $0["group"] != nil } ? [] : [
                    contradiction(at: "context.nodes", "No node has a group.", "Give the nodes that belong together the same group."),
                ])
        case "rank-constrained-network":
            let nodes = list("nodes") ?? []
            return links(rows, context) + declared(nodes, as: "node", at: "context.nodes", rows)
                + unlisted(nodes, "level", of: "context.nodes", in: (list("levels") ?? []).compactMap(\.stringValue), at: "context.levels")
        case "network-topology":
            let networks = list("networks")
            return repeats(rows, by: ["network", "host"]) + repeats(rows, by: ["address", "network"])
                + repeats(networks ?? [], by: ["network"], at: "context.networks")
                + (networks.map { unlisted(rows, "network", in: $0.compactMap { $0["network"]?.stringValue }, at: "context.networks") } ?? [])
        case "swimlane-process":
            return repeats(rows, by: ["source", "target", "label"]) + flow(rows, nodes: list("nodes"))
        case "use-case":
            return repeats(rows, by: ["source", "target", "kind"]) + useCases(rows, actors: list("actors") ?? [])
        case "requirement-traceability":
            return requirements(rows, elements: list("elements") ?? [], relations: list("relations") ?? [])
        case "c4-system-context", "c4-container":
            return architecture(rows, elements: list("elements") ?? [], containers: id == "c4-container")
        case "component-interface":
            return interfaces(rows, components: list("components") ?? [])
        case "deployment-topology":
            return deployment(rows, links: list("links") ?? [])
        case "object-instance":
            let objects = list("objects") ?? [], links = list("links") ?? []
            return repeats(rows, by: ["object", "attribute"]) + repeats(objects, by: ["object"], at: "context.objects")
                + repeats(links, by: ["source", "target", "label"], at: "context.links")
                + unknownEnds(of: links, at: "context.links", names: names(rows + objects, "object"), what: "an object of the rows or of context.objects")
        default:
            return planFindings(id, rows: rows, context: context)
        }
    }

    // MARK: Rows

    static func names(_ rows: [JSONValue], _ field: String) -> Set<String> {
        Set(rows.compactMap { $0[field]?.stringValue })
    }

    static func contradiction(at path: String, related: [String] = [], _ message: String, _ suggestion: String) -> SemanticDiagnostic {
        SemanticDiagnostic(kind: .contradiction, severity: .violation, path: path, related: related, message: message, suggestion: suggestion)
    }

    /// Rows whose field isn't one of the listed names.
    static func unlisted(_ rows: [JSONValue], _ field: String, of rowsPath: String = "data", in list: [String], at path: String) -> [SemanticDiagnostic] {
        rows.enumerated().compactMap { index, row in
            guard let name = row[field]?.stringValue, !list.contains(name) else { return nil }
            return SemanticDiagnostic(kind: .unknownReference, severity: .violation, path: "\(rowsPath)[\(index)].\(field)", related: [path],
                                      message: "\(name) is not listed in \(path).", suggestion: "Correct the name, or add \(name) to \(path).")
        }
    }

    /// Rows that return to an earlier value of `field` after another one.
    static func interrupted(_ rows: [JSONValue], by field: String) -> [SemanticDiagnostic] {
        var last: [String: Int] = [:]
        var found: [SemanticDiagnostic] = []
        for (index, row) in rows.enumerated() {
            guard let name = row[field]?.stringValue else { continue }
            if let earlier = last[name], earlier != index - 1 {
                found.append(contradiction(at: "data[\(index)].\(field)", related: ["data[\(earlier)]"],
                                           "\(name) continues after another \(field).", "Move the row to the others of \(name), or give it another \(field)."))
            }
            last[name] = index
        }
        return found
    }

    // MARK: Networks

    /// Links that appear twice; without a direction, also the other way round.
    private static func links(_ rows: [JSONValue], _ context: JSONValue?) -> [SemanticDiagnostic] {
        if context?["directed"]?.boolValue == true { return repeats(rows, by: ["source", "target", "label"]) }
        return repeats(rows.map { row in
            guard var link = row.objectValue, let source = row["source"]?.stringValue, let target = row["target"]?.stringValue else { return row }
            link["source"] = .string(min(source, target))
            link["target"] = .string(max(source, target))
            return .object(link)
        }, by: ["source", "target", "label"])
    }

    private static func unlinked(_ rows: [JSONValue], center: String?) -> [SemanticDiagnostic] {
        guard let center else { return [] }
        var next: [String: [String]] = [:]
        var known: [String] = []
        for row in rows {
            guard let source = row["source"]?.stringValue, let target = row["target"]?.stringValue else { continue }
            for (name, other) in [(source, target), (target, source)] {
                if next[name] == nil { known.append(name) }
                next[name, default: []].append(other)
            }
        }
        guard next[center] != nil else {
            return [SemanticDiagnostic(kind: .unknownReference, severity: .violation, path: "context.center",
                                       message: "\(center) is not a node of the rows.", suggestion: "Correct the name, or add a link of \(center).")]
        }
        var reached: Set = [center]
        var pending = [center]
        while let name = pending.popLast() { pending += (next[name] ?? []).filter { reached.insert($0).inserted } }
        let missed = known.filter { !reached.contains($0) }
        return missed.isEmpty ? [] : [
            SemanticDiagnostic(kind: .unreachable, severity: .violation, path: "data", related: ["context.center"],
                               message: "No links lead from \(center) to \(missed.joined(separator: ", ")).",
                               suggestion: "Add the missing link, or draw the parts on their own."),
        ]
    }

    // MARK: Systems

    private static func useCases(_ rows: [JSONValue], actors: [JSONValue]) -> [SemanticDiagnostic] {
        let people = names(actors, "actor")
        return repeats(actors, by: ["actor"], at: "context.actors") + rows.enumerated().compactMap { index, row in
            guard let source = row["source"]?.stringValue, let target = row["target"]?.stringValue else { return nil }
            let kind = row["kind"]?.stringValue ?? "association"
            let count = [source, target].filter(people.contains).count
            if kind == "association" {
                return count == 1 ? nil : contradiction(
                    at: "data[\(index)]", related: ["context.actors"],
                    "\(source) and \(target) are both \(count == 2 ? "actors" : "use cases").",
                    count == 2 ? "Join each actor with the use case they take part in." : "List the actor in context.actors, or use include or extend.")
            }
            return count == 0 && source != target ? nil : contradiction(
                at: "data[\(index)].kind", "\(kind) joins two different use cases, not \(source) and \(target).", "Use an association, or name two use cases.")
        }
    }

    private static func requirements(_ rows: [JSONValue], elements: [JSONValue], relations: [JSONValue]) -> [SemanticDiagnostic] {
        let required = names(rows, "requirement"), parts = names(elements, "element")
        var found = repeats(rows, by: ["requirement"]) + repeats(elements, by: ["element"], at: "context.elements")
        for (index, element) in elements.enumerated() {
            guard let name = element["element"]?.stringValue, required.contains(name) else { continue }
            found.append(contradiction(at: "context.elements[\(index)].element", "\(name) is also a requirement.", "Give the element another name."))
        }
        let path = "context.relations"
        found += repeats(relations, by: ["source", "target", "kind"], at: path)
            + unknownEnds(of: relations, at: path, names: required.union(parts), what: "a requirement or an element")
        var above: [String: [String]] = [:]
        for (index, relation) in relations.enumerated() {
            guard let kind = relation["kind"]?.stringValue, kind != "traces",
                  let source = relation["source"]?.stringValue, let target = relation["target"]?.stringValue else { continue }
            let ends = ["satisfies", "verifies"].contains(kind) ? [("target", target)] : [("source", source), ("target", target)]
            for (end, name) in ends where parts.contains(name) && !required.contains(name) {
                found.append(contradiction(at: "\(path)[\(index)].\(end)", "\(kind) needs a requirement here, but \(name) is an element.",
                                           "Name a requirement, turn the relation around, or use traces."))
            }
            guard kind == "contains" else { continue }
            if source == target || isAbove(source, target, in: above) {
                found.append(SemanticDiagnostic(kind: .cycle, severity: .violation, path: "\(path)[\(index)]",
                                                message: "\(source) would contain itself through \(target).",
                                                suggestion: "Turn one of these relations around, or remove it."))
            } else {
                above[source, default: []].append(target)
            }
        }
        return found
    }

    private static func architecture(_ rows: [JSONValue], elements: [JSONValue], containers: Bool) -> [SemanticDiagnostic] {
        let inside: Set = containers ? ["container", "database", "queue"] : ["system"]
        var found = repeats(rows, by: ["source", "target", "label"]) + declared(elements, as: "element", at: "context.elements", rows)
        if !elements.contains(where: { $0["kind"]?.stringValue.map(inside.contains) == true }) {
            found.append(contradiction(at: "context.elements", containers ? "The system has no parts." : "Every system is external.",
                                       containers ? "Add a container, database or queue." : "Add the system the drawing is about."))
        }
        for (index, element) in elements.enumerated() where containers && element["technology"] != nil {
            guard let kind = element["kind"]?.stringValue, !inside.contains(kind) else { continue }
            found.append(contradiction(at: "context.elements[\(index)].technology", "Only the parts of the system have a technology.",
                                       "Remove it, or say it in the description."))
        }
        return found
    }

    private static func interfaces(_ rows: [JSONValue], components: [JSONValue]) -> [SemanticDiagnostic] {
        let known = names(rows, "component")
        var found = repeats(rows, by: ["component", "interface"]) + repeats(components, by: ["component"], at: "context.components")
        for (index, component) in components.enumerated() {
            guard let name = component["component"]?.stringValue, !known.contains(name) else { continue }
            found.append(SemanticDiagnostic(kind: .unknownReference, severity: .violation, path: "context.components[\(index)].component",
                                            message: "\(name) is not a component of the rows.", suggestion: "Correct the name, or add a row for \(name)."))
        }
        let provided = names(rows.filter { $0["role"]?.stringValue == "provides" }, "interface")
        for (index, row) in rows.enumerated() where row["role"]?.stringValue == "requires" {
            guard let name = row["interface"]?.stringValue, !provided.contains(name) else { continue }
            found.append(contradiction(at: "data[\(index)].interface", "No component provides \(name).", "Add the component that provides \(name)."))
        }
        return found
    }

    private static func deployment(_ rows: [JSONValue], links: [JSONValue]) -> [SemanticDiagnostic] {
        let artifacts = names(rows.filter { $0["kind"]?.stringValue == "artifact" }, "node")
        var found = repeats(rows, by: ["node"]) + parents(rows)
        for (index, row) in rows.enumerated() {
            guard let parent = row["parent"]?.stringValue, artifacts.contains(parent) else { continue }
            found.append(contradiction(at: "data[\(index)].parent", "\(parent) is an artifact, so nothing runs in it.",
                                       "Name the node both run in, or make \(parent) a node."))
        }
        return found + repeats(links, by: ["source", "target", "label"], at: "context.links")
            + unknownEnds(of: links, at: "context.links", names: names(rows, "node"), what: "a node of the rows")
    }
}
