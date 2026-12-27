// SPDX-License-Identifier: Apache-2.0

/// The rules of graphics that show points in words by how they belong together.
extension SemanticRules {
    /// The findings for a type of this group, or nil for any other specimen.
    static func outlineFindings(_ id: String, rows: [JSONValue], context: JSONValue?) -> [SemanticDiagnostic]? {
        switch id {
        case "level-pyramid":
            return repeats(rows, by: ["level"]) + listed(rows, "level", context, "levelOrder")
        case "core-rings":
            return repeats(rows, by: ["ring"]) + listed(rows, "ring", context, "ringOrder")
        case "described-cycle":
            return repeats(rows, by: ["step"]) + listed(rows, "step", context, "stepOrder")
        case "described-milestones":
            return repeats(rows, by: ["event"]) + listed(rows, "event", context, "eventOrder")
        case "four-fields":
            return groupCount(rows, "field", 4...4) + listed(rows, "field", context, "fieldOrder")
        case "pros-and-cons":
            return groupCount(rows, "side", 2...2) + listed(rows, "side", context, "sideOrder")
        case "grouped-points":
            return groupCount(rows, "group", 2...8) + listed(rows, "group", context, "groupOrder")
        case "hub-and-spokes":
            return repeats(rows, by: ["point"])
        case "people-cards":
            return repeats(rows, by: ["person"])
        case "quotes":
            return []
        case "nested-blocks":
            return forest(rows)
        case "organization-chart":
            return forest(rows) + assistants(rows) + levelNames(rows, context)
        case "statement-matrix":
            return groupCount(rows, "thing", 1...7) + groupCount(rows, "aspect", 1...16)
                + listed(rows, "thing", context, "thingOrder") + listed(rows, "aspect", context, "aspectOrder")
                + named(context, "highlight", in: names(rows, "thing"), "a thing of the rows")
        case "shifts":
            return bothNames(context)
        case "lane-roadmap":
            return groupCount(rows, "lane", 1...10) + listed(rows, "lane", context, "laneOrder") + periods(rows, context)
        case "portfolio-map":
            return repeats(rows, by: ["thing"]) + sizes(rows, context) + zones(context)
        case "linked-statements":
            return rows.first?["link"] == nil ? [] : [
                contradiction(at: "data[0].link", "The first statement has nothing before it.", "Remove the link, or add the statement it refers to.")]
        case "reasons-and-conclusion":
            return repeats(rows, by: ["reason"])
        case "choice-grid":
            return groupCount(rows, "question", 1...16) + listed(rows, "question", context, "questionOrder") + options(rows)
        case "driver-tree":
            return repeats(rows, by: ["driver"]) + parents(rows, of: "driver") + combinations(rows)
        case "question-tree":
            return repeats(rows, by: ["question"]) + parents(rows, of: "question")
        case "steps-and-support":
            return repeats(rows, by: ["title"]) + partCount(rows, "step", 2...7) + partCount(rows, "support", 1...6)
        default:
            return nil
        }
    }

    /// A declared order names exactly what the rows name.
    private static func listed(_ rows: [JSONValue], _ field: String, _ context: JSONValue?, _ key: String) -> [SemanticDiagnostic] {
        guard let order = context?[key]?.arrayValue?.compactMap(\.stringValue) else { return [] }
        let present = names(rows, field)
        return unlisted(rows, field, in: order, at: "context.\(key)")
            + order.filter { !present.contains($0) }.map { unused($0, in: "context.\(key)") }
    }

    /// The rows name as many groups as the graphic has places for.
    private static func groupCount(_ rows: [JSONValue], _ field: String, _ allowed: ClosedRange<Int>) -> [SemanticDiagnostic] {
        let count = names(rows, field).count
        guard !allowed.contains(count) else { return [] }
        let expected = allowed.count == 1 ? "exactly \(allowed.lowerBound)" : "\(allowed.lowerBound) to \(allowed.upperBound)"
        return [contradiction(at: "data", "The rows name \(count) different values of \(field). The graphic needs \(expected).",
                              count < allowed.lowerBound ? "Add rows with another \(field)." : "Join some of them, or choose another type.")]
    }

    /// One root or several, and everything else below them.
    private static func forest(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        let root = rows.contains { $0["parent"] == nil } ? [] : [
            contradiction(at: "data", "Every row has a parent, so nothing is at the top.", "Leave the parent out for what is at the top.")]
        return repeats(rows, by: ["node"]) + root + parents(rows)
    }

    /// An assistant stands beside a line, so it needs one, and none starts from it.
    private static func assistants(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        var assisting: [String: Int] = [:]
        for (index, row) in rows.enumerated() where row["assistant"]?.boolValue == true {
            if let node = row["node"]?.stringValue { assisting[node] = assisting[node] ?? index }
        }
        return rows.enumerated().compactMap { index, row in
            if row["parent"] == nil, row["assistant"]?.boolValue == true {
                return contradiction(at: "data[\(index)].assistant", "The assistant has no parent.",
                                     "Name the position that it assists as the parent, or leave assistant out.")
            }
            guard let parent = row["parent"]?.stringValue, let above = assisting[parent] else { return nil }
            return contradiction(at: "data[\(index)].parent", related: ["data[\(above)].assistant"], "\(parent) is an assistant, and nobody reports to one.",
                                 "Name the position above \(parent), or leave assistant out there.")
        }
    }

