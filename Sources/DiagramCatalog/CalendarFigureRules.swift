// SPDX-License-Identifier: Apache-2.0

/// The rules of long periods, hours, schedules, clocks and astronomical
/// calendars. ``CalendarProfile`` covers the calendars of a month and less.
/// A value the schemas already reject is skipped here, so nothing is reported
/// twice. Whether a drawing has room is for the engine to say.
extension SemanticRules {
    /// The findings for a type of this group, or nil for any other specimen.
    static func calendarFigureFindings(_ id: String, rows: [JSONValue], context: JSONValue?, parameters: JSONValue?) -> [SemanticDiagnostic]? {
        let period = context?["period"]
        switch id {
        case "calendar.continuous-week-grid":
            return cells(rows, "date", in: span(period, 1...1100), lines: 0)
        case "calendar.multi-year":
            return cells(rows, "date", in: days(of: span(period, 2...6)), lines: 0)
        case "calendar.year-week-grid", "calendar.year-day-matrix", "calendar.radial-year", "calendar.layered-year-wheel":
            return cells(rows, "date", in: days(of: span(period, 1...1)), lines: 0)
        case "calendar.month-list":
            return cells(rows, "date", in: days(of: span(period, 1...1)), lines: 2)
        case "calendar.radial-week":
            return week(period) + (period?.stringValue == "nominal" ? nominal(rows) : cells(rows, "date", in: weekSpan(period), lines: 0))
        case "calendar.period-strip":
            return cells(rows, "unit", in: span(period, 1...120, days: 1...1100), lines: 0)
        case "calendar.period-grid":
            return cells(rows, "unit", in: span(period, 1...60), lines: 0)
        case "calendar.period-panels":
            return cells(rows, "unit", in: span(period, 1...12), lines: 4)
        case "calendar.day-hour-grid":
            return dayOrNominal(period) + hourCells(rows, lines: 2)
        case "calendar.week-hour-matrix":
            return week(period) + hourCells(rows, lines: 1)
        case "calendar.day-agenda":
            return dayOrNominal(period) + entries(rows) + window(rows, parameters)
        case "calendar.multi-day-agenda":
            return inPeriod(rows, "date", span(period, 2...10)) + entries(rows) + window(rows, parameters)
        case "calendar.agenda-list":
            return inPeriod(rows, "date", span(period, 1...1100)) + entries(rows)
        case "calendar.week-timetable":
            return week(period) + entries(rows) + window(rows, parameters) + shownWeekdays(rows, parameters)
        case "clock.day-cycle":
            return dial(rows)
        case "clock.analog", "clock.digital":
            return []
        case "clock.world":
            return repeats(rows, by: ["place"])
        case "astronomy.annual-track-matrix", "astronomy.month-event-agenda":
            let tracks = context?["tracks"]?.arrayValue ?? []
            return inPeriod(rows, "date", days(of: span(period, 1...1))) + repeats(tracks, by: ["id"], at: "context.tracks")
                + unlisted(rows, "track", in: tracks.compactMap { $0["id"]?.stringValue }, at: "context.tracks")
        default:
            return nil
        }
    }

    // MARK: Periods

    /// A declared period in its own unit, or what is wrong with it.
    private enum Span {
        case units(CivilUnit.Kind, ClosedRange<Int>)
        /// Rows can't be placed, and the finding says why.
        case broken([SemanticDiagnostic])
    }

