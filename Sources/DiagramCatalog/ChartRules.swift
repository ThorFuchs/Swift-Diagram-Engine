// SPDX-License-Identifier: Apache-2.0

/// The rules of the charts that Swift-Chart-Graphics draws from prepared
/// values. A row the schemas already reject is skipped here, so nothing is
/// reported twice.
extension SemanticRules {
    /// The findings for a type of this group, or nil for any other specimen.
    static func chartFindings(_ id: String, rows: [JSONValue], context: JSONValue?) -> [SemanticDiagnostic]? {
        switch id {
        case "polar-position-scatter", "text-scatter":
            return []
        case "faceted-category-column":
            return once(rows, by: ["panel", "category"])
        case "isotype-unit":
            return once(rows, by: ["category"]) + symbols(rows, each: context?["perSymbol"]?.numberValue ?? 1)
        case "directional-frequency-rose":
            return directions(rows) + positive(rows, ["weight"])
        case "prepared-boxplot":
            return once(rows, by: ["group"]) + ascending(rows, ["low", "q1", "median", "q3", "high"])
        case "violin-density":
            return rising(rows, "x", within: "group", least: 2) + positive(rows, ["density"])
        case "forest-effect-interval", "point-interval-estimate":
            return once(rows, by: ["group"]) + ascending(rows, ["lower", "estimate", "upper"])
        case "mean-error-band", "forecast-interval-bands":
            return rising(rows, "x") + ascending(rows, ["lower", "estimate", "upper"])
        case "interval-range-series":
            return rising(rows, "x") + ascending(rows, ["lower", "upper"])
        case "repeated-histograms":
            return groupedBins(rows)
        case "bounded-observation-zones":
            return zone(context?["zone"])
        case "faceted-scatter":
            return undeclared(rows, "panel", in: context, "panels")
        case "faceted-area-series":
            return rising(rows, "x", within: "panel", least: 2)
        case "faceted-series":
            return rising(rows, "x", within: "panel")
        case "consecutive-period-change":
            return periods(rows, stride: context?["stride"]?.numberValue)
        case "radial-seasonal-bars":
            return once(rows, by: ["phase"]) + phases(rows, context: context)
        case "ordered-stage-funnel":
            return stages(rows, context: context) + positive(rows, ["value"])
        case "stage-funnel-comparison":
            return stages(rows, context: context) + positive(rows, ["value", "target"])
        case "weighted-series-path":
            return rising(rows, "x", least: 2) + segments(rows, weight: context?["segmentWeight"]?.stringValue)
        case "matrix-of-views":
            return once(rows, by: ["row", "column"]) + cells(rows)
        case "seat-grid":
            return once(rows, by: ["row", "column"]) + aisles(rows, context: context)
        case "positioned-network":
            return network(rows, nodes: context?["nodes"]?.arrayValue ?? [])
        case "planar-route-paths":
            return rising(rows, "sequence", within: "route", least: 2)
        case "tile-grid-map":
            return once(rows, by: ["region"]) + once(rows, by: ["row", "column"])
        default:
            return nil
        }
    }

    static func chartFinding(_ kind: SemanticDiagnostic.Kind, _ path: String, related: [String] = [],
                             _ message: String, _ suggestion: String) -> SemanticDiagnostic {
        SemanticDiagnostic(kind: kind, severity: .violation, path: path, related: related, message: message, suggestion: suggestion)
    }

    private static func words(_ value: JSONValue) -> String {
        value.stringValue ?? value.numberValue.map(format) ?? "?"
    }

    // MARK: Keys and orders

    /// Rows whose `fields`, texts or numbers, are those of an earlier row.
    static func once(_ rows: [JSONValue], by fields: [String], at path: String = "data") -> [SemanticDiagnostic] {
        var first: [[String]: Int] = [:]
        return rows.enumerated().compactMap { index, row in
            let key = fields.compactMap { row[$0].map(words) }
            guard key.count == fields.count else { return nil }
            guard let earlier = first[key] else { first[key] = index; return nil }
            return chartFinding(.duplicateKey, "\(path)[\(index)]", related: ["\(path)[\(earlier)]"],
                                "\(path)[\(earlier)] and \(path)[\(index)] have the same \(fields.joined(separator: ", ")): \(key.joined(separator: " / ")).",
                                "Keep one of the two, or tell them apart.")
        }
    }

