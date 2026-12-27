// SPDX-License-Identifier: Apache-2.0

/// The rules of the charts that compare named things: bars, dots, parts of a
/// whole, and tables.
extension SemanticRules {
    /// The findings for a type of this group, or nil for any other specimen.
    static func comparisonFindings(_ id: String, rows: [JSONValue], context: JSONValue?, parameters: JSONValue?,
                                   qualifications: DataQualifications) -> [SemanticDiagnostic]? {
        switch id {
        case "category-change-arrow", "lollipop-comparison":
            return once(rows, by: ["category"])
        case "category-dot", "diverging-bar", "horizontal-ranked-bar", "vertical-category-column":
            return once(rows, by: ["category"]) + covers(rows, "category", context, "categoryOrder")
        case "pareto-column":
            return once(rows, by: ["category"]) + positive(rows, ["value"]) + rest(rows, context: context)
        case "ordinal-period-column":
            return once(rows, by: ["period"]) + covers(rows, "period", context, "periodOrder")
        case "diverging-value-stripes":
            return once(rows, by: ["period"])
        case "target-bullet":
            return once(rows, by: ["category"]) + capacities(rows)
        case "count-proportion-unit-strip":
            return once(rows, by: ["group"]) + ascending(rows, ["positive", "total"])
        case "category-range-comparison":
            return once(rows, by: ["category", "measure"]) + measures(rows)
        case "overlapping-category-bars":
            return once(rows, by: ["category", "group"])
        case "population-pyramid":
            return once(rows, by: ["stratum", "side"]) + complete(rows, "stratum", "side", seconds: ["left", "right"]) + cohorts(context)
        case "slope-comparison":
            return once(rows, by: ["entity", "stage"]) + slopes(rows, context: context)
        case "diverging-stacked-bar", "horizontal-stacked-composition":
            return additivity(qualifications, "a stacked bar") + once(rows, by: ["category", "component"])
        case "horizontal-stacked-proportion":
            return additivity(qualifications, "a stacked bar") + once(rows, by: ["category", "component"]) + wholes(rows, "value", of: "category")
        case "stacked-proportion-column":
            return checkGrid(KeyedGrid(nonnegative: true, additive: true), data: .array(rows), context: context, qualifications: qualifications)
                + wholes(rows, "value", of: "category")
        case "radial-part-to-whole":
            return additivity(qualifications, "a ring of parts") + once(rows, by: ["category"]) + wholes(rows, "value", parts: 2)
        case "concentric-ring-composition":
            return additivity(qualifications, "a ring of parts") + once(rows, by: ["ring", "category"]) + covers(rows, "ring", context, "ringOrder")
                + complete(rows, "ring", "category") + wholes(rows, "value", of: "ring", parts: 2)
        case "marimekko":
            return once(rows, by: ["group", "component"]) + wholes(rows, "value", of: "group")
        case "waffle-composition":
            return once(rows, by: ["component"]) + positive(rows, ["value"])
        // Equal observations are data.
        case "stacked-observation-dots":
            return []
        case "categorical-heatmap", "ordinal-bubble-matrix":
            return once(rows, by: ["row", "column"])
        case "temporal-heatmap":
            return once(rows, by: ["period", "slot"])
        case "correlation-matrix":
            return once(rows, by: ["row", "column"]) + correlations(rows)
        case "parallel-coordinate-profile":
            return profiles(rows, of: "entity", context: context, least: 1)
        case "radar-profile":
            return profiles(rows, of: "series", context: context, least: 3)
        case "radial-rose-area":
            return once(rows, by: ["category"]) + sectors(rows, context: context) + positive(rows, ["value"])
        case "ternary-composition":
            return once(rows, by: ["id"]) + mixtures(rows)
        case "semicircular-seat-map":
            return once(rows, by: ["group"]) + seats(rows)
        default:
            return nil
        }
    }

    // MARK: Bars

    /// The category that gathers the rest is one of the rows.
    private static func rest(_ rows: [JSONValue], context: JSONValue?) -> [SemanticDiagnostic] {
        guard let name = context?["restCategory"]?.stringValue, !rows.isEmpty, !rows.contains(where: { $0["category"]?.stringValue == name }) else { return [] }
        return [chartFinding(.unknownReference, "context.restCategory", related: ["data"], "\(name) is named as the rest but has no row.", "Add its row, or leave restCategory out.")]
    }

    private static func capacities(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        rows.enumerated().flatMap { index, row -> [SemanticDiagnostic] in
            guard let capacity = row["capacity"]?.numberValue else { return [] }
            guard capacity > 0 else {
                return [chartFinding(.contradiction, "data[\(index)].capacity", "The capacity is 0, so nothing can be measured against it.", "Give a capacity above zero, or leave the row out.")]
            }
            return ["actual", "target"].compactMap { field in
                guard let value = row[field]?.numberValue, value > capacity else { return nil }
                return chartFinding(.exceedsWhole, "data[\(index)].\(field)", related: ["data[\(index)].capacity"],
                                    "\(field) is \(format(value)), above the capacity \(format(capacity)).", "Correct one of the two, or raise the capacity.")
            }
        }
    }

    private static func measures(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        named(rows, by: "category").compactMap { group in
            guard Set(group.rows.compactMap { $0.row["measure"]?.stringValue }).count < 2 else { return nil }
            return chartFinding(.contradiction, "data[\(group.rows[0].index)].measure", "\(group.name) has one measure; a range needs at least two.", "Add another measure, or leave \(group.name) out.")
        }
    }