    private static func span(_ period: JSONValue?, _ count: ClosedRange<Int>, days: ClosedRange<Int>? = nil) -> Span {
        func broken(_ path: String, _ message: String, _ suggestion: String) -> Span {
            .broken([SemanticDiagnostic(kind: .invalidDate, severity: .violation, path: path, message: message, suggestion: suggestion)])
        }
        guard let period else { return .broken([]) }
        let single = period.stringValue
        guard let first = single ?? period["first"]?.stringValue, let last = single ?? period["last"]?.stringValue else { return .broken([]) }
        let at = single == nil ? ("context.period.first", "context.period.last") : ("context.period", "context.period")
        guard let a = CivilUnit(first) else { return broken(at.0, noUnit(first), "Correct the period.") }
        guard let b = CivilUnit(last) else { return broken(at.1, noUnit(last), "Correct the period.") }
        guard a.kind == b.kind else { return broken("context.period", "\(first) and \(last) are not of one unit.", "Write both in the same way.") }
        guard a.number <= b.number else { return broken(at.1, "The period ends with \(last), before it starts with \(first).", "Swap the two or correct one.") }
        let allowed = a.kind == .day ? days ?? count : count, units = b.number - a.number + 1
        guard allowed.contains(units) else {
            return broken("context.period", "The period has \(units) \(a.kind.rawValue)s; this type shows \(allowed.lowerBound) to \(allowed.upperBound).", "Choose another period.")
        }
        return .units(a.kind, a.number...b.number)
    }

    /// The days of a period of months or years.
    private static func days(of span: Span) -> Span {
        guard case let .units(kind, shown) = span, let months = [CivilUnit.Kind.month: 1, .year: 12][kind],
              let days = CivilDay.months(from: shown.lowerBound * months, count: shown.count * months) else { return span }
        return .units(.day, days)
    }

    private static func noUnit(_ text: String) -> String {
        "\(text) is no \(CivilUnit.kind(of: text).rawValue) of the years 1600 to 9999."
    }

    /// The days of a week. One around a day starts where the locale says, so
    /// it is read as wide as it can be.
    private static func weekSpan(_ period: JSONValue?) -> Span {
        guard let period, let days = CalendarProfile.weekGrid.days(of: period) else { return .broken([]) }
        return .units(.day, days)
    }

    private static func week(_ period: JSONValue?) -> [SemanticDiagnostic] {
        guard let period, period.stringValue != "nominal", CalendarProfile.weekGrid.days(of: period) == nil else { return [] }
        return [SemanticDiagnostic(kind: .invalidDate, severity: .violation, path: "context.period", message: CalendarProfile.weekGrid.periodRule, suggestion: "Correct the period.")]
    }

    private static func dayOrNominal(_ period: JSONValue?) -> [SemanticDiagnostic] {
        guard let text = period?.stringValue, text != "nominal", CivilDay.ordinal(text) == nil else { return [] }
        return [SemanticDiagnostic(kind: .invalidDate, severity: .violation, path: "context.period", message: noUnit(text), suggestion: "Correct the period.")]
    }

    private static func nominal(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        rows.isEmpty ? [] : [contradiction(at: "data", related: ["context.period"], "A week without dates has no place for a day.", "Name the week, or remove the rows.")]
    }

    /// The place of a row's unit, or a finding: it doesn't exist, has another
    /// unit, or lies outside the period.
    private static func place(_ row: JSONValue, _ field: String, at index: Int, _ kind: CivilUnit.Kind, _ shown: ClosedRange<Int>, _ found: inout [SemanticDiagnostic]) -> Int? {
        guard let text = row[field]?.stringValue else { return nil }
        let path = "data[\(index)].\(field)"
        func finding(_ kind: SemanticDiagnostic.Kind, _ message: String, _ suggestion: String, related: [String] = []) {
            found.append(SemanticDiagnostic(kind: kind, severity: .violation, path: path, related: related, message: message, suggestion: suggestion))
        }
        guard let unit = CivilUnit(text) else {
            finding(.invalidDate, noUnit(text), "Correct it.")
            return nil
        }
        guard unit.kind == kind else {
            finding(.contradiction, "\(text) is a \(unit.kind.rawValue), but the period has \(kind.rawValue)s.", "Write it like the period.", related: ["context.period"])
            return nil
        }
        if !shown.contains(unit.number) {
            finding(.outsidePeriod, "\(text) lies outside the period.", "Remove the row, correct it, or choose another period.", related: ["context.period"])
        }
        return unit.number
    }

    private static func inPeriod(_ rows: [JSONValue], _ field: String, _ span: Span) -> [SemanticDiagnostic] {
        switch span {
        case .broken(let found): return found
        case let .units(kind, shown):
            var found: [SemanticDiagnostic] = []
            for (index, row) in rows.enumerated() { _ = place(row, field, at: index, kind, shown, &found) }
            return found
        }
    }

