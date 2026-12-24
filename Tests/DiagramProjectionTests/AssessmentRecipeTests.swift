// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Foundation
import Testing
@testable import DiagramProjection

/// Sources of ratings, responsibilities, cycles and sensitivities.
@Suite struct AssessmentRecipeTests {
    let projector: Projector

    init() throws {
        projector = try Projector.bundled()
    }

    private func source(_ id: String, data: String? = nil, context: String? = nil, parameters: String = "{}", theme: String = "editorial") async throws -> JSONValue {
        let specimen = try #require(projector.catalog.specimen(id))
        let engine = try #require(RecipeBookTests.assessmentRecipes[id]?.first)
        let input = ProjectionInput(selector: specimen.selector, data: try data.map { try JSONValue(json: $0) } ?? specimen.example.data,
                                    context: try context.map { try JSONValue(json: $0) } ?? specimen.example.context,
                                    parameters: try JSONValue(json: parameters), theme: ["theme": theme])
        let projection = try await projector.project(input, engine: engine)
        #expect(projection.coverage == .checked, "\(id)")
        return try JSONValue(json: projection.request.source)
    }

    /// The graphic elements with a name, at any depth.
    private func named(_ value: JSONValue) -> [JSONValue] {
        if let list = value.arrayValue { return list.flatMap(named) }
        let inside = named(value["graphic"]?["elements"] ?? value["children"] ?? .array([]))
        return value["name"] == nil ? inside : [value] + inside
    }

    private func texts(_ value: JSONValue) -> [String] {
        if let list = value.arrayValue { return list.flatMap(texts) }
        return [value["style"]?["text"]?.stringValue].compactMap(\.self) + texts(value["graphic"]?["elements"] ?? value["children"] ?? .array([]))
    }

    @Test func everySettingAndThemeChangesTheDrawing() async throws {
        for id in RecipeBookTests.assessmentRecipes.keys {
            let standard = try await source(id)
            #expect(try await standard != source(id, theme: "midnight"), "\(id)")
            for (name, schema) in projector.catalog.specimen(id)?.parameters.schema["properties"]?.objectValue ?? [:] {
                let others = schema["enum"]?.arrayValue?.filter { $0 != schema["default"] } ?? schema["default"]?.boolValue.map { [.bool(!$0)] } ?? []
                for other in others {
                    #expect(try await standard != source(id, parameters: String(decoding: JSONEncoder().encode([name: other]), as: UTF8.self)), "\(id) \(name)")
                }
            }
        }
    }

