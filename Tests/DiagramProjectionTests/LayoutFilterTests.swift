// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Foundation
import Testing
@testable import DiagramProjection

/// Bins, written numbers, packed circles, and what recipes do with names.
@Suite struct LayoutFilterTests {
    @Test func bordersAreRoundAndEveryValueCounts() {
        let bins = LayoutFilters.bins(of: [0.1, 0.2, 0.3, 0.7], about: 6)
        #expect(bins.map(\.lower) == [0.1, 0.2, 0.3, 0.4, 0.5, 0.6])
        #expect(bins.last?.upper == 0.7)
        #expect(bins.map(\.count) == [1, 1, 1, 0, 0, 1], "a border counts above, the last one inside")
        #expect(LayoutFilters.bins(of: [-1200, 3400], about: 5).map(\.lower) == [-2000, -1000, 0, 1000, 2000, 3000])
        for value in [5.0, 0, -3e-7, 1e12] { #expect(LayoutFilters.bins(of: [value, value], about: 10).map(\.count).reduce(0, +) == 2, "\(value)") }
        #expect(LayoutFilters.bins(of: [], about: 10).isEmpty)
    }

    @Test func numbersKeepTheirDigits() {
        #expect(LayoutFilters.decimals(1234567.5, nil) == "1,234,567.5")
        #expect(LayoutFilters.decimals(999, 2) == "999.00")
        #expect(LayoutFilters.decimals(-1000, 0) == "\u{2212}1,000")
        #expect(LayoutFilters.decimals(-0.001, 1) == "0.0", "no minus before a zero")
        #expect(LayoutFilters.decimals(0.1, nil) == "0.1")
    }

    @Test func circlesHoldTheirPartsAndNeverOverlap() throws {
        var rows: [JSONValue] = (0..<4).map { .object(["node": .string("g\($0)")]) }
        for index in 0..<120 { rows.append(.object(["node": .string("n\(index)"), "parent": .string("g\(index % 3)"), "value": .number(Double(index * 7919 % 97 + 1))])) }
        rows[3] = .object(["node": .string("g3"), "value": .number(40)])
        let circles = LayoutFilters.pack(rows, width: 600, height: 400).map { row in
            (row, x: row["x"]!.numberValue!, y: row["y"]!.numberValue!, r: row["r"]!.numberValue!)
        }
        #expect(circles.count == rows.count)
        for (index, one) in circles.enumerated() {
            #expect(one.x - one.r >= -1e-6 && one.x + one.r <= 600 + 1e-6 && one.y - one.r >= -1e-6 && one.y + one.r <= 400 + 1e-6)
            for other in circles[..<index] {
                let distance = hypot(one.x - other.x, one.y - other.y)
                if one.0["parent"] == other.0["parent"] { #expect(distance >= one.r + other.r - 1e-6) }
                if one.0["parent"] == other.0["node"] { #expect(distance + one.r <= other.r + 1e-6) }
            }
        }
        let leaves = circles.filter { $0.0["leaf"] == .bool(true) }
        let shares = leaves.map { $0.r * $0.r / $0.0["value"]!.numberValue! }
        #expect(shares.allSatisfy { abs($0 / shares[0] - 1) < 1e-9 }, "the area follows the value")
        #expect(circles[0].0["total"]?.numberValue == rows.filter { $0["parent"] == .string("g0") }.reduce(0) { $0 + $1["value"]!.numberValue! })
    }

    /// Plot takes a column in which every value is a CSS colour as colours. A
    /// category called Red has to reach the scale all the same.
    @Test func namesAreNeverTakenForColours() async throws {
        let projector = try Projector.bundled()
        for recipe in projector.recipes.recipes where recipe.engine == "plot" {
            let specimen = try #require(projector.catalog.specimen(recipe.specimen))
            let input = ProjectionInput(selector: specimen.selector, data: specimen.example.data, context: specimen.example.context, theme: ["theme": "editorial"])
            let source = try JSONValue(json: try await projector.project(input, engine: "plot").request.source)
            for mark in source["marks"]?.arrayValue ?? [] {
                for channel in ["fill", "stroke"] {
                    guard let field = mark["options"]?[channel]?.stringValue, let value = mark["data"]?.arrayValue?.first?[field]?.stringValue else { continue }
                    // The letters of a sequence are single ones, and no colour has such a name.
                    #expect(value.hasPrefix("#") || recipe.specimen == "frequency-sequence-logo", "\(recipe.specimen): \(channel) \(field)")
                }
            }
        }
    }
}
