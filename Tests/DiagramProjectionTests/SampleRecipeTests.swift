// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Foundation
import Testing
@testable import DiagramProjection

/// Sources of observations, samples, sets and flows.
@Suite struct SampleRecipeTests {
    let projector: Projector

    init() throws {
        projector = try Projector.bundled()
    }

    private func plot(_ id: String, data: String? = nil, context: String? = nil, parameters: String = "{}", theme: String = "editorial", engine: String = "plot") async throws -> JSONValue {
        let specimen = try #require(projector.catalog.specimen(id))
        let input = ProjectionInput(selector: specimen.selector, data: try data.map { try JSONValue(json: $0) } ?? specimen.example.data,
                                    context: try context.map { try JSONValue(json: $0) } ?? specimen.example.context,
                                    parameters: try JSONValue(json: parameters), theme: ["theme": theme])
        let projection = try await projector.project(input, engine: engine)
        #expect(projection.coverage == .checked, "\(id)")
        return try JSONValue(json: projection.request.source)
    }

    private func marks(_ plot: JSONValue, _ name: String) -> [JSONValue] {
        (plot["marks"]?.arrayValue ?? []).filter { $0["mark"]?.stringValue == name }
    }

    @Test func everyExampleProjectsInBothThemesWithEveryRow() async throws {
        let derived: Set = ["raincloud-distribution", "scatterplot-matrix", "frequency-sequence-logo", "prepared-parallel-sets", "upset-intersections", "prepared-sankey",
                            "bounded-value-gauge", "chord-flow", "concentric-progress-rings", "consistent-hash-ring", "hierarchical-index-table", "liquid-fill-gauge",
                            "planar-region-map", "proportional-tile-composition", "radial-hierarchy", "weighted-packed-containment", "weighted-schematic-routes"]
        for (id, all) in RecipeBookTests.sampleRecipes {
            // A table of Swift-Composition-Graphics takes its look from the request, not from its source.
            let engines = all.filter { $0 != "composition-graphics" }
            let light = try await plot(id, engine: engines[0])
            #expect(try await light != plot(id, theme: "midnight", engine: engines[0]), "\(id)")
            if derived.contains(id) { continue }
            let rows = projector.catalog.specimen(id)?.example.data.arrayValue ?? []
            let drawn = light["marks"]?.arrayValue?.compactMap { $0["data"]?.arrayValue?.count }.max() ?? 0
            #expect(drawn == (id == "hypothetical-outcome-swarm" ? rows.count / 4 : rows.count), "\(id)")
        }
    }

    @Test func everySwitchChangesTheDrawing() async throws {
        for (id, engines) in RecipeBookTests.sampleRecipes {
            for (name, schema) in projector.catalog.specimen(id)?.parameters.schema["properties"]?.objectValue ?? [:] {
                guard let standard = schema["default"]?.boolValue else { continue }
                #expect(try await plot(id, engine: engines[0]) != plot(id, parameters: #"{"\#(name)":\#(!standard)}"#, engine: engines[0]), "\(id) \(name)")
            }
        }
    }

    // MARK: Tables

