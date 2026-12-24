// SPDX-License-Identifier: Apache-2.0
import Testing
@testable import DiagramCatalog

/// What the schemas can't say about long periods, hours, schedules, clocks
/// and astronomical calendars.
@Suite struct CalendarFigureRulesTests {
    let catalog: Catalog

    init() throws {
        catalog = try bundled.get()
    }

    /// A type, its rows, its period, its parameters, and the paths of the findings.
    static let cases: [(String, String, String, String, [String])] = [
        ("calendar.continuous-week-grid", #"[{"date":"2026-12-31","end":"2027-01-02"},{"date":"2026-12-30"},{"date":"2027-02-29"}]"#, #"{"first":"2026-12-31","last":"2027-03-01"}"#, "{}", ["data[1].date", "data[2].date"]),
        ("calendar.continuous-week-grid", "[]", #"{"first":"2026-12-31","last":"2026-12-30"}"#, "{}", ["context.period.last"]),
        ("calendar.multi-year", "[]", #"{"first":"2026","last":"2026"}"#, "{}", ["context.period"]),
        ("calendar.multi-year", "[]", #"{"first":"2026","last":"2031"}"#, "{}", []),
        ("calendar.year-week-grid", #"[{"date":"2026-12-28","end":"2027-01-03"}]"#, #""2026""#, "{}", ["data[0].end"]),
        ("calendar.year-day-matrix", "[]", #""1599""#, "{}", ["context.period"]),
        ("calendar.radial-year", #"[{"date":"2026-01-01","mark":"warm"},{"date":"2026-01-02"},{"date":"2026-01-03","end":"2026-01-04","mark":"warm"}]"#, #""2026""#, "{}", ["data[1]", "data[2]"]),
        ("calendar.radial-week", #"[{"date":"2026-12-14"},{"date":"2026-12-21"}]"#, #""2026-W51""#, "{}", ["data[1].date"]),
        ("calendar.radial-week", #"[{"date":"2026-12-14"}]"#, #""nominal""#, "{}", ["data"]),
        ("calendar.radial-week", "[]", #""2025-W53""#, "{}", ["context.period"]),
        ("calendar.month-list", #"[{"date":"2026-12-01","text":"a"},{"date":"2026-12-01","text":"b"},{"date":"2026-12-01","text":"c"}]"#, #""2026-12""#, "{}", ["data[2]"]),
        ("calendar.period-strip", #"[{"unit":"2026-W53","end":"2027-W01"},{"unit":"2026-12"}]"#, #"{"first":"2026-W52","last":"2027-W02"}"#, "{}", ["data[1].unit"]),
        ("calendar.period-strip", "[]", #"{"first":"2026-W52","last":"2027-01"}"#, "{}", ["context.period"]),
        ("calendar.period-strip", "[]", #"{"first":"2024-01-01","last":"2026-12-31"}"#, "{}", []),
        ("calendar.period-grid", #"[{"unit":"2027-Q1","end":"2026-Q4"}]"#, #"{"first":"2026-Q1","last":"2027-Q4"}"#, "{}", ["data[0].end"]),
        ("calendar.period-grid", "[]", #"{"first":"2020-01","last":"2025-01"}"#, "{}", ["context.period"]),
        ("calendar.period-panels", "[]", #"{"first":"2026-01","last":"2027-01"}"#, "{}", ["context.period"]),
        ("calendar.day-hour-grid", #"[{"hour":9,"end":8},{"hour":0}]"#, #""2026-02-30""#, "{}", ["context.period", "data[0].end"]),
        ("calendar.week-hour-matrix", #"[{"weekday":"monday","hour":9,"text":"a"},{"weekday":"tuesday","hour":9,"text":"a"},{"weekday":"monday","hour":9,"text":"b"}]"#, #""nominal""#, "{}", ["data[2]"]),
        ("calendar.day-agenda", #"[{"start":"09:00","end":"09:00","title":"a"},{"start":"23:00","end":"24:00","title":"b"}]"#, #""nominal""#, "{}", ["data[0].end"]),
        ("calendar.day-agenda", #"[{"start":"09:00","end":"10:00","title":"a"}]"#, #""nominal""#, #"{"hours":["09:30","18:00"]}"#, ["data[0]"]),
        ("calendar.day-agenda", "[]", #""nominal""#, #"{"hours":["09:30","10:00"]}"#, ["parameters.hours"]),
        ("calendar.multi-day-agenda", #"[{"date":"2026-12-19","start":"09:00","end":"10:00","title":"a"}]"#, #"{"first":"2026-12-16","last":"2026-12-18"}"#, "{}", ["data[0].date"]),
        ("calendar.agenda-list", #"[{"date":"2026-12-16","title":"a"},{"date":"2026-12-16","start":"09:00","title":"a"}]"#, #""2026-12-16""#, "{}", ["data[1]"]),
        ("calendar.week-timetable", #"[{"weekday":"sunday","start":"09:00","end":"10:00","title":"a"}]"#, #""nominal""#, #"{"weekdays":["monday"]}"#, ["data[0].weekday"]),
        ("clock.day-cycle", #"[{"start":"22:00","end":"06:00"},{"start":"05:00","end":"07:00"},{"start":"08:00","end":"08:00"},{"start":"09:00"},{"start":"06:00","end":"22:00"}]"#, "null", "{}", ["data[1]", "data[2].end", "data[3]"]),
        ("clock.world", #"[{"place":"a","time":"09"},{"place":"a","time":"10"}]"#, "null", "{}", ["data[1]"]),
    ]

    @Test(arguments: cases)
    func theRulesFindWhatTheSchemasMiss(id: String, data: String, period: String, parameters: String, paths: [String]) throws {
        let specimen = try #require(catalog.specimen(id))
        let context = period == "null" ? "{}" : #"{"period":\#(period)}"#
        let rows = try JSONValue(json: data), given = try JSONValue(json: context), chosen = try JSONValue(json: parameters)
        let check = catalog.checkSemantics(data: rows, context: given, parameters: chosen, for: specimen)
        #expect(check.coverage == .checked)
        #expect(check.violations.map(\.path).sorted() == paths.sorted(), "\(id): \(check.violations)")
        #expect(check.violations.allSatisfy { !$0.suggestion.isEmpty })
        // What is reported here is not an error of the schemas as well.
        #expect(catalog.validate(data: rows, context: given, parameters: chosen, for: specimen).isEmpty, "\(id)")
    }

    @Test func everyEventNamesAListedTrack() throws {
        let specimen = try #require(catalog.specimen("astronomy.month-event-agenda"))
        let check = catalog.checkSemantics(
            data: try JSONValue(json: #"[{"date":"2027-01-01","track":"moon","label":"a"},{"date":"2026-12-01","track":"sun","label":"a"}]"#),
            context: try JSONValue(json: #"{"period":"2026-12","tracks":[{"id":"moon","label":"a"},{"id":"moon","label":"b"}]}"#), for: specimen)
        #expect(check.violations.map(\.path) == ["data[0].date", "context.tracks[1]", "data[1].track"])
    }

    /// Weeks are numbered without a gap, also where a year has 53 of them.
    @Test func unitsAreConsecutive() {
        func number(_ text: String) -> Int? { CivilUnit(text)?.number }
        for (a, b) in [("2026-W53", "2027-W01"), ("2025-W52", "2026-W01"), ("2026-12", "2027-01"), ("2026-Q4", "2027-Q1"), ("2028-02-29", "2028-03-01"), ("1969-W52", "1970-W01")] {
            #expect(number(a).map { $0 + 1 } == number(b), "\(a)")
        }
        #expect(number("2025-W53") == nil && number("2026-13") == nil && number("2026-02-29") == nil)
    }
}
