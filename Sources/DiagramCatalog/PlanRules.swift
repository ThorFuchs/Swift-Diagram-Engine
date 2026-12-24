// SPDX-License-Identifier: Apache-2.0

/// The rules of plans, histories, records in memory and judged positions.
extension SemanticRules {
    /// The findings for such a profile, or nil for any other specimen.
    static func planFindings(_ id: String, rows: [JSONValue], context: JSONValue?) -> [SemanticDiagnostic]? {
        func list(_ name: String) -> [JSONValue]? { context?[name]?.arrayValue }
        let links = list("links") ?? []
        switch id {
        case "gantt-task-schedule":
            return repeats(rows, by: ["task", "section"]) + partly(rows, "section") + interrupted(rows, by: "section") + days(rows)
        case "ordered-event-timeline":
            return repeats(rows, by: ["event", "period", "section"]) + partly(rows, "section")
                + interrupted(rows, by: "period") + interrupted(rows, by: "section") + movedPeriods(rows)
        case "rank-constrained-event-timeline":
            return eras(rows, periods: list("periods")?.compactMap(\.stringValue), links: links)
        case "state-timing-traces":
            return traces(rows, end: context?["end"]?.numberValue)
        case "commit-history":
            return commits(rows, branches: list("branches") ?? [])
        case "c4-deployment":
            return placements(rows, links: links)
        case "enterprise-architecture":
            return layers(rows, elements: list("elements") ?? [])
        case "block-layout":
            return repeats(rows, by: ["block"]) + grid(rows, columns: context?["columns"]?.numberValue)
                + joined(links, to: names(rows, "block"), what: "a block of the rows")
        case "agent-workflow":
            let nodes = list("nodes") ?? []
            return repeats(rows, by: ["source", "target", "label"]) + flow(rows, nodes: nodes.map(\.asFlowStep))
        case "entity-relationship-chen":
            return concepts(rows, relationships: list("relationships") ?? [], weak: list("weak") ?? [])
        case "record-port-network":
            return wires(rows, links: links)
        case "linked-data-structure":
            return pointers(rows)
        case "cynefin-context-framework":
            let moves = list("moves") ?? []
            return repeats(rows, by: ["item"]) + repeats(moves, by: ["source", "target"], at: "context.moves")
                + moves.enumerated().compactMap { index, move in
                    guard let source = move["source"]?.stringValue, source == move["target"]?.stringValue else { return nil }
                    return contradiction(at: "context.moves[\(index)]", "The move stays in \(source).", "Name another domain, or remove the move.")
                }
        case "wardley-map":
            return map(rows) + joined(links, to: names(rows, "component"), what: "a part of the rows")
        case "venn-membership-regions", "venn-weighted-overlap":
            return regions(rows)
        case "tournament-bracket":
            return bracket(rows)
        default:
            return nil
        }
    }

    // MARK: Rows

    /// Links that name something unknown or appear twice.
    private static func joined(_ links: [JSONValue], to names: Set<String>, what: String) -> [SemanticDiagnostic] {
        repeats(links, by: ["source", "target", "label"], at: "context.links") + unknownEnds(of: links, at: "context.links", names: names, what: what)
    }

    /// A field that some rows have and others don't.
    private static func partly(_ rows: [JSONValue], _ field: String) -> [SemanticDiagnostic] {
        guard rows.contains(where: { $0[field] != nil }), let index = rows.firstIndex(where: { $0[field] == nil }) else { return [] }
        return [contradiction(at: "data[\(index)]", "Some rows have a \(field), but not this one.", "Give every row a \(field), or none.")]
    }

    // MARK: Time

    /// Days that don't exist, and tasks that end before they start.
    private static func days(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        rows.enumerated().flatMap { index, row -> [SemanticDiagnostic] in
            let days = ["start", "end"].compactMap { field in row[field]?.stringValue.map { (field, $0, CivilDay.ordinal($0)) } }
            let unknown = days.filter { $0.2 == nil }.map { field, text, _ in
                SemanticDiagnostic(kind: .invalidDate, severity: .violation, path: "data[\(index)].\(field)",
                                   message: "\(text) is not a day of the years 1600 to 9999.", suggestion: "Write a day of the calendar as YYYY-MM-DD.")
            }
            guard unknown.isEmpty, days.count == 2, let start = days[0].2, let end = days[1].2, end < start else { return unknown }
            return [contradiction(at: "data[\(index)].end", "The task ends on \(days[1].1), before it starts on \(days[0].1).", "Correct one of the two days.")]
        }
    }

