// SPDX-License-Identifier: Apache-2.0

/// The rules of lines, areas, distributions and timelines: charts whose rows
/// follow a number or a date.
extension SemanticRules {
    /// The findings for a type of this group, or nil for any other specimen.
    static func seriesFindings(_ id: String, rows: [JSONValue], context: JSONValue?, parameters: JSONValue?,
                               qualifications: DataQualifications) -> [SemanticDiagnostic]? {
        lineFindings(id, rows: rows, context: context, qualifications: qualifications)
            ?? sequenceFindings(id, rows: rows, context: context)
            ?? distributionFindings(id, rows: rows, context: context, parameters: parameters)
    }

    // MARK: Lines and areas

    private static func lineFindings(_ id: String, rows: [JSONValue], context: JSONValue?, qualifications: DataQualifications) -> [SemanticDiagnostic]? {
        switch id {
        // The recipes of the next two sort the rows by x.
        case "zero-baseline-area":
            return once(rows, by: ["x"])
        case "numeric-multiseries-line":
            return once(rows, by: ["series", "x"]) + short(rows) + covers(rows, "series", context, "seriesOrder")
        case "numeric-line", "gapped-line", "difference-area", "series-with-reference", "residual-over-time":
            return rising(rows, "x")
        case "gapped-area":
            return rising(rows, "x") + belowZero(rows)
        case "line-with-band":
            return rising(rows, "x") + ascending(rows, ["lower", "center", "upper"])
        case "sampled-function-curve":
            return rising(rows, "x") + regularStep(rows, context: context)
        case "rank-ribbon":
            return rising(rows, "x", within: "series") + ascending(rows, ["lower", "upper"])
        case "overlapping-area-series":
            return rising(rows, "x", within: "series")
        case "relative-index-line":
            return rising(rows, "x", within: "series") + bases(rows, context: context)
        case "centered-streamgraph", "stacked-absolute-area":
            return additivity(qualifications, "a stacked area") + aligned(rows, "x", within: "series")
        case "stacked-proportion-area":
            return additivity(qualifications, "a stacked area") + aligned(rows, "x", within: "series") + totals(rows)
        case "ordered-signal-ridgeline":
            return aligned(rows, "position", within: "profile") + lanes(rows)
        default:
            return nil
        }
    }

    /// Every series has a value at every place, in order.
    private static func aligned(_ rows: [JSONValue], _ field: String, within key: String) -> [SemanticDiagnostic] {
        rising(rows, field, within: key) + complete(rows, key, field)
    }

    private static func short(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        named(rows, by: "series").filter { $0.rows.count < 2 }.map { group in
            chartFinding(.contradiction, "data[\(group.rows[0].index)].series", "\(group.name) has one row; a line needs at least 2.", "Add rows, or leave it out.")
        }
    }

    private static func belowZero(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        rows.enumerated().compactMap { index, row in
            guard let y = row["y"]?.numberValue, y < 0 else { return nil }
            return chartFinding(.contradiction, "data[\(index)].y", "y is \(format(y)); an area stands on zero.", "Correct the value, or draw a line.")
        }
    }

    private static func regularStep(_ rows: [JSONValue], context: JSONValue?) -> [SemanticDiagnostic] {
        let prefix = "regular step "
        guard let sampling = context?["sampling"]?.stringValue, sampling.hasPrefix(prefix) else { return [] }
        guard let step = Double(sampling.dropFirst(prefix.count)), step > 0 else {
            return [chartFinding(.contradiction, "context.sampling", "\"\(sampling)\" names no step.", "Write a number above zero, such as regular step 0.5.")]
        }
        guard let gap = uneven(rows.compactMap { $0["x"]?.numberValue }, step: step), gap.distance > 0 else { return [] }
        let place = rows.firstIndex { $0["x"]?.numberValue == gap.after } ?? 0
        return [chartFinding(.contradiction, "data[\(place + 1)].x", related: ["context.sampling"], "The sample after \(format(gap.after)) is \(rounded(gap.distance)) away, not \(format(step)).",
                             "Sample at the declared step, or correct context.sampling.")]
    }

