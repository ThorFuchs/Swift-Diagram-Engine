// SPDX-License-Identifier: Apache-2.0
import Foundation
import Testing
@testable import DiagramCatalog

/// What the schemas can't say about colours and calendars.
@Suite struct ColorAndCalendarRulesTests {
    typealias Kind = SemanticDiagnostic.Kind
    let catalog: Catalog

    init() throws {
        catalog = try bundled.get()
    }

    func kinds(_ id: String, _ data: String?, context: String? = nil, parameters: String? = nil) throws -> [Kind] {
        let specimen = try #require(catalog.specimen(id))
        let check = catalog.checkSemantics(
            data: try data.map { try JSONValue(json: $0) } ?? specimen.example.data,
            context: try context.map { try JSONValue(json: $0) } ?? specimen.example.context,
            parameters: try parameters.map { try JSONValue(json: $0) } ?? specimen.example.parameters, for: specimen)
        #expect(check.coverage == .checked)
        #expect(check.missingInformation.isEmpty && check.violations.allSatisfy { !$0.path.isEmpty && !$0.suggestion.isEmpty })
        return check.violations.map(\.kind)
    }

    @Test func theExamplesFollowTheirRules() throws {
        let checked = catalog.specimens.filter { ["color-graphics", "temporal-graphics"].contains($0.implementation.engine) }
        #expect(checked.count == 25 + 23)
        for specimen in checked { #expect(try kinds(specimen.id, nil) == [], "\(specimen.id)") }
    }

    // MARK: Colours

    static let colours: [(String, String?, String?, String?, [Kind])] = [
        ("color-palette", ##"[{"name":"A","color":"#000000","group":"X"},{"name":"B","color":"#000000"}]"##, "{}", "{}", [.contradiction]),
        ("color-palette", ##"[{"name":"A","color":"#000000"}]"##, "{}", #"{"layout":"groups"}"#, [.contradiction]),
        ("color-palette", ##"[{"name":"A","color":"#000000","group":"X"}]"##, #"{"groupOrder":["Y"]}"#, "{}", [.outsideDomain, .emptySegment]),
        ("color-palette", ##"[{"name":"A","color":"#000000"},{"name":"A","color":"#000000"}]"##, "{}", "{}", []),
        ("color-role-board", ##"[{"role":"A","color":"#000000"},{"role":"A","color":null}]"##, "{}", nil, [.duplicateKey]),
        ("color-role-board", ##"[{"role":"A","color":"#000000"}]"##, #"{"pairs":[{"foreground":"A","background":"B"}]}"#, nil, [.unknownReference]),
        ("color-role-board", ##"[{"role":"A","color":"#000000"}]"##, #"{"pairs":[{"foreground":"A","background":"A"}]}"#, nil, [.contradiction]),
        ("color-theme-matrix", ##"[{"role":"A","mode":"L","color":"#000000"}]"##, #"{"roleOrder":["A"],"modeOrder":["L","D"]}"#, nil, [.missingPair]),
        ("direct-color-grid", ##"[{"row":"A","column":"1","color":null},{"row":"A","column":"1","color":null}]"##,
         #"{"rowOrder":["A"],"columnOrder":["1"]}"#, nil, [.duplicateKey]),
        ("direct-color-grid", ##"[{"row":"A","column":"1","color":null},{"row":"B","column":"1","color":null}]"##,
         #"{"rowOrder":["A"],"columnOrder":["1"]}"#, nil, [.outsideDomain]),
        ("color-proportion-strip", nil, #"{"whole":90,"basis":"x"}"#, nil, [.exceedsWhole]),
        ("color-proportion-strip", ##"[{"name":"A","color":"#000000","weight":0.1},{"name":"B","color":"#000000","weight":0.2}]"##,
         #"{"whole":0.3,"basis":"x"}"#, nil, []),
        ("color-gradient-bar", ##"[{"position":0,"color":"#000000"},{"position":0.9,"color":"#000000"}]"##, nil, nil, [.incompleteRange]),
        ("color-gradient-bar", ##"[{"position":0,"color":"#000000"},{"position":0,"color":"#000000"},{"position":1,"color":"#000000"}]"##, nil, nil, [.outOfOrder]),
        ("color-gradient-bar", nil, nil, #"{"tickPositions":[0.5,0.2]}"#, [.outOfOrder]),
        ("color-gradient-samples", nil, nil, #"{"samplePositions":[0,0]}"#, [.outOfOrder]),
        ("color-tone-scale", ##"[{"index":2,"color":"#000000"},{"index":1,"color":"#000000"}]"##, nil, nil, [.outOfOrder]),
        ("color-hue-wheel", nil, #"{"relations":[{"from":"Teal","to":"Pink","label":"x"}]}"#, nil, [.unknownReference]),
        ("color-hue-spectrum", #"{"startHue":0,"spanDegrees":0,"saturation":1,"lightness":0.5}"#, nil, #"{"sampleCount":3}"#, [.contradiction]),
        ("color-hue-spectrum", nil, nil, #"{"layout":"swatchStrip"}"#, [.contradiction]),
        ("image-palette", ##"{"pixels":[["#000000","#000000"],["#000000"]]}"##, nil, "{}", [.contradiction]),
        ("image-palette", nil, nil, #"{"region":{"x":5,"y":0,"width":2,"height":1}}"#, [.contradiction]),
        ("color-contrast-matrix", ##"[{"name":"A","color":"#000000","use":"foreground"}]"##, nil, "{}", [.emptySegment]),
        ("color-vision-preview", ##"[{"name":"A","color":"#000000"},{"name":"A","color":"#111111"}]"##, nil, nil, [.duplicateKey]),
    ]

    @Test(arguments: colours.indices)
    func coloursContradictTheirType(index: Int) throws {
        let (id, data, context, parameters, expected) = Self.colours[index]
        #expect(try kinds(id, data, context: context, parameters: parameters) == expected, "\(id) \(index)")
    }

    @Test func tooManyPairsAreCounted() throws {
        func rows(_ count: Int) -> String {
            "[" + (0..<count).flatMap { index in
                ["foreground", "background"].map { ##"{"name":"\##(index)","color":"#000000","use":"\##($0)"}"## }
            }.joined(separator: ",") + "]"
        }
        #expect(try kinds("color-contrast-matrix", rows(8)) == [])
        #expect(try kinds("color-contrast-matrix", rows(9)) == [.gridTooLarge])
        #expect(try kinds("color-contrast-matrix", rows(4), parameters: #"{"layout":"pairCards"}"#) == [.gridTooLarge])
    }

    // MARK: Calendars

    static let calendars: [(String, String, String, [Kind])] = [
        ("month-grid", #"[{"date":"2026-02-29"}]"#, #""2026-02""#, [.invalidDate]),
        ("month-grid", #"[{"date":"2028-02-29"}]"#, #""2028-02""#, []),
        ("month-grid", #"[{"date":"2027-01-01"}]"#, #""2026-12""#, [.outsidePeriod]),
        ("month-grid", #"[{"date":"2026-12-30","end":"2027-01-03"}]"#, #""2026-12""#, []),
        ("month-grid", #"[{"date":"2026-12-30","end":"2026-12-29"}]"#, #""2026-12""#, [.invalidDate]),
        ("month-grid", #"[{"date":"2026-12-01"},{"date":"2026-12-02","mark":"warm"}]"#, #""2026-12""#, [.mixedContent]),
        ("month-folio", #"[{"date":"2026-12-01","mark":"warm","text":"A"}]"#, #""2026-12""#, [.mixedContent]),
        ("month-folio", #"[{"date":"2026-12-01","text":"A"},{"date":"2026-12-01","text":"B"},{"date":"2026-12-01","text":"C"}]"#, #""2026-12""#, [.contradiction]),
        ("day-folio", #"[{"date":"2026-12-01","text":"A"},{"date":"2026-12-01","text":"B"},{"date":"2026-12-01","text":"C"}]"#, #""2026-12-01""#, []),
        ("multi-month", "[]", #"{"first":"2026-12","last":"2026-12"}"#, [.invalidDate]),
        ("multi-month", #"[{"date":"2027-11-30"}]"#, #"{"first":"2026-12","last":"2027-11"}"#, []),
        ("quarter", #"[{"date":"2026-10-01"},{"date":"2026-12-31"}]"#, #""2026-Q4""#, []),
        ("quarter", #"[{"date":"2026-09-30"}]"#, #""2026-Q4""#, [.outsidePeriod]),
        // Named after its end, fiscal year 2027 from April runs to March 2027.
        ("quarter", #"[{"date":"2027-01-01"},{"date":"2027-03-31"}]"#, #"{"fiscalYear":2027,"startMonth":4,"quarter":4}"#, []),
        ("quarter", #"[{"date":"2028-01-01"},{"date":"2028-03-31"}]"#, #"{"fiscalYear":2027,"startMonth":4,"naming":"startYear","quarter":4}"#, []),
        ("half-year", #"[{"date":"2026-07-01"},{"date":"2026-06-30"}]"#, #""2026-H2""#, [.outsidePeriod]),
        ("year", #"[{"date":"2026-04-01"},{"date":"2027-03-31"},{"date":"2027-04-01"}]"#, #"{"fiscalYear":2027,"startMonth":4}"#, [.outsidePeriod]),
        ("year", #"[{"date":"2027-01-01"}]"#, #"{"fiscalYear":2027,"startMonth":1}"#, []),
        ("week-strip", #"[{"date":"2026-12-28"},{"date":"2027-01-03"},{"date":"2027-01-04"}]"#, #""2026-W53""#, [.outsidePeriod]),
        ("week-strip", "[]", #""2027-W53""#, [.invalidDate]),
        ("week-grid", #"[{"date":"2026-12-13"}]"#, #"{"weekContaining":"2026-12-16"}"#, []),
        ("day-card", "[]", #""2026-02-29""#, [.invalidDate]),
    ]

    @Test(arguments: calendars.indices)
    func calendarsKeepToTheirPeriod(index: Int) throws {
        let (profile, data, period, expected) = Self.calendars[index]
        #expect(try kinds("calendar.\(profile)", data, context: #"{"period":\#(period)}"#) == expected, "\(profile) \(index)")
    }

    /// The day arithmetic against Foundation's ISO calendar.
    @Test func daysAndWeeksAgreeWithFoundation() throws {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 0))
        for ordinal in stride(from: -40_000, through: 60_000, by: 13) {
            let date = Date(timeIntervalSince1970: Double(ordinal) * 86_400)
            let parts = calendar.dateComponents([.year, .month, .day, .weekOfYear, .yearForWeekOfYear], from: date)
            #expect(CivilDay.ordinal(year: parts.year!, month: parts.month!, day: parts.day!) == ordinal)
            let week = String(format: "%04d-W%02d", parts.yearForWeekOfYear!, parts.weekOfYear!)
            #expect(CalendarProfile.weekGrid.days(of: .string(week))?.contains(ordinal) == true, "\(week)")
        }
    }
}
