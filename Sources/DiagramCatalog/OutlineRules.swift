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
        case "statement-matrix":
            return groupCount(rows, "thing", 1...7) + groupCount(rows, "aspect", 1...16) + listed(rows, "thing", context, "thingOrder")
                + listed(rows, "aspect", context, "aspectOrder") + highlighted(context, among: names(rows, "thing"), "a thing of the rows")
        case "shifts":
            return bothNames(context)
        case "lane-roadmap":
            return groupCount(rows, "lane", 1...10) + listed(rows, "lane", context, "laneOrder") + spans(rows, context)
        case "portfolio-map":
            return repeats(rows, by: ["thing"]) + sizes(rows, context) + repeatedZones(context)
                + highlighted(context, among: Set(context?["zoneNames"]?.arrayValue?.compactMap(\.stringValue) ?? []), "one of zoneNames")
        case "linked-statements":
            return rows.first?["link"] == nil ? [] : [
                contradiction(at: "data[0].link", "The first statement follows from nothing.", "Leave its link out, or add the statement before it.")]
        case "reasons-and-conclusion":
            return repeats(rows, by: ["reason"])
        case "choice-grid":
            return groupCount(rows, "question", 1...16) + optionCount(rows) + listed(rows, "question", context, "questionOrder")
        case "driver-tree":
            return repeats(rows, by: ["driver"]) + parents(rows, of: "driver") + combined(rows)
        case "question-tree":
            return repeats(rows, by: ["question"]) + parents(rows, of: "question")
        case "steps-and-support":
            return repeats(rows, by: ["title"]) + processParts(rows)
        case "nested-blocks":
            return forest(rows)
        case "organization-chart":
            return forest(rows) + assistants(rows) + levelNames(rows, context)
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

    private static func highlighted(_ context: JSONValue?, among names: Set<String>, _ what: String) -> [SemanticDiagnostic] {
        guard let name = context?["highlight"]?.stringValue, !names.contains(name) else { return [] }
        return [chartFinding(.unknownReference, "context.highlight", "\(name) is not \(what).", "Correct the name, or leave highlight out.")]
    }

    /// Four fields of one map, so each has a name of its own. The highlight names one of them.
    private static func repeatedZones(_ context: JSONValue?) -> [SemanticDiagnostic] {
        let zones = context?["zoneNames"]?.arrayValue?.map(\.stringValue) ?? []
        return zones.enumerated().compactMap { index, name in
            guard let name, let earlier = zones.firstIndex(of: name), earlier < index else { return nil }
            return chartFinding(.duplicateKey, "context.zoneNames[\(index)]", related: ["context.zoneNames[\(earlier)]"],
                                "Two zones are named \(name).", "Give each zone its own name.")
        }
    }

    /// One name alone would leave the other side to a guess.
    private static func bothNames(_ context: JSONValue?) -> [SemanticDiagnostic] {
        guard (context?["beforeName"] == nil) != (context?["afterName"] == nil) else { return [] }
        let missing = context?["beforeName"] == nil ? "beforeName" : "afterName"
        return [contradiction(at: "context", "\(missing) is missing, and the other name stands alone.", "Add \(missing), or leave both out.")]
    }

    /// Plans lie in the declared periods and don't end before they start. A milestone is a moment.
    private static func spans(_ rows: [JSONValue], _ context: JSONValue?) -> [SemanticDiagnostic] {
        let order = context?["periodOrder"]?.arrayValue?.compactMap(\.stringValue) ?? []
        let periods = "context.periodOrder"
        return unlisted(rows, "start", in: order, at: periods) + unlisted(rows, "end", in: order, at: periods) + rows.enumerated().compactMap { index, row in
            guard let end = row["end"]?.stringValue else { return nil }
            if row["milestone"]?.boolValue == true {
                return contradiction(at: "data[\(index)].end", "A milestone has no end.", "Leave the end out, or make it a plan.")
            }
            guard let from = row["start"]?.stringValue.flatMap({ order.firstIndex(of: $0) }), let to = order.firstIndex(of: end), to < from else { return nil }
            return chartFinding(.outOfOrder, "data[\(index)].end", related: [periods], "The plan ends before it starts.", "Correct start or end.")
        }
    }

    /// Areas are compared, so all have one, and sizeName says what they show.
    private static func sizes(_ rows: [JSONValue], _ context: JSONValue?) -> [SemanticDiagnostic] {
        let without = rows.indices.filter { rows[$0]["size"] == nil }
        guard without.count < rows.count else {
            return context?["sizeName"] == nil ? [] : [contradiction(at: "context.sizeName", "No row has a size.", "Add the sizes, or leave sizeName out.")]
        }
        let name = context?["sizeName"] != nil ? [] : [contradiction(at: "context", "Nothing says what the size shows.", "Add sizeName, such as cost in euros.")]
        return name + without.map { contradiction(at: "data[\($0)]", "The row has no size, but others have one.", "Add its size, or leave the size out everywhere.") }
    }

    /// A question with one option isn't a choice.
    private static func optionCount(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        named(rows, by: "question").compactMap { question in
            guard !(2...6).contains(question.rows.count) else { return nil }
            return contradiction(at: "data[\(question.rows[0].index)].question", related: question.rows.dropFirst().map { "data[\($0.index)]" },
                                 "\(question.name) has \(question.rows.count) \(question.rows.count == 1 ? "option" : "options"). It needs 2 to 6.",
                                 question.rows.count == 1 ? "Add what else is possible." : "Join some of them, or split the question.")
        }
    }

    /// The parts of a driver are combined, so there are at least two, and a quotient has exactly two.
    private static func combined(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        rows.enumerated().compactMap { index, row in
            guard let combine = row["combine"]?.stringValue, let driver = row["driver"]?.stringValue else { return nil }
            let count = rows.count { $0["parent"]?.stringValue == driver }
            guard count < 2 || combine == "divide" && count != 2 else { return nil }
            return contradiction(at: "data[\(index)].combine", "\(driver) has \(count) \(count == 1 ? "driver" : "drivers") below it. To \(combine) needs \(combine == "divide" ? "exactly 2" : "at least 2").",
                                 "Add the missing driver, or leave combine out.")
        }
    }

    /// Two to seven steps, and one to six things that carry them.
    private static func processParts(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        [("step", 2...7), ("support", 1...6)].compactMap { part, allowed in
            let count = rows.count { $0["part"]?.stringValue == part }
            guard !allowed.contains(count) else { return nil }
            return contradiction(at: "data", "The rows have the part \(part) \(count) times. The graphic needs \(allowed.lowerBound) to \(allowed.upperBound).",
                                 count < allowed.lowerBound ? "Add a row with the part \(part)." : "Join some of them.")
        }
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
}
