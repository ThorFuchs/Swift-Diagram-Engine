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
        case "ordinal-period-column":
            return once(rows, by: ["period"]) + covers(rows, "period", context, "periodOrder")
        case "diverging-value-stripes":
            return once(rows, by: ["period"])
        case "target-bullet":
            return once(rows, by: ["category"]) + capacities(rows)
        case "point-interval-estimate":
            return once(rows, by: ["category"]) + ascending(rows, ["lower", "estimate", "upper"])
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
            return once(rows, by: ["group", "component"]) + mosaic(rows)
        case "waffle-composition":
            return once(rows, by: ["column", "row"]) + filled(rows)
        case "isotype-unit":
            return once(rows, by: ["category", "position"]) + counted(rows, "position", within: "category")
        case "stacked-observation-dots":
            return once(rows, by: ["bin", "level"]) + counted(rows, "level", within: "bin")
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
            return once(rows, by: ["category"]) + once(rows, by: ["sector"]) + sectors(rows, context: context) + positive(rows, ["value"])
        case "ternary-composition":
            return once(rows, by: ["id"]) + mixtures(rows)
        case "prepared-semicircular-seat-map":
            return once(rows, by: ["seat"]) + once(rows, by: ["x", "y"]) + belowBase(rows)
        default:
            return nil
        }
    }

    // MARK: Bars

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

    // MARK: Units and mosaics

    /// Columns follow each other from 0 to 1, and so do the parts of each.
    private static func mosaic(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        struct Part { var index: Int; var x1: Double; var x2: Double; var y1: Double; var y2: Double }
        var found: [SemanticDiagnostic] = []
        var columns: [(name: String, first: Part)] = []
        /// Pieces of 0 to 1 without gaps or overlaps.
        func partition(_ pieces: [(index: Int, from: Double, to: Double)], _ fields: (String, String), _ what: String) {
            var edge = 0.0
            let sorted = pieces.sorted { ($0.from, $0.to) < ($1.from, $1.to) }
            for piece in sorted {
                if piece.from > piece.to || !near(piece.from, edge) {
                    found.append(chartFinding(.contradiction, "data[\(piece.index)].\(fields.0)", "\(what) go from \(rounded(piece.from)) to \(rounded(piece.to)) after \(rounded(edge)).",
                                              "Let each start where the one before ends, from 0 to 1."))
                    return
                }
                edge = piece.to
            }
            if let last = sorted.last, !near(edge, 1) {
                found.append(chartFinding(.contradiction, "data[\(last.index)].\(fields.1)", "\(what) end at \(rounded(edge)), not at 1.", "Add what is missing, or divide by the total again."))
            }
        }
        for group in named(rows, by: "group") {
            let parts = group.rows.compactMap { index, row -> Part? in
                guard let x1 = row["x1"]?.numberValue, let x2 = row["x2"]?.numberValue, let y1 = row["y1"]?.numberValue, let y2 = row["y2"]?.numberValue else { return nil }
                return Part(index: index, x1: x1, x2: x2, y1: y1, y2: y2)
            }
            guard parts.count == group.rows.count, let first = parts.first else { return found }
            if let odd = parts.first(where: { !near($0.x1, first.x1) || !near($0.x2, first.x2) }) {
                found.append(chartFinding(.contradiction, "data[\(odd.index)].x1", related: ["data[\(first.index)].x1"], "The parts of \(group.name) aren't equally wide.", "Give all parts of a group the same x1 and x2."))
            }
            partition(parts.map { ($0.index, $0.y1, $0.y2) }, ("y1", "y2"), "The parts of \(group.name)")
            columns.append((group.name, first))
        }
        if let flat = columns.first(where: { $0.first.x1 >= $0.first.x2 }) {
            found.append(chartFinding(.contradiction, "data[\(flat.first.index)].x2", "\(flat.name) has no width.", "Let x2 be above x1, or leave the group out."))
        } else {
            partition(columns.map { ($0.first.index, $0.first.x1, $0.first.x2) }, ("x1", "x2"), "The groups")
        }
        return found
    }

    private static func filled(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        let cells = Set(rows.compactMap { row in row["column"]?.numberValue.flatMap { x in row["row"]?.numberValue.map { [x, $0] } } })
        let columns = cells.map { $0[0] }, lines = cells.map { $0[1] }
        guard let left = columns.min(), let right = columns.max(), let top = lines.min(), let bottom = lines.max() else { return [] }
        let total = (right - left + 1) * (bottom - top + 1)
        guard Double(cells.count) < total else { return [] }
        return [chartFinding(.incompleteRange, "data", "\(cells.count) cells don't fill the grid from column \(format(left)), row \(format(top)) to column \(format(right)), row \(format(bottom)), which has \(format(total)).",
                             "Assign every cell to a component, or use a smaller grid.")]
    }

    private static func belowBase(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        rows.enumerated().compactMap { index, row in
            guard let y = row["y"]?.numberValue, y < 0 else { return nil }
            return chartFinding(.contradiction, "data[\(index)].y", "The seat is at y \(format(y)), below the base of the half circle.", "Place it at 0 or above.")
        }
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
        let outside = rows.enumerated().compactMap { index, row -> SemanticDiagnostic? in
            guard let axis = row["axis"]?.numberValue, axis >= Double(axes.count) else { return nil }
            return chartFinding(.outsideDomain, "data[\(index)].axis", related: ["context.axisOrder"], "There is no axis \(format(axis)); context.axisOrder names \(axes.count), counted from 0.", "Correct the number, or name the axis there.")
        }
        return found + (outside.isEmpty ? complete(rows, entity, "axis", seconds: axes.indices.map(String.init)) : outside)
    }

    private static func sectors(_ rows: [JSONValue], context: JSONValue?) -> [SemanticDiagnostic] {
        var found: [SemanticDiagnostic] = []
        if rows.count < 3 {
            found.append(chartFinding(.contradiction, "data", "A rose has at least three categories, not \(rows.count).", "Add categories, or compare the values in bars."))
        }
        guard let order = declaredOrder(context, "sectorOrder") else { return found }
        found += covers(rows, "category", context, "sectorOrder")
        guard found.isEmpty else { return found }
        return rows.enumerated().compactMap { index, row in
            guard let sector = row["sector"]?.numberValue, let name = row["category"]?.stringValue, let place = order.firstIndex(of: name), Double(place) != sector else { return nil }
            return chartFinding(.contradiction, "data[\(index)].sector", related: ["context.sectorOrder"], "\(name) has the sector \(format(sector)), but is number \(place) in context.sectorOrder, counted from 0.", "Correct one of the two.")
        }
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
