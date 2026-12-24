// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Foundation
import Testing
@testable import DiagramProjection

/// Sources of maps, written from places, shapes, routes and grids.
@Suite struct MapRecipeTests {
    let projector: Projector

    init() throws {
        projector = try Projector.bundled()
    }

    private func map(_ id: String, _ engine: String = "plot", data: String? = nil, context: String? = nil, parameters: String = "{}",
                     theme: String = "editorial") async throws -> JSONValue {
        let specimen = try #require(projector.catalog.specimen(id))
        let input = ProjectionInput(selector: specimen.selector, data: try data.map { try JSONValue(json: $0) } ?? specimen.example.data,
                                    context: try context.map { try JSONValue(json: $0) } ?? specimen.example.context,
                                    parameters: try JSONValue(json: parameters), theme: ["theme": theme])
        let projection = try await projector.project(input, engine: engine)
        #expect(projection.coverage == .checked, "\(id) \(engine)")
        return try JSONValue(json: projection.request.source)
    }

    private func marks(_ map: JSONValue, _ name: String) -> [JSONValue] {
        (map["marks"]?.arrayValue ?? []).filter { $0["mark"]?.stringValue == name }
    }

    // MARK: Frame

    private func frame(_ places: (Double, Double)...) -> JSONValue {
        MapFilters.frame(around: places.map { ($0.0, $0.0, $0.1, $0.1) })
    }

    @Test func aFrameKeepsNeighboursTogether() {
        let iceland = frame((-24, 63), (-14, 67))
        #expect(iceland["lon"]?.numberValue == -19 && iceland["lat"]?.numberValue == 65)
        #expect(iceland["wide"]?.boolValue == false && iceland["crosses"]?.boolValue == false)
        // Fiji and Samoa are 10 degrees apart, not 350.
        let pacific = frame((178, -18), (-172, -14))
        #expect(pacific["lon"]?.numberValue == -177 && pacific["wide"]?.boolValue == false && pacific["crosses"]?.boolValue == true)
        #expect(frame((140, 36), (-118, 34), (0, 51), (18, -34))["wide"]?.boolValue == true)
        // One place has surroundings, and a pole has none beyond it.
        let one = frame((10, 50))
        #expect(one["west"]?.numberValue == 9 && one["north"]?.numberValue == 51)
        #expect(frame((10, 90))["north"]?.numberValue == 90)
    }

    @Test func aFrameAroundTheGlobeIsCentredOnGreenwich() {
        let world = MapFilters.frame(around: [(-180, 180, -90, 90)])
        #expect(world["lon"]?.numberValue == 0 && world["lat"]?.numberValue == 0 && world["wide"]?.boolValue == true)
        // A box inside a wider one opens no gap.
        #expect(MapFilters.frame(around: [(-180, 180, -90, 90), (0, 5, 0, 5)])["lon"]?.numberValue == 0)
    }

    // MARK: Recipes