    static func undeclared(_ rows: [JSONValue], _ field: String, in context: JSONValue?, _ list: String) -> [SemanticDiagnostic] {
        let known = Set(context?[list]?.arrayValue?.compactMap(\.stringValue) ?? [])
        var told: Set<String> = []
        return rows.enumerated().compactMap { index, row in
            guard let name = row[field]?.stringValue, !known.contains(name), told.insert(name).inserted else { return nil }
            return chartFinding(.unknownReference, "data[\(index)].\(field)", related: ["context.\(list)"], "\(name) is not in context.\(list).", "Add it there, or correct the name.")
        }
    }

    /// `field` grows from row to row, for each name in `key` on its own.
    static func rising(_ rows: [JSONValue], _ field: String, within key: String? = nil, least: Int = 1) -> [SemanticDiagnostic] {
        var last: [String: (index: Int, value: Double, count: Int)] = [:]
        var names: [String] = []
        var found: [SemanticDiagnostic] = []
        for (index, row) in rows.enumerated() {
            guard let value = row[field]?.numberValue, let name = key.map({ row[$0]?.stringValue }) ?? "" else { continue }
            guard let earlier = last[name] else { names.append(name); last[name] = (index, value, 1); continue }
            if value <= earlier.value {
                found.append(chartFinding(value == earlier.value ? .duplicateKey : .outOfOrder, "data[\(index)].\(field)", related: ["data[\(earlier.index)].\(field)"],
                                          "\(field) is \(format(value)) after \(format(earlier.value))\(name.isEmpty ? "" : " in \(name)").",
                                          value == earlier.value ? "Keep one of the two rows." : "Sort the rows by \(field)."))
            }
            last[name] = (index, value, earlier.count + 1)
        }
        for name in names where (last[name]?.count ?? 0) < least {
            found.append(chartFinding(.contradiction, "data", "\(name.isEmpty ? "The data" : name) has one row; a line needs at least \(least).", "Add rows, or leave it out."))
        }
        return found
    }

    /// The values of `fields` don't fall within one row.
    static func ascending(_ rows: [JSONValue], _ fields: [String]) -> [SemanticDiagnostic] {
        rows.enumerated().flatMap { index, row in
            zip(fields, fields.dropFirst()).compactMap { lower, upper in
                guard let low = row[lower]?.numberValue, let high = row[upper]?.numberValue, low > high else { return nil }
                return chartFinding(.contradiction, "data[\(index)].\(upper)", related: ["data[\(index)].\(lower)"],
                                    "\(lower) is \(format(low)), above \(upper) with \(format(high)).", "Correct one of the two.")
            }
        }
    }

    static func positive(_ rows: [JSONValue], _ fields: [String]) -> [SemanticDiagnostic] {
        let values = rows.flatMap { row in fields.compactMap { row[$0]?.numberValue } }
        guard !values.isEmpty, values.allSatisfy({ $0 == 0 }) else { return [] }
        return [chartFinding(.contradiction, "data", "Every \(fields.joined(separator: " and ")) is 0, so there is nothing to draw.", "Supply a value above zero, or say so in a text.")]
    }

    // MARK: Categories, bins and directions

    /// Every row is a whole number of symbols, each of which stands for `each`.
    private static func symbols(_ rows: [JSONValue], each: Double) -> [SemanticDiagnostic] {
        guard each > 0 else { return [] }
        let counts = rows.map { ($0["value"]?.numberValue ?? 0) / each }
        let broken = zip(rows, counts).enumerated().compactMap { index, pair -> SemanticDiagnostic? in
            guard let value = pair.0["value"]?.numberValue, !near(pair.1, pair.1.rounded(), scale: pair.1) else { return nil }
            return chartFinding(.contradiction, "data[\(index)].value", related: ["context.perSymbol"], "\(format(value)) isn't a whole number of symbols for \(format(each)) each.",
                                "Round it, or let a symbol stand for less.")
        }
        let total = counts.reduce(0, +)
        guard total > 2000 else { return broken }
        return broken + [chartFinding(.outsideDomain, "data", "The rows have \(format(total.rounded())) symbols together; at most 2000 are drawn.", "Let a symbol stand for more, or use columns.")]
    }