    @Test func everyRatingStandsInItsCellAndGapsStayEmpty() async throws {
        let drawn = named(try await source("criteria-rating-matrix"))
        #expect(drawn.compactMap { $0["name"]?.stringValue } == [
            "Rail / Travel time: partly", "Rail / Emissions: fully", "Rail / Luggage: mostly", "Car / Travel time: mostly",
            "Car / Emissions: not", "Car / Luggage: fully", "Coach / Travel time: not", "Coach / Emissions: mostly",
        ])
        // Partly is the second of four steps: a third of the circle, from the top.
        let sector = try #require(drawn[0]["children"]?.arrayValue?.first { $0["type"]?.stringValue == "sector" }?["shape"])
        let from = try #require(sector["startAngle"]?.numberValue), to = try #require(sector["endAngle"]?.numberValue)
        #expect(abs((to - from) / (2 * .pi) - 1.0 / 3) < 1e-5)
        #expect(Set(drawn.compactMap { $0["y"]?.numberValue }).count == 3 && Set(drawn.compactMap { $0["x"]?.numberValue }).count == 3)
    }

    @Test func aTrafficLightNamesItsStep() async throws {
        let drawn = named(try await source("criteria-rating-matrix", parameters: #"{"symbol":"traffic-light"}"#))
        #expect(drawn.flatMap { $0["children"].map(texts) ?? [] } == ["partly", "fully", "mostly", "mostly", "not", "fully", "not", "mostly"])
    }

    @Test func bothPartsOfOneRoleAreDrawn() async throws {
        let drawn = named(try await source("responsibility-assignment-matrix"))
        #expect(drawn.count == 10)
        let both = drawn.filter { $0["name"]?.stringValue?.hasPrefix("Invite speakers / Organizer") == true }
        #expect(both.flatMap { $0["children"].map(texts) ?? [] } == ["R", "A"])
        #expect(both[0]["x"] != both[1]["x"] && both[0]["y"] == both[1]["y"])
    }

    @Test(arguments: ["clockwise", "counterclockwise"])
    func aCycleReturnsToItsStart(direction: String) async throws {
        let steps = (1...5).map { "S\($0)" }
        let rows = steps.reversed().map { #"{"step":"\#($0)"}"# }.joined(separator: ",")
        let drawn = try await source("process-cycle", data: "[\(rows)]", context: #"{"stepOrder":["S1","S2","S3","S4","S5"]}"#, parameters: #"{"direction":"\#(direction)"}"#)
        #expect(named(drawn).compactMap { $0["name"]?.stringValue } == steps, "the declared order, not that of the rows")
        let groups = try #require(drawn["graphic"]?["elements"]?.arrayValue)
        let turns = groups.compactMap { $0["rotation"]?.numberValue }
        let sign = direction == "clockwise" ? -1.0 : 1
        for (index, turn) in turns.enumerated() { #expect(abs(turn - sign * Double(index) * 2 * .pi / 5) < 1e-4) }
        #expect(groups.allSatisfy { group in group["children"]?.arrayValue?.contains { $0["type"]?.stringValue == "arc" } == true }, "an arrow after every step, the last one too")
    }

    @Test func barsStartAtTheBaselineAndKeepTheirInput() async throws {
        let drawn = try await source("sensitivity-tornado", data: #"[{"factor":"Rent","lowInput":"1 %","highInput":"9 %","outcomeAtLow":12,"outcomeAtHigh":18},{"factor":"Tax","outcomeAtLow":12,"outcomeAtHigh":9}]"#,
                                     context: #"{"unit":"EUR","baseline":10,"outcome":"Profit"}"#)
        let bars = try #require(drawn["data"]?["values"]?.arrayValue)
        #expect(bars.map { $0["end"]?.numberValue } == [18, 12, 12, 9], "the longer bar first, so that the shorter one stays visible")
        #expect(bars.map { $0["assumption"]?.stringValue } == ["High assumption", "Low assumption", "Low assumption", "High assumption"])
        #expect(bars.map { $0["value"]?.stringValue } == ["9 %", "1 %", "", ""])
        #expect(bars.map { $0["right"]?.boolValue } == [true, false, true, false])
        #expect(bars[1]["place"]?.numberValue == 10, "beside the baseline, not on the longer bar")
        #expect(drawn["layer"]?.arrayValue?.first?["encoding"]?["x2"]?["datum"]?.numberValue == 10)
    }

    @Test func difficultNamesStayWhole() async throws {
        let name = #"A "quoted" \\ {{ name }} 🚲"#
        let escaped = name.replacingOccurrences(of: "\"", with: "\\\"")
        let rating = try await source("criteria-rating-matrix", data: #"[{"item":"\#(escaped)","criterion":"C","rating":"x"}]"#,
                                      context: #"{"itemOrder":["\#(escaped)"],"criterionOrder":["C"],"ratingScale":["x","y"]}"#)
        #expect(texts(rating).contains(#"A "quoted" \ {{ name }} 🚲"#))
        let cycle = try await source("process-cycle", data: #"[{"step":"\#(escaped)","transition":"\#(escaped)"},{"step":"B"}]"#, context: #"{"stepOrder":["\#(escaped)","B"]}"#)
        #expect(texts(cycle).contains(#"→ A "quoted" \ {{ name }} 🚲"#))
    }
}
