// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Foundation
import Testing
@testable import DiagramProjection

/// Plot sources of observations and samples in a plane.
@Suite struct SampleRecipeTests {
    let projector: Projector

    init() throws {
        projector = try Projector.bundled()
    }

    private func plot(_ id: String, data: String? = nil, context: String? = nil, parameters: String = "{}", theme: String = "editorial") async throws -> JSONValue {
        let specimen = try #require(projector.catalog.specimen(id))
        let input = ProjectionInput(selector: specimen.selector, data: try data.map { try JSONValue(json: $0) } ?? specimen.example.data,
                                    context: try context.map { try JSONValue(json: $0) } ?? specimen.example.context,
                                    parameters: try JSONValue(json: parameters), theme: ["theme": theme])
        let projection = try await projector.project(input, engine: "plot")
        #expect(projection.coverage == .checked, "\(id)")
        return try JSONValue(json: projection.request.source)
    }

    private func marks(_ plot: JSONValue, _ name: String) -> [JSONValue] {
        (plot["marks"]?.arrayValue ?? []).filter { $0["mark"]?.stringValue == name }
    }

    @Test func everyExampleProjectsInBothThemesWithEveryRow() async throws {
        for id in RecipeBookTests.sampleRecipes.keys {
            let light = try await plot(id)
            #expect(try await light != plot(id, theme: "midnight"), "\(id)")
            let rows = projector.catalog.specimen(id)?.example.data.arrayValue ?? []
            let drawn = light["marks"]?.arrayValue?.compactMap { $0["data"]?.arrayValue?.count }.max() ?? 0
            #expect(drawn == (id == "hypothetical-outcome-swarm" ? rows.count / 4 : rows.count), "\(id)")
        }
    }

    @Test func everySwitchChangesTheDrawing() async throws {
        for id in RecipeBookTests.sampleRecipes.keys {
            for (name, schema) in projector.catalog.specimen(id)?.parameters.schema["properties"]?.objectValue ?? [:] {
                guard let standard = schema["default"]?.boolValue else { continue }
                #expect(try await plot(id) != plot(id, parameters: #"{"\#(name)":\#(!standard)}"#), "\(id) \(name)")
            }
        }
    }

    @Test func leavesStandInOrderAndEmptyStemsStay() async throws {
        let source = try await plot("stem-and-leaf", data: #"[{"stem":3,"leaf":1},{"stem":1,"leaf":7},{"stem":1,"leaf":2},{"stem":1,"leaf":2}]"#, context: #"{"unit":"m","leafUnit":0.1}"#)
        #expect(source["y"]?["domain"]?.arrayValue?.compactMap(\.numberValue) == [1, 2, 3])
        let leaves = try #require(marks(source, "text").first?["data"]?.arrayValue)
        #expect(leaves.map { $0["leaf"]?.stringValue } == ["2", "2", "7", "1"])
        #expect(leaves.map { $0["place"]?.numberValue } == [1, 2, 3, 1])
        #expect(source["caption"]?.stringValue == "1 | 2 = 1.2 m")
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
        let rows = names.flatMap { name in [1, 2].map { #"{"series":"\#(name)","x":\#($0),"y":1}"# } }
        let source = try await plot("wiggle-streamgraph", data: "[\(rows.joined(separator: ","))]",
                                    context: #"{"xUnit":"a","yUnit":"b","seriesOrder":[\#(names.map { "\"\($0)\"" }.joined(separator: ","))]}"#)
        #expect(Set(source["color"]?["range"]?.arrayValue ?? []).count == 8)
    }
}