    /// A period that is in two sections.
    private static func movedPeriods(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        zip(rows, rows.dropFirst()).enumerated().compactMap { index, pair in
            guard let period = pair.0["period"]?.stringValue, period == pair.1["period"]?.stringValue,
                  pair.0["section"]?.stringValue != pair.1["section"]?.stringValue, pair.0["section"] != nil, pair.1["section"] != nil else { return nil }
            return contradiction(at: "data[\(index + 1)].section", related: ["data[\(index)].section"], "\(period) is in two sections.",
                                 "Give the events of \(period) the same section.")
        }
    }

    private static func eras(_ rows: [JSONValue], periods: [String]?, links: [JSONValue]) -> [SemanticDiagnostic] {
        var order = periods ?? []
        if periods == nil {
            for name in rows.compactMap({ $0["period"]?.stringValue }) where !order.contains(name) { order.append(name) }
        }
        let place = Dictionary(rows.compactMap { row -> (String, Int)? in
            guard let event = row["event"]?.stringValue, let period = row["period"]?.stringValue, let index = order.firstIndex(of: period) else { return nil }
            return (event, index)
        }, uniquingKeysWith: { first, _ in first })
        return repeats(rows, by: ["event"]) + (periods.map { unlisted(rows, "period", in: $0, at: "context.periods") } ?? [])
            + joined(links, to: names(rows, "event"), what: "an event of the rows")
            + links.enumerated().compactMap { index, link in
                guard let source = link["source"]?.stringValue, let target = link["target"]?.stringValue,
                      let from = place[source], let to = place[target], to < from else { return nil }
                return contradiction(at: "context.links[\(index)]", "\(target) is earlier than \(source), so it can't follow from it.",
                                     "Turn the link around, or correct a period.")
            }
    }

    private static func traces(_ rows: [JSONValue], end: Double?) -> [SemanticDiagnostic] {
        let begin = rows.compactMap { $0["time"]?.numberValue }.min()
        var last: [String: (time: Double, index: Int)] = [:]
        var found: [SemanticDiagnostic] = []
        for (index, row) in rows.enumerated() {
            guard let signal = row["signal"]?.stringValue, let time = row["time"]?.numberValue else { continue }
            if let earlier = last[signal] {
                if time == earlier.time {
                    found.append(SemanticDiagnostic(kind: .duplicateKey, severity: .violation, path: "data[\(index)]", related: ["data[\(earlier.index)]"],
                                                    message: "\(signal) changes twice at the same time.", suggestion: "Keep one of the two."))
                } else if time < earlier.time {
                    found.append(contradiction(at: "data[\(index)].time", related: ["data[\(earlier.index)].time"],
                                               "\(signal) goes back in time.", "Put the changes of \(signal) in order."))
                }
            } else if let begin, time > begin {
                found.append(contradiction(at: "data[\(index)].time", "\(signal) has no state before this.", "Add its state at the start of the drawing."))
            }
            last[signal] = (time, index)
            if let end, time > end {
                found.append(contradiction(at: "data[\(index)].time", related: ["context.end"], "The change is after the end.", "Move the end, or remove the change."))
            }
        }
        return found
    }