    private static func cohorts(_ context: JSONValue?) -> [SemanticDiagnostic] {
        guard let left = context?["leftCohort"]?.stringValue, context?["rightCohort"]?.stringValue == left else { return [] }
        return [chartFinding(.contradiction, "context.rightCohort", related: ["context.leftCohort"], "Both sides are called \(left).", "Name the group on each side.")]
    }

    private static func slopes(_ rows: [JSONValue], context: JSONValue?) -> [SemanticDiagnostic] {
        guard let stages = declaredOrder(context, "stageOrder") else { return [] }
        guard stages.count == 2 else {
            return [chartFinding(.contradiction, "context.stageOrder", "context.stageOrder names \(stages.count) stage\(stages.count == 1 ? "" : "s"); a slope has a start and an end.",
                                 "Name exactly two, such as before,after.")]
        }
        let found = covers(rows, "stage", context, "stageOrder")
        return found.isEmpty ? complete(rows, "entity", "stage", seconds: stages) : found
    }

    // MARK: Units

    private static func seats(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        let total = rows.reduce(0) { $0 + ($1["seats"]?.numberValue ?? 0) }
        if total > 2000 {
            return [chartFinding(.outsideDomain, "data", "The groups have \(format(total)) seats together; at most 2000 are drawn.", "Compare the groups in bars.")]
        }
        return positive(rows, ["seats"])
    }

    // MARK: Matrices and profiles

    private static func correlations(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        var cells: [[String]: (index: Int, value: Double)] = [:]
        var found: [SemanticDiagnostic] = []
        let lines = names(rows, "row"), columns = names(rows, "column")
        var told: Set<String> = []
        for (index, row) in rows.enumerated() {
            guard let line = row["row"]?.stringValue, let column = row["column"]?.stringValue, let value = row["correlation"]?.numberValue else { continue }
            if cells[[line, column]] == nil { cells[[line, column]] = (index, value) }
            for (name, other, field) in [(line, columns, "row"), (column, lines, "column")] where !other.contains(name) && told.insert(name).inserted {
                found.append(chartFinding(.unknownReference, "data[\(index)].\(field)", "\(name) is a \(field), but not a \(field == "row" ? "column" : "row").", "Give rows and columns the same variables."))
            }
        }
        guard found.isEmpty else { return found }
        for (index, row) in rows.enumerated() {
            guard let line = row["row"]?.stringValue, let column = row["column"]?.stringValue, let cell = cells[[line, column]], cell.index == index else { continue }
            let path = "data[\(index)].correlation"
            if line == column {
                if !near(cell.value, 1) {
                    found.append(chartFinding(.contradiction, path, "\(line) correlates with itself at \(format(cell.value)).", "Give 1; leave the variable out if it never varies."))
                }
            } else if let mirror = cells[[column, line]] {
                if mirror.index < index, !near(mirror.value, cell.value) {
                    found.append(chartFinding(.contradiction, path, related: ["data[\(mirror.index)].correlation"],
                                              "\(line) and \(column) correlate at \(format(cell.value)) here and at \(format(mirror.value)) the other way round.", "Give both cells the same value."))
                }
            } else {
                found.append(chartFinding(.missingPair, "data", related: ["data[\(index)]"], "\(line) / \(column) has a row, \(column) / \(line) has none.", "Add it with the same value."))
            }
        }
        return found
    }

    private static func profiles(_ rows: [JSONValue], of entity: String, context: JSONValue?, least: Int) -> [SemanticDiagnostic] {
        var found = once(rows, by: [entity, "axis"])
        guard let axes = declaredOrder(context, "axisOrder") else { return found }
        found += ambiguous(axes, "axisOrder")
        if axes.count < least {
            found.append(chartFinding(.contradiction, "context.axisOrder", "A radar has at least \(least) axes, not \(axes.count).", "Add axes, or compare the values in bars."))
        }
        let outside = unlisted(rows, "axis", in: axes, at: "context.axisOrder")
        return found + (outside.isEmpty ? complete(rows, entity, "axis", seconds: axes) : outside)
    }

    /// The rows stand in the declared order, which names each of them.
    private static func sectors(_ rows: [JSONValue], context: JSONValue?) -> [SemanticDiagnostic] {
        var found: [SemanticDiagnostic] = []
        if rows.count < 3 {
            found.append(chartFinding(.contradiction, "data", "A rose has at least three categories, not \(rows.count).", "Add categories, or compare the values in bars."))
        }
        guard let order = declaredOrder(context, "sectorOrder") else { return found }
        found += covers(rows, "category", context, "sectorOrder")
        guard found.isEmpty, order.count == rows.count else { return found }
        guard let index = rows.indices.first(where: { rows[$0]["category"]?.stringValue != order[$0] }) else { return [] }
        return [chartFinding(.outOfOrder, "data[\(index)].category", related: ["context.sectorOrder"], "\(rows[index]["category"]?.stringValue ?? "") stands where context.sectorOrder has \(order[index]).",
                             "Sort the rows, or correct context.sectorOrder.")]
    }

    private static func mixtures(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        rows.enumerated().compactMap { index, row in
            let parts = ["a", "b", "c"].compactMap { row[$0]?.numberValue }
            let sum = parts.reduce(0, +)
            guard parts.count == 3, !near(sum, 1) else { return nil }
            return chartFinding(.contradiction, "data[\(index)]", "The three parts add up to \(rounded(sum)), not 1.", "Correct them, or divide each by their sum.")
        }
    }
}
