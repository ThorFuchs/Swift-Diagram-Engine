// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Foundation
import Liquid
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

    /// A colour that is written into a map wins over the document style, so a recipe writes only those of the theme.
    @Test func cartographyMapsHaveOnlyColoursOfTheTheme() async throws {
        let specimens = projector.catalog.specimens.filter { projector.recipes.recipe(specimen: $0.id, engine: "cartography") != nil }
        #expect(!specimens.isEmpty)
        for theme in ["editorial", "midnight"] {
            let roles = try projector.roles(theme: ["theme": theme])
            let allowed = Set((roles.palette + [roles.labelColor, roles.background]).map { $0.uppercased() })
            for specimen in specimens {
                let input = ProjectionInput(selector: specimen.selector, data: specimen.example.data, context: specimen.example.context,
                                            parameters: specimen.example.parameters, theme: ["theme": theme])
                let request = try await projector.project(input, engine: "cartography").request
                #expect(request.style?.background != nil && request.appearance == (theme == "midnight" ? .dark : .light))
                let colours = Set(request.source.matches(of: /"(#[0-9A-Fa-f]{6})"/).map { $0.output.1.uppercased() })
                #expect(colours.isSubset(of: allowed), "\(specimen.id), \(theme): \(colours.subtracting(allowed))")
            }
        }
    }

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

    @Test func aFlowRunsFromItsOriginAsWideAsItsValue() async throws {
        let data = #"[{"origin":"A","destination":"B","value":5},{"origin":"B","destination":"A","value":20},{"origin":"A","destination":"C","value":0}]"#
        let context = #"{"coordinateSystem":"WGS84","unit":"t","places":[{"place":"A","lon":1,"lat":10},{"place":"B","lon":2,"lat":20},{"place":"C","lon":3,"lat":30}]}"#
        let source = try await map("geographic-flow-map", data: data, context: context)
        let arrows = marks(source, "arrow")
        // The widest comes first, and nothing is drawn where nothing moves.
        let rows = arrows.compactMap { $0["data"]?.arrayValue?[0] }
        #expect(rows.map { $0["value"]?.numberValue } == [20, 5])
        #expect(rows.map { $0["lat1"]?.numberValue } == [20, 10] && rows.map { $0["lat2"]?.numberValue } == [10, 20])
        #expect(rows.map { $0["lon1"]?.numberValue } == [2, 1] && rows.map { $0["lon2"]?.numberValue } == [1, 2])
        let widths = arrows.compactMap { $0["options"]?["strokeWidth"]?.numberValue }
        #expect(widths.count == 2 && abs(widths[0] / widths[1] - 4) < 1e-9)
        #expect(source["caption"]?.stringValue == "Widest arrow: 20 t")
        // A name stands on the side where no arrow arrives: B and C above, A below.
        #expect(marks(source, "text").map { $0["data"]?.arrayValue?.map { $0["place"]?.stringValue } } == [["B", "C"], ["A"]])
        #expect(marks(try await map("geographic-flow-map", data: data, context: context, parameters: #"{"showLabels":false}"#), "text").isEmpty)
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

    // MARK: Maps of Swift-Cartography

    private let wgs84 = #""coordinateSystem":"WGS84""#

    /// The package takes a grid as its values alone, from north-west to south-east.
    @Test(arguments: ["geographic-grid-raster", "geographic-grid-contours"]) func aGridIsWrittenRowByRow(id: String) async throws {
        let cells = (0..<4).flatMap { row in (0..<12).map { (column: $0, row: row) } }
        // 5 and 48 have no common divisor, so this visits every cell once.
        let rows = cells.indices.map { cells[$0 * 5 % cells.count] }.map { #"{"column":\#($0.column),"row":\#($0.row),"value":\#($0.row * 12 + $0.column)}"# }
        let source = try await map(id, "cartography", data: "[\(rows.joined(separator: ","))]",
                                   context: #"{\#(wgs84),"unit":"m","grid":{"west":0,"south":40,"east":24,"north":60}}"#)
        #expect(source["data"]?["columns"]?.numberValue == 12 && source["data"]?["rows"]?.numberValue == 4)
        #expect(source["data"]?["values"]?.arrayValue?.compactMap(\.numberValue) == (0..<48).map(Double.init))
    }

    @Test func cartographyArrowsPointWhereTheAirGoes() async throws {
        let data = #"[{"lon":0,"lat":0,"direction":90,"magnitude":2},{"lon":1,"lat":0,"direction":270,"magnitude":4}]"#
        for (convention, bearings) in [("towards", [90.0, 270]), ("from", [270, 90])] {
            let source = try await map("geographic-vector-arrows", "cartography", data: data,
                                       context: #"{\#(wgs84),"magnitudeUnit":"m/s","directionConvention":"\#(convention)"}"#)
            #expect(source["data"]?["rows"]?.arrayValue?.compactMap { $0["direction"]?.numberValue } == bearings, "\(convention)")
        }
    }

    /// A place inside the largest part of a region, also when the region is hollow or lies in parts.
    @Test func aNameStandsInsideItsRegion() async throws {
        let ring = #"[[0,0],[10,0],[10,10],[0,10],[0,0]]"#, hole = #"[[1,1],[1,9],[9,9],[9,1],[1,1]]"#, islet = #"[[20,0],[21,0],[21,1],[20,1],[20,0]]"#
        let place = try await filtered(#"{"geometry":{"type":"MultiPolygon","coordinates":[[\#(islet)],[\#(ring),\#(hole)]]}}"#, "geo_inside")
        let lon = try #require(place["lon"]?.numberValue), lat = try #require(place["lat"]?.numberValue)
        #expect((0...10).contains(lon) && (0...10).contains(lat))
        #expect(!((1...9).contains(lon) && (1...9).contains(lat)), "not in the hole")
        // A crescent does not hold its own middle.
        let bay = try await filtered(#"{"geometry":{"type":"Polygon","coordinates":[[[0,0],[10,0],[10,10],[9,10],[9,1],[1,1],[1,10],[0,10],[0,0]]]}}"#, "geo_inside")
        let x = try #require(bay["lon"]?.numberValue), y = try #require(bay["lat"]?.numberValue)
        #expect(x < 1 || x > 9 || y < 1)
    }

    /// The package measures in kilometres; other units and bare maps are drawn from places and circles.
    @Test func distancesAreInTheUnitOfTheDocument() async throws {
        let data = #"[{"label":"Oslo","lon":10.75,"lat":59.91}]"#
        func drawing(_ unit: String, _ parameters: String = "{}", rings: String = #","rings":[500,1000]"#) async throws -> String {
            let source = try await map("geographic-centered-distance-map", "cartography", data: data,
                                       context: #"{\#(wgs84),"center":{"label":"Zurich","lon":8.54,"lat":47.37},"unit":"\#(unit)"\#(rings)}"#, parameters: parameters)
            return try JSONFilter.encode(Projector.liquid(source))
        }
        #expect(try await drawing("km").contains("distanceRings"))
        let miles = try await drawing("mi")
        #expect(!miles.contains("distanceRings") && miles.contains("Oslo, 871 mi") && miles.contains("1,000 mi"))
        #expect(try await drawing("km", #"{"showDistances":false}"#).contains("Oslo, ") == false)
        #expect(try await drawing("km", rings: "").contains("Oslo, 1,402 km"))
    }

    @Test func outlinesAndNamesAppearOnlyWhenAsked() async throws {
        let bare = try await map("geographic-point-map", context: #"{"coordinateSystem":"WGS84"}"#, parameters: #"{"showLabels":false}"#)
        #expect(marks(bare, "geo").isEmpty && marks(bare, "text").isEmpty)
        let full = try await map("geographic-point-map")
        #expect(marks(full, "geo").count == 1 && marks(full, "text").count == 1)
    }

    /// Swift-Cartography takes author lines but no areas, so every ring is a closed line. Without outlines nothing is added.
    @Test(arguments: ["geographic-density-contours", "geographic-hexbin", "geographic-bounding-boxes", "geographic-grid-contours", "geographic-grid-raster",
                      "projected-voronoi-map", "geographic-valued-route", "geographic-vector-arrows", "geographic-point-map", "geographic-route-line",
                      "geographic-spike-map", "proportional-symbol-map", "geographic-graticule-map", "geographic-centered-distance-map"])
    func outlinesAreAuthorLinesOfCartography(id: String) async throws {
        let specimen = try #require(projector.catalog.specimen(id))
        func source(_ outlines: String?) async throws -> JSONValue {
            var context = specimen.example.context?.objectValue ?? [:]
            context["outlines"] = try outlines.map { try JSONValue(json: $0) }
            let input = ProjectionInput(selector: specimen.selector, data: specimen.example.data, context: .object(context), parameters: nil, theme: ["theme": "editorial"])
            return try JSONValue(json: try await projector.project(input, engine: "cartography").request.source)
        }
        func layers(_ map: JSONValue) -> [String] { map["layers"]?.arrayValue?.compactMap { $0["id"]?.stringValue } ?? [] }
        let bare = try await source(nil)
        #expect(!layers(bare).contains("outlines") && bare["inputs"]?["outlines"] == nil)
        let island = "[[1.123456789012345,2],[1,4],[3,4],[1.123456789012345,2]]", hole = "[[1.5,3],[1.6,3.5],[1.9,3.5],[1.5,3]]"
        let drawn = try await source(#"[{"place":"A","geometry":{"type":"Polygon","coordinates":[\#(island),\#(hole)]}},{"geometry":{"type":"MultiPolygon","coordinates":[[\#(hole)]]}}]"#)
        #expect(layers(drawn).filter { $0 != "outlines" } == layers(bare))
        let lines = try #require(drawn["inputs"]?["outlines"]?.arrayValue)
        #expect(lines.compactMap { $0["id"]?.stringValue } == ["outline-0-0", "outline-0-1", "outline-1-0"])
        #expect(try lines.map { $0["geometry"]?["coordinates"] } == [island, hole, hole].map { try JSONValue(json: $0) })
    }

    /// A shape that was split at the 180th meridian, or that reaches a pole, has no border there.
    @Test func aCutIsNoBorder() async throws {
        let lines = try await filtered(#"[{"geometry":{"type":"Polygon","coordinates":[[[180,-90],[180,-70],[170,-60],[160,-70],[160,-90],[180,-90]]]}}]"#, "geo_outlines")
        #expect(try lines.arrayValue?.map { $0["geometry"]?["coordinates"] } == [JSONValue(json: "[[180,-70],[170,-60],[160,-70],[160,-90]]")])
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

    // MARK: Reference maps

    private func filtered(_ value: String, _ expression: String, center: String = "null") async throws -> JSONValue {
        let liquid = try LiquidEngine(filters: [JSONFilter.filter] + MapFilters.all, strictFilters: true)
        let values: LiquidObject = ["value": try Projector.liquid(JSONValue(json: value)), "center": try Projector.liquid(JSONValue(json: center))]
        return try JSONValue(json: try await liquid.render(LiquidTemplate("{{ value | \(expression) | to_json }}"), context: values))
    }

    @Test(arguments: [
        // A window keeps its edges, and may cross the 180th meridian.
        (#"{"west":170,"south":-30,"east":-150,"north":10}"#, #"{"west":170,"south":-30,"east":-150,"north":10,"lon":-170,"lat":-10,"wide":false,"crosses":true,"world":false}"#),
        (#"{"west":-180,"south":-90,"east":180,"north":90}"#, #"{"west":-180,"south":-90,"east":180,"north":90,"lon":0,"lat":0,"wide":true,"crosses":false,"world":true}"#),
        // A cap has the pole in its middle; elsewhere, an edge at a pole would be a point.
        (#"{"west":-180,"south":60,"east":180,"north":90}"#, #"{"west":-180,"south":60,"east":180,"north":90,"lon":0,"lat":90,"wide":false,"crosses":false,"world":false}"#),
        (#"{"west":-20,"south":-90,"east":170,"north":-50}"#, #"{"west":-20,"south":-89.9,"east":170,"north":-50,"lon":75,"lat":-69.95,"wide":true,"crosses":false,"world":false}"#),
    ]) func aWindowIsShownAsItIs(_ window: String, _ expected: String) async throws {
        #expect(try await filtered(window, "geo_window") == JSONValue(json: expected))
    }

    /// Plot's own graticule stands at 10 degrees, whatever the step.
    @Test(arguments: [10, 15, 20, 30, 45]) func theGridHasTheStepThatWasAskedFor(step: Int) async throws {
        let drawing = try await map("geographic-graticule-map", parameters: #"{"step": \#(step)}"#)
        #expect(marks(drawing, "graticule").isEmpty)
        let lines = try #require(marks(drawing, "geo").first?["data"]?.arrayValue)
        let parallels = 89 / step * 2 + 1
        #expect(lines.count == 360 / step + parallels)
        #expect(lines.first?["coordinates"]?.arrayValue?.first?.arrayValue?.first?.numberValue == Double(step - 180))
        let north = try #require(lines.last?["coordinates"]?.arrayValue?.first?.arrayValue?.last?.numberValue)
        #expect(north == Double(89 / step * step))
    }

    @Test func distancesAndDirectionsStartAtTheCentre() async throws {
        let quarter = try await filtered(#"[{"lon":90,"lat":0},{"lon":0,"lat":-90},{"lon":-90,"lat":0},{"lon":180,"lat":0}]"#, "geo_distances: center, 'km'", center: #"{"lon":0,"lat":0}"#).arrayValue ?? []
        #expect(quarter.compactMap { $0["distance"]?.numberValue } == [10007.6, 10007.6, 10007.6, 20015.1])
        #expect(quarter.prefix(3).compactMap { $0["bearing"]?.numberValue } == [90, 180, 270])
        // Zurich to Oslo: 1,402 km, 757 nautical miles.
        for (unit, distance) in [("km", 1402.0), ("nmi", 757.0), ("mi", 871.0)] {
            let oslo = try await filtered(#"[{"lon":10.75,"lat":59.91}]"#, "geo_distances: center, '\(unit)'", center: #"{"lon":8.54,"lat":47.37}"#).arrayValue?[0]
            #expect(oslo?["distance"]?.numberValue?.rounded() == distance)
        }
        let ring = try await filtered(#"{"lon":175,"lat":-37}"#, "geo_circle: 3000, 'km'")
        let places = (ring.arrayValue ?? []).map { "{\"lon\":\($0.arrayValue![0].numberValue!),\"lat\":\($0.arrayValue![1].numberValue!)}" }
        #expect(places.count == 73 && places.first == places.last)
        let back = try await filtered("[\(places.joined(separator: ","))]", "geo_distances: center, 'km'", center: #"{"lon":175,"lat":-37}"#).arrayValue ?? []
        #expect(back.allSatisfy { abs($0["distance"]!.numberValue! - 3000) < 0.2 })
        #expect(zip(back.dropLast(), 0...).allSatisfy { abs($0["bearing"]!.numberValue! - Double($1) * 5) < 0.2 })
    }

    /// Natural Earth has no ISO code for France, Norway, Taiwan and Kosovo.
    @Test func aCountryIsFoundByItsCode() async throws {
        let refs = try await map("geographic-place-outline", "cartography", data: #"[{"country":"DE"},{"country":"FR"}]"#)["subject"]?["refs"]
        #expect(try refs == JSONValue(json: #"[{"kind":"admin0","namespace":"iso3166-1:alpha2","value":"DE"},{"kind":"admin0","namespace":"naturalEarth:adm0A3","value":"FRA"}]"#))
    }

    @Test func everyReferenceMapProjectsWithEveryChoice() async throws {
        for (id, engines) in RecipeBookTests.referenceRecipes {
            let parameters = projector.catalog.specimen(id)?.parameters.schema["properties"]?.objectValue ?? [:]
            for engine in engines {
                let plain = try await map(id, engine)
                for (name, schema) in parameters where name != "width" && name != "height" {
                    let choices = schema["enum"]?.arrayValue ?? [.bool(true), .bool(false)]
                    var drawn: Set<JSONValue> = [plain]
                    for choice in choices {
                        drawn.insert(try await map(id, engine, parameters: "{\"\(name)\":\(try JSONFilter.encode(Projector.liquid(choice)))}"))
                    }
                    #expect(drawn.count == choices.count, "\(id) \(engine) \(name)")
                }
            }
        }
    }

    @Test func aWindowDecidesHowTheMapIsProjected() async throws {
        func projection(_ window: String, _ choice: String = "equal-area") async throws -> (String?, String?) {
            let source = try await map("political-reference-map", "cartography", data: "[\(window)]", parameters: #"{"projection":"\#(choice)"}"#)
            return (source["extent"]?["kind"]?.stringValue, source["projection"]?["kind"]?.stringValue)
        }
        let world = #"{"west":-180,"south":-90,"east":180,"north":90}"#
        #expect(try await projection(world) == ("world", "equalEarth"))
        #expect(try await projection(world, "orthographic") == ("twinHemispheres", "automatic"))
        #expect(try await projection(#"{"west":-180,"south":60,"east":180,"north":90}"#) == ("bounds", "azimuthalEqualArea"))
        let pacific = try await map("geographic-land-outline", "cartography", data: #"[{"west":170,"south":-30,"east":-150,"north":10}]"#)
        #expect(pacific["extent"]?["bounds"]?["longitudeMode"]?.stringValue == "crossesAntimeridian")
    }

    /// Lines that cross the centre would run through the names.
    @Test func namesStandOnTheFarSideOfTheirPlace() async throws {
        let data = #"[{"label":"East","lon":5,"lat":0},{"label":"West","lon":-5,"lat":0},{"label":"More east","lon":9,"lat":1}]"#
        let context = #"{"coordinateSystem":"WGS84","center":{"label":"Centre","lon":0,"lat":0},"unit":"km"}"#
        let source = try await map("geographic-centered-distance-map", data: data, context: context, parameters: #"{"showDistances":false}"#)
        let names = marks(source, "text").map { ($0["options"]?["textAnchor"]?.stringValue, $0["data"]?.arrayValue?.compactMap { $0["label"]?.stringValue }) }
        #expect(names.count == 3)
        #expect(names[0].0 == "start" && names[0].1 == ["East", "More east"])
        #expect(names[1].0 == "end" && names[1].1 == ["West"])
    }
}