    private static func commits(_ rows: [JSONValue], branches: [JSONValue]) -> [SemanticDiagnostic] {
        var found = repeats(rows, by: ["commit"]) + repeats(branches, by: ["branch"], at: "context.branches")
        let origin = Dictionary(branches.compactMap { entry in entry["branch"]?.stringValue.map { ($0, entry["from"]?.stringValue) } },
                                uniquingKeysWith: { first, _ in first })
        var known: Set<String> = []
        for (index, row) in rows.enumerated() {
            guard let branch = row["branch"]?.stringValue else { continue }
            if known.isEmpty {
                if origin.keys.contains(branch) {
                    found.append(contradiction(at: "context.branches", related: ["data[\(index)].branch"], "\(branch) has the first commit, so it leaves no other branch.",
                                               "Take \(branch) off the list."))
                }
            } else if !known.contains(branch) {
                switch origin[branch] {
                case nil:
                    found.append(SemanticDiagnostic(kind: .unknownReference, severity: .violation, path: "data[\(index)].branch", related: ["context.branches"],
                                                    message: "Nothing says where \(branch) begins.", suggestion: "Add \(branch) to context.branches with the branch it leaves."))
                case .some(let from?) where !known.contains(from):
                    found.append(contradiction(at: "data[\(index)].branch", related: ["context.branches"], "\(branch) leaves \(from), which has no commit yet.",
                                               "Add a commit on \(from) before it, or name another branch."))
                default:
                    break
                }
            }
            if let merged = row["merges"]?.stringValue, merged == branch || !known.contains(merged) {
                found.append(contradiction(at: "data[\(index)].merges", merged == branch ? "\(branch) merges itself." : "\(merged) has no commit yet.",
                                           "Name another branch with a commit before this one."))
            }
            known.insert(branch)
        }
        return found + branches.enumerated().compactMap { index, entry in
            guard let branch = entry["branch"]?.stringValue, !known.contains(branch) else { return nil }
            return SemanticDiagnostic(kind: .unknownReference, severity: .violation, path: "context.branches[\(index)].branch",
                                      message: "\(branch) has no commit.", suggestion: "Correct the name, or add a commit on \(branch).")
        }
    }

    // MARK: Systems

    private static func placements(_ rows: [JSONValue], links: [JSONValue]) -> [SemanticDiagnostic] {
        let parts = rows.filter { $0["kind"]?.stringValue != "node" }
        let inside = names(parts, "node")
        return repeats(rows, by: ["node"]) + parents(rows)
            + rows.enumerated().compactMap { index, row in
                if let parent = row["parent"]?.stringValue {
                    return inside.contains(parent) ? contradiction(at: "data[\(index)].parent", "\(parent) is a part of the system, so it carries nothing.",
                                                                   "Name the node both run on.") : nil
                }
                return row["kind"]?.stringValue == "node" ? nil
                    : contradiction(at: "data[\(index)]", "This part runs on no node.", "Name the node it runs on as its parent.")
            }
            + joined(links, to: inside, what: "a part of the system")
    }

    private static let kindsOfLayer: [String: Set<String>] = [
        "motivation": ["stakeholder", "goal", "requirement"],
        "business": ["actor", "role", "process", "service", "object"],
        "application": ["component", "service", "data-object"],
        "technology": ["node", "device", "service", "artifact"],
    ]

    private static func layers(_ rows: [JSONValue], elements: [JSONValue]) -> [SemanticDiagnostic] {
        repeats(rows, by: ["source", "target", "label"]) + declared(elements, as: "element", at: "context.elements", rows)
            + elements.enumerated().compactMap { index, element in
                guard let layer = element["layer"]?.stringValue, let kind = element["kind"]?.stringValue,
                      let kinds = kindsOfLayer[layer], !kinds.contains(kind) else { return nil }
                return contradiction(at: "context.elements[\(index)].kind", "The layer \(layer) has no \(kind).",
                                     "Use one of \(kinds.sorted().joined(separator: ", ")), or another layer.")
            }
    }

    private static func grid(_ rows: [JSONValue], columns: Double?) -> [SemanticDiagnostic] {
        guard let columns = columns.flatMap(Int.init(exactly:)), columns > 0 else { return [] }
        var place = 0
        return rows.enumerated().compactMap { index, row in
            let span = row["span"]?.numberValue.flatMap(Int.init(exactly:)) ?? 1
            place += row["gap"]?.numberValue.flatMap(Int.init(exactly:)) ?? 0
            defer { place += span }
            guard place % columns + span > columns else { return nil }
            return contradiction(at: "data[\(index)]", related: ["context.columns"],
                                 "The block is \(span) columns wide, but only \(columns - place % columns) are left in its row.",
                                 "Make it narrower, or add a gap before it.")
        }
    }