    @Test func aTableKeepsTheDigitsOfItsNumbers() async throws {
        let columns = #"{"columns":[{"name":"Same","type":"text"},{"name":"Same ","type":"number"},{"name":"Share","type":"percent"},{"name":"Fixed","type":"number","decimals":0},{"name":"Yes","type":"flag"}]}"#
        let source = try await plot("typed-data-table", data: #"[{"cells":["a \"b\"",1.2345,0.12345,1.5,true]},{"cells":["",2,null,2,false]}]"#, context: columns, engine: "composition-graphics")
        let table = try #require(source["table"])
        #expect(table["columns"]?.arrayValue?.map { $0["type"]?.stringValue } == ["text", "number", "percent", "number", "boolean"])
        #expect(table["columns"]?.arrayValue?.map { $0["decimals"]?.numberValue } == [nil, 4, 3, 0, nil])
        let rows = try #require(table["rows"]?.arrayValue)
        #expect(rows[0]["column-0"]?.stringValue == #"a "b""# && rows[0]["column-1"]?.numberValue == 1.2345 && rows[0]["column-4"]?.boolValue == true)
        #expect(rows[1]["column-0"] == .null && rows[1]["column-2"] == .null, "an empty text is a dash too")
    }

    /// Columns and rows of a group stand together, wherever their data is.
    @Test func aHierarchicalTableGathersItsGroups() async throws {
        let data = """
            [{"rowGroup":"N","row":"x","columnGroup":"1","column":"a","value":1},{"rowGroup":"S","row":"x","columnGroup":"2","column":"a","value":2},
             {"rowGroup":"N","row":"y","columnGroup":"1","column":"b","value":3},{"rowGroup":"N","row":"x","columnGroup":"2","column":"a","value":4.125}]
            """
        let table = try #require(try await plot("hierarchical-index-table", data: data, context: #"{"unit":"kg"}"#, engine: "composition-graphics")["table"])
        let columns = try #require(table["columns"]?.arrayValue)
        #expect(columns.dropFirst(2).map { [$0["group"]?.arrayValue?.first?.stringValue, $0["label"]?.stringValue] } == [["1", "a"], ["1", "b"], ["2", "a"]])
        #expect(columns.allSatisfy { $0["label"]?.stringValue?.isEmpty == false }, "the package refuses a column without a heading")
        #expect(columns[2]["decimals"]?.numberValue == 3 && table["note"]?.stringValue == "kg")
        #expect(try table["rows"] == JSONValue(json: """
            [{"group":"N","row":"x","0-0":1,"0-1":null,"1-0":4.125},{"group":"N","row":"y","0-0":null,"0-1":3,"1-0":null},
             {"group":"S","row":"x","0-0":null,"0-1":null,"1-0":2}]
            """))
    }

    /// A picture travels in the document, so no drawing loads anything.
    @Test func everyRowCarriesItsPicture() async throws {
        let context = #"{"xUnit":"m","yUnit":"m","pictures":[{"picture":"a","image":"data:image/png;base64,AAAAAAAAAAAAAAAAAAAA"},{"picture":"b","image":"data:image/png;base64,BBBBBBBBBBBBBBBBBBBB"}]}"#
        let source = try await plot("image-scatter", data: #"[{"x":1,"y":2,"asset":"b"},{"x":3,"y":-4,"asset":"a"},{"x":1,"y":2,"asset":"b"}]"#, context: context)
        let rows = try #require(marks(source, "image").first?["data"]?.arrayValue)
        #expect(rows.map { $0["image"]?.stringValue?.suffix(4) } == ["BBBB", "AAAA", "BBBB"])
        #expect(rows.map { $0["y"]?.numberValue } == [2, -4, 2])
        await #expect(throws: (any Error).self) { try await plot("image-scatter", context: #"{"xUnit":"m","yUnit":"m","pictures":[{"picture":"boat","image":"https://example.com/picture-of-a-boat.png"}]}"#) }
    }

    @Test func leavesStandInOrderAndEmptyStemsStay() async throws {
        let source = try await plot("stem-and-leaf", data: #"[{"value":3.1},{"value":1.7},{"value":1.2},{"value":1.2}]"#, context: #"{"unit":"m","leafUnit":0.1}"#)
        #expect(source["y"]?["domain"]?.arrayValue?.compactMap(\.numberValue) == [1, 2, 3])
        let leaves = try #require(marks(source, "text").first?["data"]?.arrayValue)
        #expect(leaves.map { $0["leaf"]?.stringValue } == ["2", "2", "7", "1"])
        #expect(leaves.map { $0["place"]?.numberValue } == [1, 2, 3, 1])
        #expect(source["caption"]?.stringValue == "1 | 2 = 1.2 m")
    }

    /// Each group for itself, or every cell in the colour of its most frequent group.
    @Test func hexagonsCountGroupsAloneOrTogether() async throws {
        let alone = try #require(marks(try await plot("grouped-hexbin"), "dot").first)
        let together = try #require(marks(try await plot("grouped-hexbin", parameters: #"{"count":"majority"}"#), "dot").first)
        #expect(alone["transform"]?["hexbin"]?["fill"] == nil && alone["options"]?["z"]?.stringValue == "group")
        #expect(together["transform"]?["hexbin"]?["fill"]?.stringValue == "mode" && together["options"]?["z"] == nil)
    }

    /// Each fold is the whole curve, shifted; the frame cuts it.
    @Test func foldsShiftTheCurve() async throws {
        let source = try await plot("folded-horizon-series", data: #"[{"x":2,"value":-4},{"x":1,"value":6}]"#, parameters: #"{"bandCount":2}"#)
        #expect(source["y"]?["domain"]?.arrayValue?.compactMap(\.numberValue) == [0, 3])
        let folds = marks(source, "areaY").map { $0["data"]?.arrayValue?.compactMap { $0["y"]?.numberValue } }
        #expect(folds == [[6, -4], [-6, 4], [3, -7], [-9, 1]], "above and below, first and second fold, in the order of x")
        #expect(Set(marks(source, "areaY").compactMap { $0["options"]?["fill"]?.stringValue }).count == 4)
    }

    /// The nearest site on the drawing is the nearest one in the data.
    @Test func distancesAreEquallyLongInBothDirections() async throws {
        for (width, height) in [(640.0, 360.0), (300, 700)] {
            let source = try await plot("planar-voronoi", parameters: #"{"width":\#(Int(width)),"height":\#(Int(height))}"#)
            let spans = ["x", "y"].map { axis in
                let ends = source[axis]?["domain"]?.arrayValue?.compactMap(\.numberValue) ?? []
                return ends.count == 2 ? ends[1] - ends[0] : .nan
            }
            let margins = ["marginLeft", "marginRight", "marginTop", "marginBottom"].compactMap { source[$0]?.numberValue }
            let across = spans[0] / (width - margins[0] - margins[1]), up = spans[1] / (height - margins[2] - margins[3])
            #expect(abs(across / up - 1) < 1e-9)
        }
    }

    @Test func theChosenFrameIsDrawnOnTheScaleOfAll() async throws {
        let data = #"[{"frame":4,"value":1},{"frame":7,"value":9}]"#
        let first = try await plot("hypothetical-outcome-swarm", data: data), second = try await plot("hypothetical-outcome-swarm", data: data, parameters: #"{"frameIndex":7}"#)
        #expect(marks(first, "dot").first?["data"]?.arrayValue?.first?["value"]?.numberValue == 1)
        #expect(marks(second, "dot").first?["data"]?.arrayValue?.first?["value"]?.numberValue == 9)
        #expect(first["x"] == second["x"] && second["caption"]?.stringValue?.hasSuffix("sample 2 of 2") == true)
    }

    /// More layers than palette colours still look different.
    @Test func everyLayerHasAColourOfItsOwn() async throws {
        let names = (1...8).map { "L\($0)" }
        let rows = names.flatMap { name in [1, 2].map { #"{"series":"\#(name)","x":\#($0),"value":1}"# } }
        let source = try await plot("streamgraph", data: "[\(rows.joined(separator: ","))]",
                                    context: #"{"xUnit":"a","unit":"b","seriesOrder":[\#(names.map { "\"\($0)\"" }.joined(separator: ","))]}"#)
        #expect(Set(source["color"]?["range"]?.arrayValue ?? []).count == 8)
    }

    // MARK: Sets and flows

    /// A band is as wide as its weight at every stage, and none covers another.
    @Test func bandsKeepTheirWeight() async throws {
        let rows = try #require(projector.catalog.specimen("prepared-parallel-sets")?.example.data.arrayValue)
        let bands = try #require(marks(try await plot("prepared-parallel-sets"), "areaY").first?["data"]?.arrayValue)
        #expect(bands.count == rows.count)
        var weights: [String: Double] = [:]
        for row in rows { weights[row["path"]?.stringValue ?? ""] = row["weight"]?.numberValue }
        for stage in 0...2 {
            var edge = 0.0
            for band in bands where band["stage"]?.numberValue == Double(stage) {
                let lower = try #require(band["lower"]?.numberValue), upper = try #require(band["upper"]?.numberValue)
                let weight = try #require(weights[band["path"]?.stringValue ?? ""])
                #expect(lower >= edge - 1e-9)
                #expect(abs(upper - lower - weight) < 1e-9)
                edge = upper
            }
        }
    }

    @Test func combinationsStandByCountAndTiesInOrder() async throws {
        let combinations: [(String, Int, Int, Int)] = [("p", 1, 0, 2), ("q", 0, 1, 5), ("r", 1, 1, 2)]
        var data: [String] = []
        for (name, a, b, count) in combinations {
            for (set, included) in [("A", a), ("B", b)] {
                data.append(#"{"intersection":"\#(name)","set":"\#(set)","included":\#(included),"count":\#(count)}"#)
            }
        }
        let ranked = try await plot("upset-intersections", data: "[\(data.joined(separator: ","))]")
        let bars = try #require(marks(ranked, "rect").first?["data"]?.arrayValue)
        #expect(bars.map { $0["count"]?.numberValue } == [5, 2, 2])
        let dots = try #require(marks(ranked, "dot").first?["data"]?.arrayValue)
        #expect(dots.map { $0["in"]?.boolValue } == [false, true, true, false, true, true])
        #expect(marks(ranked, "rect").last?["data"]?.arrayValue?.map { $0["size"]?.numberValue } == [4, 7])
    }

    /// The outline fills the box of its share, from the bottom to the top.
    @Test func lettersAreAsHighAsTheirShare() async throws {
        let source = try await plot("frequency-sequence-logo", data: #"[{"position":1,"symbol":"S","fraction":0.7},{"position":1,"symbol":"B","fraction":0.3},{"position":1,"symbol":"C","fraction":0}]"#,
                                    context: #"{"alphabet":["B","C","S"],"positionLabel":"position"}"#)
        let letters = try #require(marks(source, "geo").first?["data"]?.arrayValue)
        #expect(letters.map { $0["symbol"]?.stringValue } == ["B", "S"])
        let heights = letters.map { letter in
            let points = letter["geometry"]?["coordinates"]?.arrayValue?.flatMap { $0.arrayValue?.first?.arrayValue ?? [] } ?? []
            return points.compactMap { $0.arrayValue?.last?.numberValue }
        }
        #expect(abs(heights[0].min()!) < 1e-9 && abs(heights[0].max()! - 0.3) < 1e-9)
        #expect(abs(heights[1].min()! - 0.3) < 1e-9 && abs(heights[1].max()! - 1) < 1e-9)
    }

    /// Strokes that turn the other way would cut holes where they overlap.
    @Test func everyLetterIsDrawnInOneDirection() throws {
        for scalar in UnicodeScalar("A").value...UnicodeScalar("Z").value {
            let strokes = try #require(SampleFilters.strokes(String(UnicodeScalar(scalar)!)))
            let heights = strokes.joined().map(\.y)
            #expect(abs(heights.min()!) < 1e-9 && abs(heights.max()! - 1) < 1e-9, "\(scalar)")
            for stroke in strokes {
                var area = 0.0
                for (a, b) in zip(stroke, stroke.dropFirst() + stroke.prefix(1)) { area += a.x * b.y - b.x * a.y }
                #expect(area > 0)
                #expect(stroke.allSatisfy { (-1e-9...1 + 1e-9).contains($0.x) && (-1e-9...1 + 1e-9).contains($0.y) })
            }
        }
        #expect(SampleFilters.strokes("é") == nil)
    }

    @Test func aCloudHoldsTheWholeSample() {
        let values = [1.0, 2, 2, 3, 7]
        let curve = SampleFilters.density(of: values, from: -10, to: 18, bandwidth: nil)
        #expect(abs(curve.reduce(0) { $0 + $1.density } * 28 / 120 - 1) < 1e-3)
        #expect([0, 0.25, 0.5, 0.75, 1].map { SampleFilters.quantile($0, of: values) } == [1, 2, 2, 3, 7])
        #expect(SampleFilters.quantile(0.5, of: [4, 1]) == 2.5)
        // The interquartile range is zero, so the standard deviation decides.
        #expect(SampleFilters.silverman([5, 5, 5, 5, 9]) > 0)
    }

    @Test func namesReachTheDrawingAsTheyAre() async throws {
        let name = #"},] "{{ x }}" <b>"#, text = try String(decoding: JSONEncoder().encode(name), as: UTF8.self)
        let flow = try await plot("prepared-sankey", data: "[{\"source\":\(text),\"target\":\"B\",\"weight\":0.1},{\"source\":\(text),\"target\":\"C\",\"weight\":0.2}]", engine: "echarts")
        let nodes = try #require(flow["series"]?.arrayValue?.first?["data"]?.arrayValue)
        #expect(nodes.map { $0["name"]?.stringValue } == [name, "B", "C"])
        #expect(nodes[0]["label"]?["formatter"]?.stringValue == "{b} 0.3")
        let matrix = try await plot("scatterplot-matrix", data: "[{\"id\":\"a\",\"dimension\":\(text),\"value\":1},{\"id\":\"b\",\"dimension\":\(text),\"value\":2},{\"id\":\"b\",\"dimension\":\"Q\",\"value\":1},{\"id\":\"a\",\"dimension\":\"Q\",\"value\":5}]")
        let dots = try #require(marks(matrix, "dot").first?["data"]?.arrayValue)
        #expect(dots.map { $0["column"]?.stringValue } == ["Q", "Q", name, name])
        #expect(dots.map { $0["x"]?.numberValue } == [1, 0, 0, 1] && dots.map { $0["y"]?.numberValue } == [0, 1, 1, 0], "rows are joined by observation")
    }
}
