// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import DiagramProjection
import Diagrams
import Foundation
import Liquid
import Testing

/// The number rules between the catalogue's `JSONValue` (Double) and
/// Swift-Liquid 4 (`Int64` or finite Double).
@Suite struct LiquidNumberTests {
    /// Whole numbers past `Int64` are Doubles in the catalogue and reach the
    /// chart as such; Liquid's integer limit does not reject them.
    @Test(arguments: [9_007_199_254_740_992, 1e16, 9.3e18, 1e19, -1e19, 0.1])
    func catalogueNumbersPassLiquid(value: Double) async throws {
        let projector = try Projector.bundled()
        let selector = try #require(ProfileSelector("keyed-measures/bar/grouped-column"))
        let specimen = try #require(projector.catalog.specimens(for: selector).first)
        let input = ProjectionInput(
            selector: selector,
            data: .array([.object(["category": .string("North"), "segment": .string("Direct"), "value": .number(value)])]),
            context: .object(["unit": .string("count"), "categoryOrder": .array([.string("North")]),
                              "segmentOrder": .array([.string("Direct")])]),
            parameters: specimen.example.parameters)
        let source = try await projector.project(input, engine: "vega-lite").request.source
        let spec = try JSONValue(json: source)
        #expect(spec["data"]?["values"]?.arrayValue?.first?["value"] == .number(value))
    }

    /// An integer literal outside `Int64` is refused with its place instead of
    /// being rounded.
    @Test func integerPastInt64NamesItsPlace() throws {
        let error = #expect(throws: LiquidJSONError.self) {
            try LiquidValue(parsing: #"{"rows": [{"id": 123456789012345678901234567890}]}"#)
        }
        #expect(error?.pointer == "/rows/0/id")
    }
}