    // MARK: Cells

    private static func cells(_ rows: [JSONValue], _ field: String, in span: Span, lines: Int) -> [SemanticDiagnostic] {
        var found = oneKind(rows)
        switch span {
        case .broken(let broken): found = broken + found
        case let .units(kind, shown):
            for (index, row) in rows.enumerated() {
                let first = place(row, field, at: index, kind, shown, &found), last = place(row, "end", at: index, kind, shown, &found)
                if let first, let last, last < first { found.append(backwards(index, field)) }
            }
        }
        return found + crowded(rows, by: [field], lines: lines)
    }

    private static func hourCells(_ rows: [JSONValue], lines: Int) -> [SemanticDiagnostic] {
        oneKind(rows) + rows.enumerated().compactMap { index, row in
            guard let first = row["hour"]?.numberValue, let last = row["end"]?.numberValue, last < first else { return nil }
            return backwards(index, "hour")
        } + crowded(rows, by: ["hour", "weekday"], lines: lines)
    }

    private static func backwards(_ index: Int, _ field: String) -> SemanticDiagnostic {
        SemanticDiagnostic(kind: .invalidDate, severity: .violation, path: "data[\(index)].end", related: ["data[\(index)].\(field)"],
                           message: "The range ends before it starts.", suggestion: "Swap the two or correct one.")
    }

    /// One drawing shows highlighted units, marks, or text.
    private static func oneKind(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        var first: String?
        return rows.enumerated().compactMap { index, row in
            let given = ["end", "mark", "text"].filter { row[$0] != nil }
            let kind = given.first { $0 != "end" } ?? "highlight"
            func mixed(_ message: String, _ related: [String] = []) -> SemanticDiagnostic {
                SemanticDiagnostic(kind: .mixedContent, severity: .violation, path: "data[\(index)]", related: related, message: message,
                                   suggestion: "Keep one of them, or draw them separately.")
            }
            if given.count > 1 { return mixed("This row has \(given.joined(separator: " and ")); a row is a mark, a text, or a highlight.") }
            guard let earlier = first else {
                first = kind
                return nil
            }
            return kind == earlier ? nil : mixed("This row is a \(kind), but data[0] is a \(earlier); one drawing shows one kind.", ["data[0]"])
        }
    }

    private static func crowded(_ rows: [JSONValue], by fields: [String], lines: Int) -> [SemanticDiagnostic] {
        var count: [[String]: Int] = [:]
        return rows.enumerated().compactMap { index, row in
            let isText = row["text"] != nil
            guard isText || row["mark"] != nil else { return nil }
            let key = fields.map { row[$0]?.stringValue ?? row[$0]?.numberValue.map(format) ?? "" }, limit = isText ? lines : 3
            count[key, default: 0] += 1
            guard count[key] == limit + 1 else { return nil }
            return contradiction(at: "data[\(index)]", "\(key.reversed().filter { !$0.isEmpty }.joined(separator: " ")) has more than \(limit) \(isText ? "lines of text" : "marks"), the most it can show.",
                                 "Keep the \(limit) that matter most.")
        }
    }

    // MARK: Times

    /// `09:30` in minutes from midnight; `24:00` ends the day.
    private static func minute(_ value: JSONValue?) -> Int? {
        guard let parts = value?.stringValue?.split(separator: ":"), parts.count == 2, let hour = Int(parts[0]), let minute = Int(parts[1]) else { return nil }
        return hour * 60 + minute
    }

    private static func entries(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        rows.enumerated().compactMap { index, row in
            if (row["start"] == nil) != (row["end"] == nil) {
                let missing = row["start"] == nil ? "start" : "end"
                return contradiction(at: "data[\(index)]", "The entry has no \(missing).", "Give both times, or none for the whole day.")
            }
            guard let start = minute(row["start"]), let end = minute(row["end"]), end <= start else { return nil }
            return contradiction(at: "data[\(index)].end", related: ["data[\(index)].start"], "The entry does not end after it begins.",
                                 "Correct a time; an entry past midnight is given once for each day.")
        }
    }

