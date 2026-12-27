// SPDX-License-Identifier: Apache-2.0

/// The rules of lines, areas, distributions and timelines: charts whose rows
/// follow a number or a date.
extension SemanticRules {
    /// The findings for a type of this group, or nil for any other specimen.
    static func seriesFindings(_ id: String, rows: [JSONValue], context: JSONValue?, parameters: JSONValue?,
                               qualifications: DataQualifications) -> [SemanticDiagnostic]? {
        lineFindings(id, rows: rows, context: context, qualifications: qualifications)
            ?? sequenceFindings(id, rows: rows, context: context, parameters: parameters)
            ?? distributionFindings(id, rows: rows, context: context, parameters: parameters)
    }

    // MARK: Lines and areas

    private static func lineFindings(_ id: String, rows: [JSONValue], context: JSONValue?, qualifications: DataQualifications) -> [SemanticDiagnostic]? {
        switch id {
        // Its recipe sorts the rows by x.
        case "numeric-multiseries-line":
            return once(rows, by: ["series", "x"]) + short(rows) + covers(rows, "series", context, "seriesOrder")
        case "numeric-line", "zero-baseline-area":
            return rising(rows, "x") + observed(rows)
        case "difference-area", "series-with-reference", "residual-over-time":
            return rising(rows, "x")
        case "line-with-band":
            return rising(rows, "x") + ascending(rows, ["lower", "center", "upper"])
        case "sampled-function-curve":
            return rising(rows, "x") + regularStep(rows, context: context)
        case "rank-ribbon":
            return rising(rows, "x", within: "series", least: 2) + complete(rows, "series", "x")
        case "overlapping-area-series":
            return rising(rows, "x", within: "series")
        case "relative-index-line":
            return rising(rows, "x", within: "series") + bases(rows, context: context)
        case "streamgraph":
            return additivity(qualifications, "a stacked area") + rising(rows, "x", within: "series", least: 2) + complete(rows, "series", "x")
                + covers(rows, "series", context, "seriesOrder")
        case "stacked-absolute-area":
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

    /// A gap is a row without a value; without any value there is no line.
    private static func observed(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        guard !rows.isEmpty, rows.allSatisfy({ $0["y"] == .null }) else { return [] }
        return [chartFinding(.contradiction, "data", "Every y is null, so nothing was observed.", "Supply a value, or say so in a text.")]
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

    private static func sequenceFindings(_ id: String, rows: [JSONValue], context: JSONValue?, parameters: JSONValue?) -> [SemanticDiagnostic]? {
        switch id {
        case "connected-scatter":
            return once(rows, by: ["order"])
        case "cumulative-sum-line":
            return declaredNumber(context, "initialTotal").found + consecutive(rows, "step")
        case "renko-price-chart":
            return consecutive(rows, "brick") + bricks(rows, context: context)
        case "ohlc-candlestick", "high-low-close":
            return once(rows, by: ["period"]) + covers(rows, "period", context, "sessionOrder") + sessions(rows)
        case "price-with-volume":
            return once(rows, by: ["period"]) + covers(rows, "period", context, "sessionOrder") + sessions(rows) + allOrNone(rows, "open", of: "period")
        case "waterfall-contributions":
            return rows.contains { $0["part"] != nil } ? once(rows, by: ["step", "part"]) + parts(rows) : once(rows, by: ["step"]) + steps(rows)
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
            return periods(rows) + (parameters?["mirrored"]?.boolValue == true ? mirrored(rows) : [])
        case "period-column-with-line":
            return once(rows, by: ["period"]) + covers(rows, "period", context, "periodOrder") + rates(rows)
        case "combined-period-series":
            return once(rows, by: ["period", "series"]) + covers(rows, "period", context, "periodOrder") + combined(rows, context: context, parameters: parameters)
        case "dated-event-timeline":
            return dates(rows) + allOrNone(rows, "size") + allOrNone(rows, "lane") + covers(rows, "lane", context, "laneOrder") + unit(rows, of: "size", context)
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

    /// The high is the highest and the low the lowest price. Not every type has an opening price.
    private static func sessions(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        rows.enumerated().flatMap { index, row -> [SemanticDiagnostic] in
            let body = ["close", "open"].compactMap { name in row[name]?.numberValue.map { (name: name, price: $0) } }
            guard let top = body.max(by: { $0.price < $1.price }), let bottom = body.min(by: { $0.price < $1.price }),
                  let high = row["high"]?.numberValue, let low = row["low"]?.numberValue else { return [] }
            var found: [SemanticDiagnostic] = []
            if high < top.price {
                found.append(chartFinding(.contradiction, "data[\(index)].high", "The high \(format(high)) is below the \(top.name) \(format(top.price)).", "Correct one of the two."))
            }
            if low > bottom.price {
                found.append(chartFinding(.contradiction, "data[\(index)].low", "The low \(format(low)) is above the \(bottom.name) \(format(bottom.price)).", "Correct one of the two."))
            }
            return found
        }
    }

    /// The marks and scales that the context declares fit the rows and each other.
    private static func combined(_ rows: [JSONValue], context: JSONValue?, parameters: JSONValue?) -> [SemanticDiagnostic] {
        struct Series { let index: Int, name: String, mark: String, right: Bool }
        let series = (context?["series"]?.arrayValue ?? []).enumerated().compactMap { index, item -> Series? in
            guard let name = item["name"]?.stringValue, let mark = item["mark"]?.stringValue else { return nil }
            return Series(index: index, name: name, mark: mark, right: item["axis"]?.stringValue == "right")
        }
        guard !series.isEmpty else { return [] }
        var found = once(context?["series"]?.arrayValue ?? [], by: ["name"], at: "context.series")
        let groups = named(rows, by: "series"), declared = series.map(\.name)
        for group in groups where !declared.contains(group.name) {
            found.append(outside(value: group.name, role: "series", path: "data[\(group.rows[0].index)].series", declared: declared, domainPath: "context.series"))
        }
        for own in series where declared.firstIndex(of: own.name) == own.index {
            let known = groups.first { $0.name == own.name }?.rows.filter { $0.row["value"]?.numberValue != nil }.count ?? 0
            if known == 0 {
                found.append(chartFinding(.emptySegment, "context.series[\(own.index)]", "\(own.name) is declared but has no value.", "Add its values, or remove it from context.series."))
            } else if known == 1, own.mark != "column" {
                found.append(chartFinding(.contradiction, "context.series[\(own.index)].mark", related: ["data"], "\(own.name) has one value; its \(own.mark) needs at least 2.", "Add values, or draw it as columns."))
            }
        }
        if series.allSatisfy(\.right) {
            found.append(chartFinding(.contradiction, "context.series", "Every series is read on the right scale, so the left one is empty.", "Read at least one series on the left scale."))
        }
        let right = series.first(where: \.right), hasUnit = context?["rightUnit"] != nil
        if let right, !hasUnit {
            found.append(chartFinding(.contradiction, "context.rightUnit", related: ["context.series[\(right.index)].axis"], "\(right.name) is read on the right scale, which has no unit.", "Name what the scale measures in context.rightUnit."))
        } else if right == nil, hasUnit {
            found.append(chartFinding(.contradiction, "context.rightUnit", related: ["context.series"], "The right scale has a unit, but no series is read on it.", "Set axis to right for a series, or leave rightUnit out."))
        }
        let columns = series.filter { $0.mark == "column" }
        if parameters?["columns"]?.stringValue == "stacked", Set(columns.map(\.right)).count > 1 {
            found.append(chartFinding(.contradiction, "parameters.columns", related: ["context.series"], "The stacked columns are read on two scales, so their sum means nothing.", "Read all columns on one scale, or set columns to grouped."))
        }
        for (name, side) in [("leftAxis", false), ("rightAxis", true)] where parameters?[name]?.stringValue == "data" {
            guard let filled = series.first(where: { $0.right == side && $0.mark != "line" }) else { continue }
            found.append(chartFinding(.contradiction, "parameters.\(name)", related: ["context.series[\(filled.index)].mark"], "\(filled.name) is drawn as \(filled.mark == "column" ? "columns" : "an area"), which starts at zero, but the scale is fitted to the values.",
                                      "Set \(name) to zero, or draw the series as a line."))
        }
        return found
    }

    /// A change adds its value. A total is the sum so far, and only the first row can bring one along.
    private static func steps(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        rows.enumerated().compactMap { index, row in
            let value = row["value"]?.numberValue
            switch row["kind"]?.stringValue {
            case "change" where value == nil && row["value"] == nil:
                return chartFinding(.missingPair, "data[\(index)].value", "The change \(row["step"]?.stringValue ?? "") has no value.", "Add it, or make the row a total.")
            case "total" where value != nil && index > 0:
                return chartFinding(.contradiction, "data[\(index)].value", "The total \(row["step"]?.stringValue ?? "") has a value, but it is the sum of the rows before it.", "Leave the value out.")
            default:
                return nil
            }
        }
    }

    /// The steps of a waterfall whose rows are parts. The parts of one step follow each other and go one way.
    private static func parts(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        var found: [SemanticDiagnostic] = [], seen: Set<String> = [], known: Set<String> = [], start = 0
        while start < rows.count {
            let step = rows[start]["step"]?.stringValue ?? "", kind = rows[start]["kind"]?.stringValue
            let end = rows[start...].firstIndex { $0["step"] != rows[start]["step"] } ?? rows.count, own = start..<end
            let isFirst = start == 0, names = own.compactMap { rows[$0]["part"]?.stringValue }
            if !seen.insert(step).inserted {
                found.append(chartFinding(.outOfOrder, "data[\(start)].step", "The parts of \(step) are not next to each other.", "Put the rows of one step together."))
            }
            for index in own where rows[index]["part"] == nil && !(kind == "total" && !isFirst && own.count == 1) {
                found.append(chartFinding(.missingPair, "data[\(index)].part", "This row of \(step) names no part, but others do.", "Name the part. Only a later total can stand for all of them."))
            }
            for index in own where rows[index]["kind"]?.stringValue != kind {
                found.append(chartFinding(.contradiction, "data[\(index)].kind", "\(step) is a change and a total at once.", "Make it one of them."))
            }
            for index in own {
                let value = rows[index]["value"]?.numberValue
                if value == nil, isFirst || kind == "change" {
                    found.append(chartFinding(.missingPair, "data[\(index)].value", "A part of \(step) has no value.", "Add it."))
                } else if value != nil, kind == "total", !isFirst {
                    found.append(chartFinding(.contradiction, "data[\(index)].value", "The total \(step) has a value, but it is the sum of the rows before it.", "Leave the value out."))
                }
            }
            let values = own.compactMap { index in rows[index]["value"]?.numberValue.map { (index, $0) } }
            if kind == "change", let sign = values.first(where: { $0.1 != 0 })?.1, let other = values.first(where: { $0.1 * sign < 0 }) {
                found.append(chartFinding(.contradiction, "data[\(other.0)].value", "The parts of \(step) go up and down, so they would hide each other.", "Make it two steps, one that adds and one that takes away."))
            }
            if kind == "total", !isFirst, !names.isEmpty, let missing = known.subtracting(names).min() {
                found.append(chartFinding(.missingPair, "data[\(start)].part", "The total \(step) leaves out \(missing).", "Add a row for it, or write one row without a part."))
            }
            known.formUnion(names)
            start = end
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

    /// A line needs two points.
    private static func rates(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        let known = rows.filter { $0["rate"] != .null }.count
        guard !rows.isEmpty, known < 2 else { return [] }
        return [chartFinding(.contradiction, "data", known == 0 ? "Every rate is null, so there is no line." : "Only one rate is known; a line needs at least 2.",
                             "Supply the rates, or show the amounts as columns alone.")]
    }

    private static func dates(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        rows.enumerated().compactMap { index, row in
            guard let text = row["date"]?.stringValue, CivilDay.ordinal(text) == nil else { return nil }
            return chartFinding(.invalidDate, "data[\(index)].date", "\(text) is not a day of the calendar.", "Write a day such as 2026-12-24.")
        }
    }

    /// The rows without `field`, if others have it.
    private static func allOrNone(_ rows: [JSONValue], _ field: String, of thing: String = "event") -> [SemanticDiagnostic] {
        guard let first = rows.firstIndex(where: { $0[field] != nil }) else { return [] }
        return rows.enumerated().filter { $1[field] == nil }.map { index, _ in
            chartFinding(.contradiction, "data[\(index)]", related: ["data[\(first)].\(field)"], "The \(thing) has no \(field), but others have one.", "Add its \(field), or leave \(field) out of all rows.")
        }
    }

    private static func unit(_ rows: [JSONValue], of field: String, _ context: JSONValue?) -> [SemanticDiagnostic] {
        guard context?["unit"] == nil, rows.contains(where: { $0[field] != nil }) else { return [] }
        return [chartFinding(.contradiction, "context.unit", related: ["data"], "The events have a \(field) without a unit.", "Name what it measures in context.unit.")]
    }

    private static func periods(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        let read = spans(rows)
        let sorted = read.spans.sorted { ($0.start, $0.index) < ($1.start, $1.index) }
        return read.found + zip(sorted, sorted.dropFirst()).compactMap { one, other in
            guard other.start < one.end else { return nil }
            return chartFinding(.contradiction, "data[\(other.index)].start", related: ["data[\(one.index)].end"], "The period starts before the one of data[\(one.index)] ends.", "Correct the days, or join the two periods.")
        }
    }

    /// A mirrored column reaches as far below zero as above it, so a value below zero would look like one above.
    private static func mirrored(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        rows.enumerated().compactMap { index, row in
            guard let value = row["value"]?.numberValue, value < 0 else { return nil }
            return chartFinding(.contradiction, "data[\(index)].value", related: ["parameters.mirrored"], "\(format(value)) is below zero, and a mirrored column can't show that.",
                                "Turn mirrored off, or give amounts from zero up.")
        }
    }

    // MARK: Distributions

    private static func distributionFindings(_ id: String, rows: [JSONValue], context: JSONValue?, parameters: JSONValue?) -> [SemanticDiagnostic]? {
        switch id {
        // Repeated observations are data; nothing else can be wrong with one.
        case "xy-scatter", "grouped-scatter", "diverging-color-scatter", "ordinal-strip-plot", "barcode-distribution", "empirical-cdf":
            return []
        case "proportional-area-bubble", "grouped-area-bubble":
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
}