    /// Each series is 1 at the common start.
    private static func bases(_ rows: [JSONValue], context: JSONValue?) -> [SemanticDiagnostic] {
        let base = declaredNumber(context, "baseCoordinate")
        guard let start = base.value else { return base.found }
        return named(rows, by: "series").compactMap { group in
            guard let row = group.rows.first(where: { $0.row["x"]?.numberValue == start }) else {
                return chartFinding(.missingPair, "data[\(group.rows[0].index)].series", related: ["context.baseCoordinate"], "\(group.name) has no value at the common base \(format(start)).",
                                    "Add it, or choose a base that every series has.")
            }
            guard let index = row.row["index"]?.numberValue, !near(index, 1) else { return nil }
            return chartFinding(.contradiction, "data[\(row.index)].index", related: ["context.baseCoordinate"], "\(group.name) is \(format(index)) at the common base, not 1.", "Divide the series by its value at \(format(start)).")
        }
    }

    /// The parts at each place add up to more than zero.
    private static func totals(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        var sums: [Double: (index: Int, sum: Double)] = [:]
        for (index, row) in rows.enumerated() {
            guard let x = row["x"]?.numberValue, let value = row["value"]?.numberValue else { continue }
            sums[x, default: (index, 0)].sum += value
        }
        return sums.filter { $0.value.sum == 0 }.sorted { $0.key < $1.key }.map { x, whole in
            chartFinding(.contradiction, "data[\(whole.index)].x", "The parts at \(format(x)) add up to 0, so they have no shares.", "Correct the values, or leave \(format(x)) out.")
        }
    }

    /// One lane for each profile, and one profile for each lane.
    private static func lanes(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        var owners: [Double: (name: String, index: Int)] = [:]
        return named(rows, by: "profile").compactMap { group in
            guard let first = group.rows.first, let lane = first.row["lane"]?.numberValue else { return nil }
            if let odd = group.rows.first(where: { $0.row["lane"]?.numberValue != lane }) {
                return chartFinding(.contradiction, "data[\(odd.index)].lane", related: ["data[\(first.index)].lane"], "\(group.name) is in two lanes.", "Give all its rows the lane \(format(lane)).")
            }
            if let owner = owners[lane] {
                return chartFinding(.duplicateKey, "data[\(first.index)].lane", related: ["data[\(owner.index)].lane"], "\(group.name) and \(owner.name) have the same lane \(format(lane)).", "Give each profile its own lane.")
            }
            owners[lane] = (group.name, first.index)
            return nil
        }
    }

    // MARK: Sequences and time

    private static func sequenceFindings(_ id: String, rows: [JSONValue], context: JSONValue?) -> [SemanticDiagnostic]? {
        switch id {
        case "connected-scatter":
            return once(rows, by: ["order"])
        case "cumulative-sum-line":
            return declaredNumber(context, "initialTotal").found + consecutive(rows, "step")
        case "renko-price-chart":
            return consecutive(rows, "brick") + bricks(rows, context: context)
        case "ohlc-candlestick":
            return once(rows, by: ["period"]) + covers(rows, "period", context, "sessionOrder") + sessions(rows)
        case "waterfall-contributions":
            return once(rows, by: ["step"]) + waterfall(rows)
        case "seasonal-cycle-plot":
            return once(rows, by: ["season", "period"]) + covers(rows, "season", context, "seasonOrder")
        case "rank-bump-series":
            let ties = context?["rankPolicy"]?.stringValue?.lowercased().contains("unique") == true
            return once(rows, by: ["entity", "stage"]) + (ties ? once(rows, by: ["stage", "rank"]) : [])
        case "ranked-bar-sequence":
            return once(rows, by: ["frame", "id"]) + complete(rows, "frame", "id")
        case "route-time-diagram":
            return rising(rows, "minute", within: "trip")
        case "interval-timeline":
            return spans(rows).found
        case "temporal-period-column":
            return periods(rows)
        default:
            return nil
        }
    }