    @Test func everyMapProjectsInEveryProjectionAndExtent() async throws {
        for (id, engines) in RecipeBookTests.mapRecipes {
            let choices = projector.catalog.specimen(id)?.parameters.schema["properties"]?["projection"]?["enum"]?.arrayValue ?? []
            #expect(choices.count == (id == "geographic-vector-arrows" ? 0 : 3))
            for engine in engines {
                var sources: Set<JSONValue> = []
                for extent in ["data", "world"] {
                    sources.insert(try await map(id, engine, parameters: #"{"extent":"\#(extent)"}"#))
                    for case .string(let choice) in choices {
                        sources.insert(try await map(id, engine, parameters: #"{"extent":"\#(extent)","projection":"\#(choice)"}"#))
                    }
                }
                // Equal areas are the default.
                #expect(sources.count == max(choices.count, 1) * 2, "\(id) \(engine)")
                if engine == "plot" {
                    #expect(try await map(id, engine) != map(id, engine, theme: "midnight"), "\(id)")
                }
            }
        }
    }

    @Test func aRingIsWrittenInOneDirection() async throws {
        let clockwise = "[[0,0],[0,2],[2,2],[2,0],[0,0]]", other = "[[0,0],[2,0],[2,2],[0,2],[0,0]]"
        var drawn: Set<JSONValue> = []
        for ring in [clockwise, other] {
            let source = try await map("region-choropleth", data: #"[{"region":"A","value":4,"geometry":{"type":"Polygon","coordinates":[\#(ring)]}}]"#)
            let shapes = try #require(marks(source, "geo").first?["data"])
            #expect(shapes["features"]?.arrayValue?[0]["properties"]?["region"] == .string("A"))
            drawn.insert(try #require(shapes["features"]?.arrayValue?[0]["geometry"]))
        }
        #expect(try drawn == [JSONValue(json: #"{"type":"MultiPolygon","coordinates":[[\#(clockwise)]]}"#)])
    }

    /// Row 0 is in the north, column 0 in the west.
    @Test func aCellLiesWhereItsRowAndColumnSay() async throws {
        let source = try await map("geographic-grid-raster",
                                   data: #"[{"column":1,"row":0,"value":7},{"column":0,"row":0,"value":1},{"column":0,"row":1,"value":2},{"column":1,"row":1,"value":3}]"#,
                                   context: #"{"coordinateSystem":"WGS84","unit":"m","grid":{"west":0,"south":40,"east":20,"north":60}}"#)
        let cell = try #require(marks(source, "geo").first?["data"]?["features"]?.arrayValue?[0]["properties"])
        #expect(cell["value"]?.numberValue == 7 && cell["lon"]?.numberValue == 15 && cell["lat"]?.numberValue == 55)
        #expect(cell["west"]?.numberValue == 10 && cell["south"]?.numberValue == 50)
    }

    @Test func aRouteFollowsItsOrderNotItsRows() async throws {
        let data = #"[{"route":"R","order":3,"lon":3,"lat":0,"value":9},{"route":"R","order":1,"lon":1,"lat":0,"value":5},{"route":"R","order":2,"lon":2,"lat":0,"value":6}]"#
        let ways = try #require(marks(try await map("geographic-valued-route", data: data, context: #"{"coordinateSystem":"WGS84","unit":"m"}"#), "link").first?["data"]?.arrayValue)
        #expect(ways.map { $0["lon1"]?.numberValue } == [1, 2] && ways.map { $0["lon2"]?.numberValue } == [2, 3])
        #expect(ways.map { $0["value"]?.numberValue } == [5, 6], "a value belongs to the way that starts at its point")
        let plain = data.replacingOccurrences(of: #","value":\d"#, with: "", options: .regularExpression)
        let inputs = try await map("geographic-route-line", "cartography", data: plain, context: #"{"coordinateSystem":"WGS84"}"#)["inputs"]
        #expect(try inputs?["route-0"]?.arrayValue?[0]["geometry"]?["coordinates"] == JSONValue(json: "[[1,0],[2,0],[3,0]]"))
    }

    @Test func anArrowPointsWhereTheAirGoes() async throws {
        let data = #"[{"lon":0,"lat":0,"direction":90,"magnitude":2},{"lon":1,"lat":0,"direction":270,"magnitude":4}]"#
        for (convention, turns) in [("towards", [90.0, 270]), ("from", [270, 90])] {
            let source = try await map("geographic-vector-arrows", data: data,
                                       context: #"{"coordinateSystem":"WGS84","magnitudeUnit":"m/s","directionConvention":"\#(convention)"}"#)
            #expect(marks(source, "vector").first?["options"]?["rotate"]?.arrayValue?.compactMap(\.numberValue) == turns)
            #expect(source["projection"]?["type"]?.stringValue == "mercator", "the projection keeps angles")
        }
    }

    @Test func outlinesAndNamesAppearOnlyWhenAsked() async throws {
        let bare = try await map("geographic-point-map", context: #"{"coordinateSystem":"WGS84"}"#, parameters: #"{"showLabels":false}"#)
        #expect(marks(bare, "geo").isEmpty && marks(bare, "text").isEmpty)
        let full = try await map("geographic-point-map")
        #expect(marks(full, "geo").count == 1 && marks(full, "text").count == 1)
    }

    @Test func aNameStaysAName() async throws {
        let name = #"</text>"{{ row }}" \ & {% raw %}"#
        let data = JSONValue.array([.object(["lon": .number(1), "lat": .number(2), "label": .string(name)])])
        let specimen = try #require(projector.catalog.specimen("geographic-point-map"))
        for engine in ["plot", "cartography"] {
            let input = ProjectionInput(selector: specimen.selector, data: data, context: specimen.example.context, parameters: nil, theme: ["theme": "editorial"])
            let source = try JSONValue(json: try await projector.project(input, engine: engine).request.source)
            let label = engine == "plot" ? marks(source, "text").first?["data"]?.arrayValue?[0]["label"] : source["inputs"]?["places"]?.arrayValue?[0]["label"]
            #expect(label == .string(name))
        }
    }

    /// A ramp needs two ends, and one value has only one.
    @Test func aSingleValueStillHasALegend() async throws {
        let data = #"[{"region":"A","value":4,"geometry":{"type":"Polygon","coordinates":[[[0,0],[0,2],[2,2],[0,0]]]}}]"#
        #expect(try await map("region-choropleth", data: data)["color"]?["domain"]?.arrayValue?.compactMap(\.numberValue) == [2, 6])
        #expect(try await map("region-choropleth")["color"]?["domain"] == nil)
    }
}