    private static func window(_ rows: [JSONValue], _ parameters: JSONValue?) -> [SemanticDiagnostic] {
        guard let hours = parameters?["hours"]?.arrayValue, hours.count == 2, let first = minute(hours[0]), let last = minute(hours[1]) else { return [] }
        guard last - first >= 60 else {
            return [contradiction(at: "parameters.hours", "The hours shown span less than one hour.", "Move them apart.")]
        }
        return rows.enumerated().compactMap { index, row in
            guard let start = minute(row["start"]), let end = minute(row["end"]), start < first || end > last else { return nil }
            return contradiction(at: "data[\(index)]", related: ["parameters.hours"], "The entry lies outside the hours shown.", "Show more hours, or remove the entry.")
        }
    }

    private static func shownWeekdays(_ rows: [JSONValue], _ parameters: JSONValue?) -> [SemanticDiagnostic] {
        guard let shown = parameters?["weekdays"]?.arrayValue?.compactMap(\.stringValue) else { return [] }
        return rows.enumerated().compactMap { index, row in
            guard let day = row["weekday"]?.stringValue, !shown.contains(day) else { return nil }
            return contradiction(at: "data[\(index)].weekday", related: ["parameters.weekdays"], "The timetable does not show \(day).", "Show the day, or remove the entry.")
        }
    }

    /// Spans or marks on a dial of 24 hours. A span may run through midnight.
    private static func dial(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        var taken: [(minutes: Range<Int>, row: Int)] = []
        return rows.enumerated().compactMap { index, row in
            let path = "data[\(index)]"
            if (row["end"] == nil) != (rows[0]["end"] == nil) {
                return SemanticDiagnostic(kind: .mixedContent, severity: .violation, path: path, related: ["data[0]"],
                                          message: "A dial shows spans or marks, not both.", suggestion: "Give every row an end, or none.")
            }
            guard let start = minute(row["start"]), let end = minute(row["end"]) else { return nil }
            guard start != end else { return contradiction(at: "\(path).end", "The span has no length.", "Correct a time.") }
            let pieces = end > start ? [start..<end] : [start..<1440, 0..<end]
            if let other = taken.first(where: { piece in pieces.contains { $0.overlaps(piece.minutes) } }) {
                return contradiction(at: path, related: ["data[\(other.row)]"], "The span overlaps another one.", "Move one of them.")
            }
            taken += pieces.map { ($0, index) }
            return nil
        }
    }
}

/// A day, week, month, quarter or year; the way it is written says which.
struct CivilUnit {
    enum Kind: String {
        case day, week, month, quarter, year
    }

    let kind: Kind
    /// Units of one kind have consecutive numbers.
    let number: Int

    static func kind(of text: String) -> Kind {
        text.contains("W") ? .week : text.contains("Q") ? .quarter : [10: .day, 7: .month][text.count] ?? .year
    }

    /// Nil if there is none of the years 1600 to 9999.
    init?(_ text: String) {
        kind = Self.kind(of: text)
        let parts = text.split(separator: "-")
        guard let year = parts.first.flatMap({ Int($0) }), (1600...9999).contains(year) else { return nil }
        switch kind {
        case .day:
            guard let day = CivilDay.ordinal(text) else { return nil }
            number = day
        case .week:
            guard let days = CalendarProfile.weekGrid.days(of: .string(text)) else { return nil }
            // 1970-01-05, a Monday, is day 4.
            number = Int((Double(days.lowerBound - 4) / 7).rounded(.down))
        case .month:
            guard parts.count == 2, let month = Int(parts[1]), (1...12).contains(month) else { return nil }
            number = year * 12 + month - 1
        case .quarter:
            guard parts.count == 2, let quarter = Int(parts[1].dropFirst()), (1...4).contains(quarter) else { return nil }
            number = year * 4 + quarter - 1
        case .year:
            guard parts.count == 1 else { return nil }
            number = year
        }
    }
}