    /// `field` grows by one from row to row.
    private static func consecutive(_ rows: [JSONValue], _ field: String) -> [SemanticDiagnostic] {
        let found = rising(rows, field)
        guard found.isEmpty else { return found }
        return zip(rows, rows.dropFirst()).enumerated().compactMap { index, pair in
            guard let one = pair.0[field]?.numberValue, let other = pair.1[field]?.numberValue, other != one + 1 else { return nil }
            return chartFinding(.incompleteRange, "data[\(index + 1)].\(field)", related: ["data[\(index)].\(field)"], "\(field) \(format(other)) follows \(format(one)); none can be left out.",
                                "Add the missing rows, or number them without a gap.")
        }
    }

    private static func bricks(_ rows: [JSONValue], context: JSONValue?) -> [SemanticDiagnostic] {
        let size = declaredNumber(context, "brickSize", above: 0)
        guard let brick = size.value else { return size.found }
        return rows.enumerated().compactMap { index, row in
            guard let open = row["open"]?.numberValue, let close = row["close"]?.numberValue, !near(abs(close - open), brick, scale: open) else { return nil }
            return chartFinding(.contradiction, "data[\(index)].close", related: ["context.brickSize"], "The brick moves by \(rounded(abs(close - open))), not by the declared \(format(brick)).", "Correct the prices, or context.brickSize.")
        }
    }

    private static func sessions(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        rows.enumerated().flatMap { index, row -> [SemanticDiagnostic] in
            guard let open = row["open"]?.numberValue, let close = row["close"]?.numberValue, let high = row["high"]?.numberValue, let low = row["low"]?.numberValue else { return [] }
            var found: [SemanticDiagnostic] = []
            if high < max(open, close) {
                found.append(chartFinding(.contradiction, "data[\(index)].high", "The high \(format(high)) is below the \(open > close ? "open" : "close") \(format(max(open, close))).", "Correct one of the two."))
            }
            if low > min(open, close) {
                found.append(chartFinding(.contradiction, "data[\(index)].low", "The low \(format(low)) is above the \(open < close ? "open" : "close") \(format(min(open, close))).", "Correct one of the two."))
            }
            return found
        }
    }

    /// Changes start where the row before ended; totals stand on zero and end there.
    private static func waterfall(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        var running: Double?
        var found: [SemanticDiagnostic] = []
        for (index, row) in rows.enumerated() {
            guard let start = row["start"]?.numberValue, let end = row["end"]?.numberValue, let kind = row["kind"]?.stringValue else { return found }
            let before = index > 0 ? ["data[\(index - 1)].end"] : []
            switch kind {
            case "total":
                if start != 0 {
                    found.append(chartFinding(.contradiction, "data[\(index)].start", "A total starts at \(format(start)), not at 0.", "Let it start at 0, or make the row a change."))
                }
                if let running, !near(running, end, scale: end) {
                    found.append(chartFinding(.contradiction, "data[\(index)].end", related: before, "The total is \(format(end)), but the changes lead to \(rounded(running)).", "Correct the total, or add the missing change."))
                }
            case "change":
                if let running, !near(running, start, scale: start) {
                    found.append(chartFinding(.contradiction, "data[\(index)].start", related: before, "The change starts at \(format(start)), but the row before ends at \(rounded(running)).", "Let it start there, or add the missing change."))
                }
            default:
                found.append(chartFinding(.outsideDomain, "data[\(index)].kind", "\(kind) is neither total nor change.", "Write total for a sum that stands on zero, and change for what adds to it."))
            }
            running = end
        }
        return found
    }

