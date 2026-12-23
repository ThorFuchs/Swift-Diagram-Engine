// SPDX-License-Identifier: Apache-2.0

/// The rules of the calendar profiles: dates exist and lie in the declared
/// period, and the rows are all of one kind.
extension SemanticRules {
    /// The findings for a calendar profile, or nil for any other specimen.
    static func calendarFindings(_ id: String, data: JSONValue, context: JSONValue?) -> [SemanticDiagnostic]? {
        guard id.hasPrefix("calendar."), let profile = CalendarProfile(rawValue: String(id.dropFirst("calendar.".count))) else { return nil }
        var found: [SemanticDiagnostic] = []
        let period: ClosedRange<Int>?
        if let declared = context?["period"] {
            period = profile.days(of: declared)
            if period == nil {
                found.append(SemanticDiagnostic(kind: .invalidDate, severity: .violation, path: "context.period",
                                                message: profile.periodRule, suggestion: "Correct the period."))
            }
        } else {
            period = nil
        }

        var kinds: [(kind: String, row: Int)] = []
        var perDay: [String: Int] = [:]
        for (index, row) in (data.arrayValue ?? []).enumerated() {
            let path = "data[\(index)]"
            let given = ["mark", "text"].filter { row[$0] != nil }
            let kind = given.first ?? "highlight"
            if given.count > 1 || (row["end"] != nil && !given.isEmpty) {
                found.append(SemanticDiagnostic(
                    kind: .mixedContent, severity: .violation, path: path,
                    message: "This row has \((given + (row["end"] == nil ? [] : ["end"])).joined(separator: " and ")); a row is a mark, a text, or a highlighted day or range.",
                    suggestion: "Keep one of them."))
            } else if let first = kinds.first, first.kind != kind {
                found.append(SemanticDiagnostic(
                    kind: .mixedContent, severity: .violation, path: path, related: ["data[\(first.row)]"],
                    message: "This row is a \(kind), but data[\(first.row)] is a \(first.kind); one calendar shows one kind.",
                    suggestion: "Draw them in separate calendars, or use one kind for all."))
            }
            kinds.append((kind, index))

            guard let text = row["date"]?.stringValue else { continue }
            guard let day = CivilDay.ordinal(text) else {
                found.append(noSuchDay(text, at: "\(path).date"))
                continue
            }
            var last = day
            if let end = row["end"]?.stringValue {
                guard let ordinal = CivilDay.ordinal(end) else {
                    found.append(noSuchDay(end, at: "\(path).end"))
                    continue
                }
                guard ordinal >= day else {
                    found.append(SemanticDiagnostic(kind: .invalidDate, severity: .violation, path: "\(path).end", related: ["\(path).date"],
                                                    message: "The range ends on \(end), before it starts on \(text).",
                                                    suggestion: "Swap the two dates or correct one."))
                    continue
                }
                last = ordinal
            }
            if let period, last < period.lowerBound || day > period.upperBound {
                found.append(SemanticDiagnostic(
                    kind: .outsidePeriod, severity: .violation, path: "\(path).date", related: ["context.period"],
                    message: "\(text) lies outside the period and would not be drawn.",
                    suggestion: "Remove the row, correct the date, or choose another period."))
            }
            guard kind != "highlight" else { continue }
            perDay[text, default: 0] += 1
            let limit = kind == "mark" ? 3 : profile == .dayFolio ? 3 : 2
            if perDay[text] == limit + 1 {
                found.append(SemanticDiagnostic(
                    kind: .contradiction, severity: .violation, path: path,
                    message: "\(text) has more than \(limit) \(kind == "mark" ? "marks" : "lines of text"), the most a day can show.",
                    suggestion: "Keep the \(limit) that matter most."))
            }
        }
        return found
    }

    private static func noSuchDay(_ text: String, at path: String) -> SemanticDiagnostic {
        SemanticDiagnostic(kind: .invalidDate, severity: .violation, path: path, message: "\(text) is not a day of the years 1600 to 9999.",
                           suggestion: "Correct the date.")
    }
}

/// Days of the Gregorian calendar as consecutive numbers.
enum CivilDay {
    /// The number of a day; 1970-01-01 is 0 and a Thursday.
    static func ordinal(year: Int, month: Int, day: Int) -> Int {
        // The year starts in March, so that the leap day is its last one.
        let shifted = month <= 2 ? year - 1 : year
        let era = shifted >= 0 ? shifted / 400 : (shifted - 399) / 400
        let yearOfEra = shifted - era * 400
        let dayOfYear = (153 * ((month + 9) % 12) + 2) / 5 + day - 1
        return era * 146_097 + yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear - 719_468
    }

    static func daysIn(year: Int, month: Int) -> Int {
        let next = month == 12 ? (year + 1, 1) : (year, month + 1)
        return ordinal(year: next.0, month: next.1, day: 1) - ordinal(year: year, month: month, day: 1)
    }

