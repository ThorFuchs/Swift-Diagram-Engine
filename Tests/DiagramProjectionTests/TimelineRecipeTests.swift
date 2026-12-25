// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Foundation
import Testing
@testable import DiagramProjection

/// Sources of events at their dates, and of amounts with a rate per period.
@Suite struct TimelineRecipeTests {
    let projector: Projector

    init() throws {
        projector = try Projector.bundled()
    }

    private func source(_ id: String, _ engine: String, data: String? = nil, context: String? = nil, parameters: String = "{}") async throws -> JSONValue {
        let specimen = try #require(projector.catalog.specimen(id))
        let input = ProjectionInput(selector: specimen.selector, data: try data.map { try JSONValue(json: $0) } ?? specimen.example.data,
                                    context: try context.map { try JSONValue(json: $0) } ?? specimen.example.context,
                                    parameters: try JSONValue(json: parameters), theme: ["theme": "editorial"])
        let projection = try await projector.project(input, engine: engine)
        #expect(projection.coverage == .checked, "\(id)")
        return try JSONValue(json: projection.request.source)
    }

    private func marks(_ plot: JSONValue, _ name: String) -> [JSONValue] {
        (plot["marks"]?.arrayValue ?? []).filter { $0["mark"]?.stringValue == name }
    }

    private static let bare = #"{"calendar":"gregorian","timeZone":"UTC"}"#

    // MARK: Events

    @Test func everyEventStandsAtItsDateInItsLane() async throws {
        let plot = try await source("dated-event-timeline", "plot")
        let events = try #require(marks(plot, "dot").first?["data"]?.arrayValue)
        #expect(events.count == 8)
        // 2024-02-12 and the first of three lanes.
        #expect(events[0]["time"]?.numberValue == 1_707_696_000_000)
        let lanes = try #require(marks(plot, "text").first?["data"]?.arrayValue)
        #expect(lanes.map { $0["lane"]?.stringValue } == ["Education", "Culture", "Health"])
        for event in events {
            #expect(event["y"]?.numberValue == lanes.first { $0["lane"] == event["lane"] }?["y"]?.numberValue)
        }
        // The area is the size.
        let shares = events.map { ($0["r"]?.numberValue ?? 0) * ($0["r"]?.numberValue ?? 0) / ($0["size"]?.numberValue ?? 1) }
        #expect((shares.max() ?? 0) - (shares.min() ?? 0) < 0.001)
        #expect(plot["caption"]?.stringValue == "Largest circle: 420 thousand euros")
        let labels = marks(plot, "text").dropFirst().flatMap { $0["data"]?.arrayValue ?? [] }
        #expect(Set(labels.compactMap { $0["label"]?.stringValue }) == Set(events.compactMap { $0["label"]?.stringValue }) && labels.count == 8)
    }