    private static func spans(_ rows: [JSONValue]) -> (spans: [(index: Int, start: Int, end: Int)], found: [SemanticDiagnostic]) {
        var spans: [(index: Int, start: Int, end: Int)] = []
        var found: [SemanticDiagnostic] = []
        for (index, row) in rows.enumerated() {
            let days = ["start", "end"].compactMap { field -> Int? in
                guard let text = row[field]?.stringValue else { return nil }
                if let day = CivilDay.ordinal(text) { return day }
                found.append(chartFinding(.invalidDate, "data[\(index)].\(field)", "\(text) is not a day of the calendar.", "Write a day such as 2026-12-24."))
                return nil
            }
            guard days.count == 2 else { continue }
            if days[0] < days[1] {
                spans.append((index, days[0], days[1]))
            } else {
                found.append(chartFinding(.invalidDate, "data[\(index)].end", related: ["data[\(index)].start"],
                                          "The end \(row["end"]?.stringValue ?? "") isn't after the start \(row["start"]?.stringValue ?? "").", "The end is the first day that no longer belongs to it; for a single day, give the day after."))
            }
        }
        return (spans, found)
    }

    private static func periods(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        let read = spans(rows)
        let sorted = read.spans.sorted { ($0.start, $0.index) < ($1.start, $1.index) }
        return read.found + zip(sorted, sorted.dropFirst()).compactMap { one, other in
            guard other.start < one.end else { return nil }
            return chartFinding(.contradiction, "data[\(other.index)].start", related: ["data[\(one.index)].end"], "The period starts before the one of data[\(one.index)] ends.", "Correct the days, or join the two periods.")
        }
    }

    // MARK: Distributions

    private static func distributionFindings(_ id: String, rows: [JSONValue], context: JSONValue?, parameters: JSONValue?) -> [SemanticDiagnostic]? {
        switch id {
        // Repeated observations are data; nothing else can be wrong with one.
        case "xy-scatter", "grouped-scatter", "diverging-color-scatter", "ordinal-strip-plot", "barcode-distribution", "empirical-cdf":
            return []
        case "proportional-area-bubble":
            return positive(rows, ["size"])
        case "quadrant-reference-scatter":
            return declaredNumber(context, "xReference").found + declaredNumber(context, "yReference").found
        case "grouped-sample-boxplot":
            return covers(rows, "group", context, "groupOrder") + samples(rows)
        case "grouped-strip-with-summary":
            return once(rows, by: ["group", "sample"])
        case "overlapping-density-curves":
            return rising(rows, "x", within: "series") + sameRange(rows, within: "series")
        case "ridgeline-density":
            return rising(rows, "x", within: "group") + sameRange(rows, within: "group")
        case "empirical-theoretical-density":
            return rising(rows, "x")
        case "cumulative-distribution":
            return rising(rows, "threshold") + neverFalling(rows.enumerated().map { ($0, $1) }, ["fraction"], along: "the thresholds")
        case "quantile-quantile":
            return rising(rows, "probability") + neverFalling(rows.enumerated().map { ($0, $1) }, ["x", "y"], along: "the probability")
        case "roc-curve":
            let sorted = rows.enumerated().sorted { ($0.element["order"]?.numberValue ?? 0) < ($1.element["order"]?.numberValue ?? 0) }
            return once(rows, by: ["order"]) + neverFalling(sorted.map { ($0.offset, $0.element) }, ["fpr", "tpr"], along: "the thresholds")
        case "overlapping-frequency-histogram":
            return groupedBins(rows)
        case "relative-frequency-histogram":
            return groupedBins(rows) + sumToOne(rows, "fraction", of: "group")
        case "stacked-frequency-histogram":
            return groupedBins(rows, by: "component")
        case "variable-width-density-histogram":
            return unequalBins(rows) + sumToOne(rows, "mass")
        case "sample-frequency-histogram":
            return thresholds(rows, parameters?["thresholds"]?.arrayValue?.compactMap(\.numberValue) ?? [])
        case "directional-line-profile":
            return rising(rows, "bearing")
        case "directional-frequency-rose":
            return once(rows, by: ["bearing"]) + compass(rows, context: context) + positive(rows, ["count"])
        default:
            return nil
        }
    }