    /// The number of a day written as `2026-12-24`, or nil if there is none.
    static func ordinal(_ text: String) -> Int? {
        let parts = text.split(separator: "-", omittingEmptySubsequences: false).map { Int($0) }
        guard parts.count == 3, let year = parts[0], let month = parts[1], let day = parts[2], (1600...9999).contains(year),
              (1...12).contains(month), day >= 1, day <= daysIn(year: year, month: month) else { return nil }
        return ordinal(year: year, month: month, day: day)
    }

    /// The days of `count` months from a month counted from year 0.
    static func months(from first: Int, count: Int) -> ClosedRange<Int>? {
        let end = first + count
        guard first >= 1600 * 12, end <= 10_000 * 12 else { return nil }
        return ordinal(year: first / 12, month: first % 12 + 1, day: 1)...(ordinal(year: end / 12, month: end % 12 + 1, day: 1) - 1)
    }
}

/// How each calendar profile reads its period.
enum CalendarProfile: String {
    case monthGrid = "month-grid", monthFolio = "month-folio", multiMonth = "multi-month", quarter, halfYear = "half-year", year
    case dayCard = "day-card", dayFolio = "day-folio", weekStrip = "week-strip", weekGrid = "week-grid"

    var periodRule: String {
        switch self {
        case .monthGrid, .monthFolio, .quarter, .halfYear, .year: "The period has to lie in the years 1600 to 9999."
        case .multiMonth: "The period has to span 2 to 12 months, the last after the first."
        case .dayCard, .dayFolio: "The period is no day of the years 1600 to 9999."
        case .weekStrip, .weekGrid: "The period is no week of the years 1600 to 9999; not every year has a week 53."
        }
    }

    /// The days of a period, or nil if it doesn't exist. A week around a day
    /// starts where the locale says, so it is read as wide as it can be.
    func days(of period: JSONValue) -> ClosedRange<Int>? {
        switch self {
        case .monthGrid, .monthFolio:
            return Self.month(period).flatMap { CivilDay.months(from: $0, count: 1) }
        case .multiMonth:
            guard let first = Self.month(period["first"]), let last = Self.month(period["last"]), (1...11).contains(last - first) else { return nil }
            return CivilDay.months(from: first, count: last - first + 1)
        case .quarter: return Self.part(period, letter: "Q", name: "quarter", months: 3)
        case .halfYear: return Self.part(period, letter: "H", name: "half", months: 6)
        case .year: return Self.part(period, letter: nil, name: nil, months: 12)
        case .dayCard, .dayFolio:
            return period.stringValue.flatMap(CivilDay.ordinal).map { $0...$0 }
        case .weekStrip, .weekGrid:
            if let day = period["weekContaining"]?.stringValue { return CivilDay.ordinal(day).map { ($0 - 6)...($0 + 6) } }
            guard let parts = period.stringValue?.split(separator: "-"), parts.count == 2, let year = Int(parts[0]),
                  let week = Int(parts[1].dropFirst()), (1600...9999).contains(year) else { return nil }
            let first = Self.firstWeek(of: year) + (week - 1) * 7
            guard week >= 1, first < Self.firstWeek(of: year + 1) else { return nil }
            return first...(first + 6)
        }
    }

    /// The Monday of ISO week 1, the week with 4 January.
    private static func firstWeek(of year: Int) -> Int {
        let day = CivilDay.ordinal(year: year, month: 1, day: 4)
        return day - (((day + 3) % 7) + 7) % 7
    }

    /// `2026-12` as a month counted from year 0.
    private static func month(_ value: JSONValue?) -> Int? {
        guard let parts = value?.stringValue?.split(separator: "-"), parts.count == 2, let year = Int(parts[0]), let month = Int(parts[1]),
              (1...12).contains(month) else { return nil }
        return year * 12 + month - 1
    }

    /// A year, or its quarter or half, of the calendar or a fiscal year.
    private static func part(_ period: JSONValue, letter: Character?, name: String?, months: Int) -> ClosedRange<Int>? {
        var first: Int
        var number = 1
        if let text = period.stringValue {
            let parts = text.split(separator: "-")
            guard let year = parts.first.flatMap({ Int($0) }) else { return nil }
            first = year * 12
            if let letter {
                guard parts.count == 2, parts[1].first == letter, let value = Int(parts[1].dropFirst()) else { return nil }
                number = value
            }
        } else {
            guard let year = period["fiscalYear"]?.numberValue, let start = period["startMonth"]?.numberValue else { return nil }
            first = Int(year) * 12 + Int(start) - 1
            // A fiscal year from April 2026 to March 2027 is 2027 by its end.
            if period["naming"]?.stringValue != "startYear", start != 1 { first -= 12 }
            if let name {
                guard let value = period[name]?.numberValue else { return nil }
                number = Int(value)
            }
        }
        first += (number - 1) * months
        return CivilDay.months(from: first, count: months)
    }
}