    private static func concepts(_ rows: [JSONValue], relationships: [JSONValue], weak: [JSONValue]) -> [SemanticDiagnostic] {
        let entities = names(relationships, "source").union(names(relationships, "target"))
        let joins = names(relationships, "relationship")
        return repeats(rows, by: ["owner", "attribute"]) + repeats(relationships, by: ["relationship"], at: "context.relationships")
            + relationships.enumerated().compactMap { index, entry in
                guard let name = entry["relationship"]?.stringValue, entities.contains(name) else { return nil }
                return contradiction(at: "context.relationships[\(index)].relationship", "\(name) is also an entity.", "Give the relationship another name.")
            }
            + rows.enumerated().compactMap { index, row in
                guard let owner = row["owner"]?.stringValue, !entities.contains(owner), !joins.contains(owner) else { return nil }
                return SemanticDiagnostic(kind: .unknownReference, severity: .violation, path: "data[\(index)].owner", related: ["context.relationships"],
                                          message: "\(owner) is in no relationship.", suggestion: "Correct the name, or add a relationship of \(owner).")
            }
            + weak.enumerated().compactMap { index, name in
                guard let name = name.stringValue, !entities.contains(name) else { return nil }
                return SemanticDiagnostic(kind: .unknownReference, severity: .violation, path: "context.weak[\(index)]", related: ["context.relationships"],
                                          message: "\(name) is not an entity of the relationships.", suggestion: "Correct the name, or take it off the list.")
            }
    }

    // MARK: Records

    private static func wires(_ rows: [JSONValue], links: [JSONValue]) -> [SemanticDiagnostic] {
        var sides: [[String]: String?] = [:]
        for row in rows {
            guard let node = row["node"]?.stringValue, let port = row["port"]?.stringValue else { continue }
            sides[[node, port]] = row["side"]?.stringValue
        }
        var found = repeats(rows, by: ["node", "port"])
            + repeats(links, by: ["source", "sourcePort", "target", "targetPort"], at: "context.links")
        for (index, link) in links.enumerated() {
            for (end, wrong) in [("source", "in"), ("target", "out")] {
                guard let node = link[end]?.stringValue, let port = link[end + "Port"]?.stringValue else { continue }
                let path = "context.links[\(index)].\(end)Port"
                guard let side = sides[[node, port]] else {
                    found.append(SemanticDiagnostic(kind: .unknownReference, severity: .violation, path: path,
                                                    message: "\(node) has no port \(port).", suggestion: "Correct the name, or add a row for the port."))
                    continue
                }
                if side == wrong {
                    found.append(contradiction(at: path, "The port \(port) of \(node) is for \(wrong == "in" ? "input" : "output") only.",
                                               "Turn the link around, or change the side of the port."))
                }
            }
        }
        return found
    }

    private static func pointers(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        let records = names(rows, "node")
        return repeats(rows, by: ["node", "field"]) + rows.enumerated().compactMap { index, row in
            guard let target = row["target"]?.stringValue else { return nil }
            if row["value"] != nil {
                return contradiction(at: "data[\(index)]", "The field has a value and points to \(target).", "Keep one of the two.")
            }
            return records.contains(target) ? nil : SemanticDiagnostic(
                kind: .unknownReference, severity: .violation, path: "data[\(index)].target",
                message: "\(target) is not a record of the rows.", suggestion: "Correct the name, or add a field of \(target).")
        }
    }

    // MARK: Judgements

    private static func map(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        repeats(rows, by: ["component"])
            + (rows.contains { $0["kind"]?.stringValue == "anchor" } ? [] : [
                contradiction(at: "data", "The map has no anchor.", "Mark the user or need it starts from as an anchor."),
            ])
            + rows.enumerated().compactMap { index, row in
                guard let now = row["evolution"]?.numberValue, let later = row["evolvesTo"]?.numberValue, later <= now else { return nil }
                return contradiction(at: "data[\(index)].evolvesTo", "The part would not become more mature.", "Name a value above \(now).")
            }
    }