    private static func samples(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        named(rows, by: "group").compactMap { group in
            guard group.rows.count < 5 else { return nil }
            return chartFinding(.contradiction, "data[\(group.rows[0].index)].group", "\(group.name) has \(group.rows.count) observation\(group.rows.count == 1 ? "" : "s"); quartiles need at least five.",
                                "Add observations, or show each one as a dot.")
        }
    }

    /// Curves that are compared start and end at the same places.
    private static func sameRange(_ rows: [JSONValue], within key: String) -> [SemanticDiagnostic] {
        let ranges = named(rows, by: key).compactMap { group -> (name: String, index: Int, low: Double, high: Double)? in
            let places = group.rows.compactMap { $0.row["x"]?.numberValue }
            guard let low = places.min(), let high = places.max() else { return nil }
            return (group.name, group.rows[0].index, low, high)
        }
        guard let first = ranges.first else { return [] }
        return ranges.dropFirst().compactMap { range in
            guard !near(range.low, first.low, scale: first.low) || !near(range.high, first.high, scale: first.high) else { return nil }
            return chartFinding(.incompleteRange, "data[\(range.index)].x", related: ["data[\(first.index)].x"],
                                "\(range.name) runs from \(format(range.low)) to \(format(range.high)), \(first.name) from \(format(first.low)) to \(format(first.high)).",
                                "Evaluate every curve over the same range, with 0 where it has no density.")
        }
    }

    private static func unequalBins(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        var last: (index: Int, upper: Double)?
        var found: [SemanticDiagnostic] = []
        for (index, row) in rows.enumerated() {
            guard let lower = row["lo"]?.numberValue, let upper = row["hi"]?.numberValue else { continue }
            guard lower < upper else {
                found.append(chartFinding(.contradiction, "data[\(index)].hi", "The bin runs from \(format(lower)) to \(format(upper)).", "Let it end above its start."))
                continue
            }
            if let last, lower < last.upper, !near(lower, last.upper, scale: last.upper) {
                found.append(chartFinding(.outOfOrder, "data[\(index)].lo", related: ["data[\(last.index)].hi"], "The bin starts at \(format(lower)), before the one above ends at \(format(last.upper)).", "Sort the bins, and remove overlaps by counting again."))
            }
            last = (index, upper)
        }
        return found
    }

    /// The edges are a parameter here, because the bins are made from the samples.
    private static func thresholds(_ rows: [JSONValue], _ edges: [Double]) -> [SemanticDiagnostic] {
        guard let low = edges.first, let high = edges.last, edges.count > 1 else { return [] }
        guard zip(edges, edges.dropFirst()).allSatisfy({ $0 < $1 }) else {
            return [chartFinding(.outOfOrder, "parameters.thresholds", "The thresholds don't grow from one to the next.", "Sort them, and name each once.")]
        }
        if let gap = uneven(edges) {
            return [chartFinding(.contradiction, "parameters.thresholds", "The bin from \(format(gap.after)) is \(rounded(gap.distance)) wide, the first one \(rounded(edges[1] - low)); counts compare only over equal widths.", "Space the thresholds equally.")]
        }
        return rows.enumerated().compactMap { index, row in
            guard let value = row["value"]?.numberValue, value < low || value > high else { return nil }
            return chartFinding(.outsideDomain, "data[\(index)].value", related: ["parameters.thresholds"], "\(format(value)) lies outside the thresholds \(format(low)) to \(format(high)) and wouldn't be counted.", "Extend the thresholds, or correct the value.")
        }
    }

    private static func compass(_ rows: [JSONValue], context: JSONValue?) -> [SemanticDiagnostic] {
        let declared = declaredNumber(context, "sectorWidthDeg", above: 0)
        guard let width = declared.value else { return declared.found }
        guard width <= 360, near(360 / width, (360 / width).rounded(), scale: 360) else {
            return [chartFinding(.contradiction, "context.sectorWidthDeg", "Sectors of \(format(width)) degrees don't fill a circle.", "Choose a width that divides 360, such as 45.")]
        }
        return offGrid(rows, "bearing", width: width, "sectorWidthDeg")
    }
}