    @Test func eventsWithoutSizeOrLaneShareOneLine() async throws {
        let plot = try await source("dated-event-timeline", "plot", data: #"[{"date":"1999-12-31","label":"A"},{"date":"2000-01-01","label":"B"}]"#, context: Self.bare)
        let events = try #require(marks(plot, "dot").first?["data"]?.arrayValue)
        #expect(events[0]["y"] == events[1]["y"] && events[0]["r"] == events[1]["r"])
        #expect((events[1]["time"]?.numberValue ?? 0) - (events[0]["time"]?.numberValue ?? 0) == 86_400_000)
        #expect(marks(plot, "ruleY").first?["data"]?.arrayValue?.count == 1 && plot["caption"] == nil)
        // Dates have no hours, so the axis shows days.
        #expect(marks(plot, "axisX").first?["options"]?["ticks"]?.stringValue == "day")
    }

    @Test func everySwitchOfTheTimelineChangesTheDrawing() async throws {
        let standard = try await source("dated-event-timeline", "plot")
        for name in ["showGrid", "showLabels", "showLegend"] {
            #expect(try await source("dated-event-timeline", "plot", parameters: #"{"\#(name)":false}"#) != standard, "\(name)")
        }
    }

    /// The labels lie apart, inside the drawing and beside the circles as long as there is room.
    @Test func labelsKeepClearOfEachOther() throws {
        let rows = (1...12).map { day in
            JSONValue.object(["date": .string("2026-0\(1 + day / 4)-\(10 + day)"), "label": .string("Event number \(day)")])
        }
        let size = 12.0, width = 600.0
        let layout = try TimelineFilters.layout(rows, order: nil, width: width, height: 300, fontSize: size)
        let events = try #require(layout["events"]?.arrayValue)
        let from = try #require(layout["from"]?.numberValue), to = try #require(layout["to"]?.numberValue)
        let boxes = events.map { event -> (left: Double, right: Double, middle: Double) in
            let edge = ((event["labelTime"]?.numberValue ?? 0) - from) / (to - from) * width
            let wide = LayoutFilters.ems(event["label"]?.stringValue ?? "") * size
            let left = switch event["anchor"]?.stringValue { case "start": edge; case "end": edge - wide; default: edge - wide / 2 }
            return (left, left + wide, event["labelY"]?.numberValue ?? 0)
        }
        for (index, one) in boxes.enumerated() {
            #expect(one.left > -0.5 && one.right < width + 0.5 && one.middle > 0 && one.middle < 300)
            for other in boxes[(index + 1)...] {
                #expect(min(one.right, other.right) - max(one.left, other.left) < 0.5 || abs(one.middle - other.middle) > size)
            }
        }
        #expect(events.contains { $0["leader"]?.boolValue == true }, "a label farther away has a line to its event")
    }

    @Test func aSingleEventHasTimeAroundIt() throws {
        let layout = try TimelineFilters.layout([JSONValue(json: #"{"date":"2026-12-24","label":"A"}"#)], order: nil, width: 300, height: 100, fontSize: 12)
        let time = try #require(layout["events"]?.arrayValue?[0]["time"]?.numberValue)
        #expect((layout["from"]?.numberValue ?? .infinity) < time && (layout["to"]?.numberValue ?? 0) > time)
    }

    // MARK: Columns with a line

    @Test func eachMeasureHasItsOwnScale() async throws {
        let chart = try await source("period-column-with-line", "vega-lite",
                                     data: #"[{"period":"b","amount":7,"rate":null},{"period":"a","amount":-3,"rate":0.5},{"period":"c","amount":1,"rate":2}]"#,
                                     context: #"{"amountUnit":"t","rateUnit":"t","periodMeaning":"weeks","periodOrder":["a","b","c"]}"#)
        #expect(chart["resolve"]?["scale"]?["y"]?.stringValue == "independent")
        #expect(chart["data"]?["values"]?.arrayValue?.map { $0["amount"]?.numberValue } == [7, -3, 1])
        #expect(chart["data"]?["values"]?.arrayValue?[0]["rate"] == .null, "a gap stays a gap")
        #expect(chart["encoding"]?["x"]?["sort"]?.arrayValue?.map(\.stringValue) == ["a", "b", "c"])
        let layers = try #require(chart["layer"]?.arrayValue)
        #expect(layers.map { $0["encoding"]?["y"]?["field"]?.stringValue } == ["amount", "rate"])
        #expect(layers[1]["mark"]?["invalid"]?.stringValue == "break-paths-filter-domains")
        // Two measures of the same name stay two entries of the legend.
        #expect(chart["encoding"]?["color"]?["scale"]?["domain"]?.arrayValue?.map(\.stringValue) == ["t (left)", "t (right)"])
    }

    /// Columns are lengths, so only the line may leave zero out.
    @Test func onlyTheLineLeavesZeroOut() async throws {
        for (choice, zero) in [("zero", true), ("data", false)] {
            let layers = try await source("period-column-with-line", "vega-lite", parameters: #"{"rateAxis":"\#(choice)"}"#)["layer"]?.arrayValue ?? []
            #expect(layers.map { $0["encoding"]?["y"]?["scale"]?["zero"]?.boolValue } == [true, zero])
        }
        let bare = try await source("period-column-with-line", "vega-lite", parameters: #"{"showLegend":false}"#)
        #expect(bare["encoding"]?["color"]?["legend"] == .null)
    }
}