    private static func directions(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        var found: [SemanticDiagnostic] = []
        var ranges: [(index: Int, start: Double, end: Double)] = []
        for (index, row) in rows.enumerated() {
            guard let start = row["startDeg"]?.numberValue, let end = row["endDeg"]?.numberValue else { continue }
            if start < end {
                ranges.append((index, start, end))
            } else {
                found.append(chartFinding(.contradiction, "data[\(index)].endDeg", "The range runs from \(format(start)) to \(format(end)).",
                                          "Let it end after it starts. Split a range that crosses north at 360."))
            }
        }
        guard let first = ranges.first else { return found }
        let width = first.end - first.start
        for range in ranges where abs(range.end - range.start - width) > 1e-6 {
            found.append(chartFinding(.contradiction, "data[\(range.index)]", related: ["data[\(first.index)]"],
                                      "The range \(format(range.start)) to \(format(range.end)) isn't \(format(width)) degrees wide as the first.", "Count again in ranges of one width."))
        }
        let sorted = ranges.sorted { $0.start < $1.start }
        for (one, other) in zip(sorted, sorted.dropFirst()) where other.start < one.end - 1e-6 {
            found.append(chartFinding(.contradiction, "data[\(other.index)].startDeg", related: ["data[\(one.index)].endDeg"],
                                      "The range from \(format(other.start)) starts before the one from \(format(one.start)) ends.", "Correct the edges, or join the ranges."))
        }
        return found
    }

    static func groupedBins(_ rows: [JSONValue], by group: String = "group") -> [SemanticDiagnostic] {
        var names: [String] = []
        var groups: [String: [(index: Int, lower: Double, upper: Double)]] = [:]
        for (index, row) in rows.enumerated() {
            guard let name = row[group]?.stringValue, let lower = row["lo"]?.numberValue, let upper = row["hi"]?.numberValue else { continue }
            if groups[name] == nil { names.append(name) }
            groups[name, default: []].append((index, lower, upper))
        }
        let found = names.flatMap { bins(groups[$0] ?? [], fields: ("lo", "hi")) }
        guard found.isEmpty, let first = names.first, let common = groups[first] else { return found }
        return names.dropFirst().compactMap { name in
            let own = groups[name] ?? []
            let same = own.count == common.count && zip(own, common).allSatisfy { $0.lower == $1.lower && $0.upper == $1.upper }
            if same { return nil }
            return chartFinding(.contradiction, "data[\(own[0].index)]", related: ["data[\(common[0].index)]"], "\(name) doesn't have the bins of \(first).",
                                "Count all groups in the same bins, with 0 where nothing was observed.")
        }
    }

    private static func zone(_ zone: JSONValue?) -> [SemanticDiagnostic] {
        [("xFrom", "xTo"), ("yFrom", "yTo")].compactMap { from, to in
            guard let start = zone?[from]?.numberValue, let end = zone?[to]?.numberValue, start >= end else { return nil }
            return chartFinding(.contradiction, "context.zone.\(to)", related: ["context.zone.\(from)"], "The zone runs from \(format(start)) to \(format(end)).", "End it above its start.")
        }
    }

    // MARK: Periods and stages

    private static func periods(_ rows: [JSONValue], stride: Double?) -> [SemanticDiagnostic] {
        guard let stride else { return [] }
        return zip(rows, rows.dropFirst()).enumerated().compactMap { index, pair in
            guard let one = pair.0["period"]?.numberValue, let other = pair.1["period"]?.numberValue, other - one != stride else { return nil }
            return chartFinding(other > one ? .incompleteRange : .outOfOrder, "data[\(index + 1)].period", related: ["data[\(index)].period"],
                                "\(format(other)) follows \(format(one)); the declared distance is \(format(stride)).", "Add the missing periods, sort the rows, or correct the distance.")
        }
    }