    /// One name for each level. An assistant belongs to no level.
    private static func levelNames(_ rows: [JSONValue], _ context: JSONValue?) -> [SemanticDiagnostic] {
        guard let count = context?["levelNames"]?.arrayValue?.count else { return [] }
        let staff = rows.filter { $0["assistant"]?.boolValue != true }
        var level = names(staff.filter { $0["parent"] == nil }, "node"), below = staff.filter { $0["parent"] != nil }, depth = 0
        while !level.isEmpty {
            depth += 1
            let next = below.filter { row in row["parent"]?.stringValue.map(level.contains) ?? false }
            below.removeAll { row in row["parent"]?.stringValue.map(level.contains) ?? false }
            level = names(next, "node")
        }
        // Without a root, or with a circle, the other findings come first.
        guard depth > 0, below.isEmpty, depth != count else { return [] }
        return [contradiction(at: "context.levelNames", "There are \(count) names for \(depth) levels.", "Give each level one name, from top to bottom.")]
    }

    /// A name in the context is one of those that the rows or the context have.
    static func named(_ context: JSONValue?, _ key: String, in known: Set<String>, _ what: String) -> [SemanticDiagnostic] {
        guard let name = context?[key]?.stringValue, !known.contains(name) else { return [] }
        return [SemanticDiagnostic(kind: .unknownReference, severity: .violation, path: "context.\(key)", message: "\(name) is not \(what).",
                                   suggestion: "Choose one of \(known.sorted().joined(separator: ", ")), or remove \(key).")]
    }

    private static func bothNames(_ context: JSONValue?) -> [SemanticDiagnostic] {
        let missing = ["beforeName", "afterName"].filter { context?[$0] == nil }
        return missing.count == 1 ? [contradiction(at: "context", "Only one of the two states has a name.", "Add \(missing[0]), or remove the other name.")] : []
    }

    /// Plans go forward through the listed periods, and an event has only one.
    private static func periods(_ rows: [JSONValue], _ context: JSONValue?) -> [SemanticDiagnostic] {
        let order = context?["periodOrder"]?.arrayValue?.compactMap(\.stringValue) ?? []
        return unlisted(rows, "start", in: order, at: "context.periodOrder") + unlisted(rows, "end", in: order, at: "context.periodOrder")
            + rows.enumerated().compactMap { index, row in
                guard let end = row["end"]?.stringValue else { return nil }
                if row["milestone"]?.boolValue == true {
                    return contradiction(at: "data[\(index)].end", related: ["data[\(index)].milestone"], "An event has no end.", "Remove the end, or leave milestone out.")
                }
                guard let from = row["start"]?.stringValue.flatMap(order.firstIndex), let to = order.firstIndex(of: end), to < from else { return nil }
                return contradiction(at: "data[\(index)].end", related: ["data[\(index)].start"], "The plan ends before it starts.", "Exchange start and end.")
            }
    }

    /// Areas compare all things, and need a name.
    private static func sizes(_ rows: [JSONValue], _ context: JSONValue?) -> [SemanticDiagnostic] {
        let missing = rows.indices.filter { rows[$0]["size"] == nil }
        if missing.count == rows.count {
            return context?["sizeName"] == nil ? [] : [contradiction(at: "context.sizeName", "No row has a size.", "Add the sizes, or remove sizeName.")]
        }
        return missing.map { contradiction(at: "data[\($0)]", "The row has no size, though others have one.", "Add its size, or remove all of them.") }
            + (context?["sizeName"] == nil ? [contradiction(at: "context", "Nothing says what the size is.", "Add sizeName with the unit.")] : [])
    }

    private static func zones(_ context: JSONValue?) -> [SemanticDiagnostic] {
        let names = context?["zoneNames"]?.arrayValue?.compactMap(\.stringValue) ?? []
        let same = Set(names).count == names.count ? [] : [
            contradiction(at: "context.zoneNames", "Two fields have the same name.", "Give each field its own name.")]
        return same + named(context, "highlight", in: Set(names), "one of zoneNames")
    }

    private static func options(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        let questions = Dictionary(grouping: rows.indices) { rows[$0]["question"]?.stringValue ?? "" }
        return questions.values.filter { !(2...6).contains($0.count) }.sorted { $0[0] < $1[0] }.map { own in
            contradiction(at: "data[\(own[0])].question", "The question has \(own.count == 1 ? "one option" : "\(own.count) options"). It needs 2 to 6.",
                          own.count == 1 ? "Add another option." : "Leave some options out, or split the question.")
        }
    }

    /// A sign stands between at least two drivers.
    private static func combinations(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        rows.enumerated().compactMap { index, row in
            guard let sign = row["combine"]?.stringValue, let driver = row["driver"]?.stringValue else { return nil }
            let below = rows.filter { $0["parent"]?.stringValue == driver }.count
            guard below < 2 || (sign == "divide" && below != 2) else { return nil }
            return contradiction(at: "data[\(index)].combine", "\(driver) has \(below) drivers below it. To \(sign), it needs \(sign == "divide" ? "exactly" : "at least") two.",
                                 "Add the missing drivers, or remove combine.")
        }
    }

    private static func partCount(_ rows: [JSONValue], _ part: String, _ allowed: ClosedRange<Int>) -> [SemanticDiagnostic] {
        let count = rows.filter { $0["part"]?.stringValue == part }.count
        return allowed.contains(count) ? [] : [
            contradiction(at: "data", "\(count) rows have the part \(part). The graphic needs \(allowed.lowerBound) to \(allowed.upperBound).",
                          count < allowed.lowerBound ? "Add rows with the part \(part)." : "Join some of them.")]
    }
}