    private static func regions(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        let regions = rows.map { Set(($0["sets"]?.arrayValue ?? []).compactMap(\.stringValue)) }
        let singles = regions.filter { $0.count == 1 }.reduce(into: Set<String>()) { $0.formUnion($1) }
        var sizes: [Set<String>: (size: Double, index: Int)] = [:]
        var found: [SemanticDiagnostic] = []
        for (index, sets) in regions.enumerated() {
            let title = sets.sorted().joined(separator: ", ")
            if let earlier = sizes[sets] {
                found.append(SemanticDiagnostic(kind: .duplicateKey, severity: .violation, path: "data[\(index)]", related: ["data[\(earlier.index)]"],
                                                message: "The region of \(title) appears twice.", suggestion: "Keep one of the two."))
            } else if let size = rows[index]["size"]?.numberValue {
                sizes[sets] = (size, index)
            }
            for name in sets.sorted() where !singles.contains(name) {
                found.append(SemanticDiagnostic(kind: .unknownReference, severity: .violation, path: "data[\(index)].sets",
                                                message: "\(name) has no row of its own.", suggestion: "Correct the name, or add a row for the set \(name)."))
            }
        }
        if !(2...3).contains(singles.count) {
            found.append(contradiction(at: "data", "The diagram has \(singles.count) sets.", "Name two or three sets."))
        }
        // What holds a region: the same sets but one.
        for (index, sets) in regions.enumerated() where sets.count > 1 && sets.isSubset(of: singles) {
            guard let size = rows[index]["size"]?.numberValue else { continue }
            for name in sets.sorted() {
                let outer = sets.subtracting([name])
                let title = outer.sorted().joined(separator: " and ")
                guard let holder = sizes[outer] else {
                    found.append(contradiction(at: "data[\(index)]", "Three sets overlap, but \(title) don't.", "Add a row for what \(title) share."))
                    continue
                }
                if size > holder.size {
                    found.append(contradiction(at: "data[\(index)].size", related: ["data[\(holder.index)].size"],
                                               "The overlap is larger than \(title).", "Correct one of the sizes; an overlap counts for each of its sets."))
                }
            }
        }
        return found
    }

    private static func bracket(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        // A match stands below the one its winner plays in.
        let nodes: [JSONValue] = rows.map { row in
            var node: [String: JSONValue] = [:]
            node["node"] = row["match"]
            node["parent"] = row["next"]
            return .object(node)
        }
        var found = repeats(rows, by: ["match"])
        let finals = rows.indices.filter { rows[$0]["next"] == nil }
        if finals.count != 1 {
            found.append(contradiction(at: "data", related: finals.map { "data[\($0)]" },
                                       finals.isEmpty ? "Every match has a next one, so there is no final." : "\(finals.count) matches have no next one.",
                                       "Leave next out for the final only."))
        }
        found += parents(nodes).map { finding in
            SemanticDiagnostic(kind: finding.kind, severity: finding.severity, path: finding.path.replacing(".parent", with: ".next"), related: finding.related,
                               message: finding.kind == .cycle ? "The match follows itself." : finding.message, suggestion: "Name the match its winner plays in.")
        }
        let earlier = Dictionary(grouping: rows.indices.filter { rows[$0]["next"]?.stringValue != nil }, by: { rows[$0]["next"]!.stringValue! })
        for (index, row) in rows.enumerated() {
            let sides = ["first", "second"].compactMap { side in row[side]?.stringValue.map { (side, $0) } }
            if let winner = row["winner"]?.stringValue, !sides.contains(where: { $0.1 == winner }) {
                found.append(contradiction(at: "data[\(index)].winner", "\(winner) did not play in this match.", "Name one of the two sides."))
            }
            guard let before = row["match"]?.stringValue.flatMap({ earlier[$0] }) else { continue }
            if before.count > 2 {
                found.append(contradiction(at: "data[\(before[2])].next", "More than two winners play in one match.", "Name another match."))
            }
            let winners = before.compactMap { rows[$0]["winner"]?.stringValue }
            guard before.count == 2, winners.count == 2 else { continue }
            for (side, name) in sides where !winners.contains(name) {
                found.append(contradiction(at: "data[\(index)].\(side)", related: before.map { "data[\($0)].winner" },
                                           "\(name) won neither of the matches before.", "Name one of their winners."))
            }
        }
        return found
    }
}

private extension JSONValue {
    /// A step of an agent as a step of a flow: its input is the start.
    var asFlowStep: JSONValue {
        guard var step = objectValue, let kind = step["kind"]?.stringValue else { return self }
        step["kind"] = .string(kind == "input" ? "start" : kind)
        return .object(step)
    }
}