    private static func phases(_ rows: [JSONValue], context: JSONValue?) -> [SemanticDiagnostic] {
        guard let first = context?["firstPhase"]?.numberValue, let cycle = context?["cycle"]?.numberValue else { return [] }
        return rows.enumerated().compactMap { index, row in
            guard let phase = row["phase"]?.numberValue, phase < first || phase >= first + cycle else { return nil }
            return chartFinding(.outsideDomain, "data[\(index)].phase", "The phase \(format(phase)) isn't between \(format(first)) and \(format(first + cycle - 1)).",
                                "Correct the phase, or the cycle in the context.")
        }
    }

    private static func stages(_ rows: [JSONValue], context: JSONValue?) -> [SemanticDiagnostic] {
        let used = Set(rows.compactMap { $0["stage"]?.stringValue })
        let empty = (context?["order"]?.arrayValue ?? []).compactMap(\.stringValue).filter { !used.contains($0) }
        return once(rows, by: ["stage"]) + undeclared(rows, "stage", in: context, "order") + empty.map {
            chartFinding(.emptySegment, "context.order", "\($0) has no row.", "Add it, with 0 if nothing reached it, or remove it from the order.")
        }
    }

    private static func segments(_ rows: [JSONValue], weight mode: String?) -> [SemanticDiagnostic] {
        let weights = rows.map { $0["weight"]?.numberValue ?? 1 }
        guard weights.count > 1 else { return [] }
        let used = mode == "source" ? weights.dropLast() : mode == "target" ? weights.dropFirst() : weights[...]
        guard used.allSatisfy({ $0 == 0 }) else { return [] }
        return [chartFinding(.contradiction, "data", "No piece of the line has a weight above 0, so none is visible.", "Supply weights, or draw a plain line.")]
    }

    // MARK: Grids and places

    private static func cells(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        var found: [SemanticDiagnostic] = []
        let lines = Set(rows.compactMap { $0["row"]?.stringValue }).count, columns = Set(rows.compactMap { $0["column"]?.stringValue }).count
        if lines * columns > 64 {
            found.append(chartFinding(.gridTooLarge, "data", "\(lines) rows and \(columns) columns have \(lines * columns) cells; at most 64 are drawn.", "Split the table."))
        }
        let counts = rows.enumerated().compactMap { index, row in row["values"]?.arrayValue.map { (index: index, count: $0.count) } }
        guard let first = counts.first else { return found }
        for other in counts where other.count != first.count {
            found.append(chartFinding(.contradiction, "data[\(other.index)].values", related: ["data[\(first.index)].values"],
                                      "This cell has \(other.count) values, the first has \(first.count).", "Give every cell the same places. A missing value isn't zero."))
        }
        return found
    }

    private static func aisles(_ rows: [JSONValue], context: JSONValue?) -> [SemanticDiagnostic] {
        let aisles = Set(context?["aisles"]?.arrayValue?.compactMap(\.numberValue) ?? [])
        return rows.enumerated().compactMap { index, row in
            guard let column = row["column"]?.numberValue, aisles.contains(column) else { return nil }
            return chartFinding(.contradiction, "data[\(index)].column", related: ["context.aisles"], "Column \(format(column)) is an aisle.", "Move the seat, or remove the aisle.")
        }
    }

    private static func network(_ rows: [JSONValue], nodes: [JSONValue]) -> [SemanticDiagnostic] {
        var found = once(nodes, by: ["id"], at: "context.nodes") + once(nodes, by: ["x", "y"], at: "context.nodes")
        found += unknownEnds(of: rows, at: "data", names: Set(nodes.compactMap { $0["id"]?.stringValue }), what: "a declared node")
        for (index, row) in rows.enumerated() {
            guard let source = row["source"]?.stringValue, source == row["target"]?.stringValue else { continue }
            found.append(chartFinding(.cycle, "data[\(index)]", "\(source) is linked to itself.", "Remove the link; this drawing has no loops."))
        }
        return found
    }
}
