// SPDX-License-Identifier: Apache-2.0
import Testing
@testable import DiagramCatalog

/// What the schemas can't say about shapes, routes, grids and places.
@Suite struct MapRulesTests {
    typealias Kind = SemanticDiagnostic.Kind
    let catalog: Catalog

    init() throws {
        catalog = try Catalog.bundled()
    }

    func findings(_ id: String, _ data: JSONValue, _ context: String = "") throws -> [SemanticDiagnostic] {
        let specimen = try #require(catalog.specimen(id))
        var facts = specimen.example.context?.objectValue ?? [:]
        facts["outlines"] = nil
        facts.merge(try JSONValue(json: "{\(context)}").objectValue ?? [:]) { $1 }
        let check = catalog.checkSemantics(data: data, context: .object(facts), parameters: nil, for: specimen)
        #expect(check.coverage == .checked && check.missingInformation.isEmpty)
        #expect(check.violations.allSatisfy { !$0.path.isEmpty && !$0.suggestion.isEmpty })
        return check.violations
    }

    @Test func theExamplesFollowTheirRules() throws {
        let maps = catalog.specimens.filter { $0.group == "geography" && $0.id != "grid-choropleth" }
        #expect(maps.count == 14)
        for map in maps {
            let check = catalog.checkSemantics(data: map.example.data, context: map.example.context, parameters: map.example.parameters, for: map)
            #expect(check.coverage == .checked && check.violations.isEmpty, "\(map.id): \(check.violations)")
        }
    }

    static let shapes: [(String, String, [Kind], String)] = [
        ("triangle", #"{"type":"Polygon","coordinates":[[[0,0],[0,2],[2,2],[0,0]]]}"#, [], ""),
        ("the other way round", #"{"type":"Polygon","coordinates":[[[0,0],[2,2],[0,2],[0,0]]]}"#, [], ""),
        ("open", #"{"type":"Polygon","coordinates":[[[0,0],[0,2],[2,2],[2,0]]]}"#, [.contradiction], "not closed"),
        ("a line", #"{"type":"Polygon","coordinates":[[[0,0],[0,2],[0,0],[0,0]]]}"#, [.contradiction], "three corners"),
        ("bow tie", #"{"type":"Polygon","coordinates":[[[0,0],[2,2],[2,0],[0,2],[0,0]]]}"#, [.contradiction], "crosses itself"),
        ("touches itself", #"{"type":"Polygon","coordinates":[[[0,0],[2,2],[4,0],[4,4],[2,2],[0,4],[0,0]]]}"#, [], ""),
        ("across the 180th meridian", #"{"type":"Polygon","coordinates":[[[179,0],[179,2],[-179,2],[179,0]]]}"#, [.contradiction], "180th"),
        ("split there", #"{"type":"MultiPolygon","coordinates":[[[[179,0],[179,2],[180,2],[179,0]]],[[[-180,0],[-180,2],[-179,2],[-180,0]]]]}"#, [], ""),
        ("hole", #"{"type":"Polygon","coordinates":[[[0,0],[0,9],[9,9],[9,0],[0,0]],[[1,1],[1,2],[2,2],[1,1]]]}"#, [], ""),
        ("hole outside", #"{"type":"Polygon","coordinates":[[[0,0],[0,9],[9,9],[9,0],[0,0]],[[8,8],[8,12],[12,12],[8,8]]]}"#, [.contradiction], "hole"),
    ]

    @Test(arguments: shapes)
    func aShapeHasSoundRings(name: String, geometry: String, kinds: [Kind], message: String) throws {
        let region = try findings("region-choropleth", JSONValue(json: #"[{"region":"A","value":1,"geometry":\#(geometry)}]"#))
        let outline = try findings("geographic-point-map", JSONValue(json: #"[{"lon":0,"lat":0,"label":"A"}]"#), #""outlines":[{"geometry":\#(geometry)}]"#)
        for (found, path) in [(region, "data[0].geometry.coordinates"), (outline, "context.outlines[0].geometry.coordinates")] {
            #expect(found.map(\.kind) == kinds, "\(name): \(found)")
            #expect(found.allSatisfy { $0.path.hasPrefix(path) && (message.isEmpty || $0.message.contains(message)) }, "\(name): \(found)")
        }
    }

    static let square = #"{"type":"Polygon","coordinates":[[[0,0],[0,1],[1,1],[0,0]]]}"#
    static let cases: [(String, String, String, [Kind])] = [
        ("region-choropleth", #"[{"region":"A","value":1,"geometry":\#(square)},{"region":"A","value":2,"geometry":\#(square)}]"#, "", [.duplicateKey]),
        ("bivariate-region-choropleth", #"[{"region":"A","a":0,"b":1,"geometry":\#(square)}]"#, #""classA":{"name":"x","low":"same","high":"same"}"#, [.contradiction]),
        ("geographic-density-contours", #"[{"lon":1,"lat":1},{"lon":1,"lat":1}]"#, "", [.contradiction]),
        // Both are the same meridian, and every meridian meets in a pole.
        ("geographic-density-contours", #"[{"lon":180,"lat":1},{"lon":-180,"lat":1}]"#, "", [.contradiction]),
        ("geographic-density-contours", #"[{"lon":20,"lat":90},{"lon":70,"lat":90}]"#, "", [.contradiction]),
        ("geographic-hexbin", #"[{"lon":1,"lat":1},{"lon":1,"lat":1}]"#, "", []),
        ("projected-voronoi-map", #"[{"site":"A","lon":1,"lat":1},{"site":"B","lon":1,"lat":1}]"#, "", [.contradiction]),
        ("projected-voronoi-map", #"[{"site":"A","lon":1,"lat":1},{"site":"A","lon":2,"lat":1}]"#, "", [.duplicateKey]),
        ("geographic-bounding-boxes", #"[{"place":"A","west":2,"south":3,"east":1,"north":3}]"#, "", [.contradiction, .contradiction]),
        ("geographic-bounding-boxes", #"[{"place":"A","west":-180,"south":-90,"east":180,"north":90}]"#, "", []),
        ("geographic-route-line", #"[{"route":"A","order":2,"lon":1,"lat":1},{"route":"A","order":1,"lon":2,"lat":2}]"#, "", []),
        ("geographic-route-line", #"[{"route":"A","order":1,"lon":1,"lat":1}]"#, "", [.contradiction]),
        ("geographic-route-line", #"[{"route":"A","order":1,"lon":1,"lat":1},{"route":"A","order":1,"lon":2,"lat":2}]"#, "", [.duplicateKey]),
        ("geographic-route-line", #"[{"route":"A","order":1,"lon":1,"lat":1},{"route":"A","order":2,"lon":1,"lat":1}]"#, "", [.contradiction]),
        ("geographic-route-line", #"[{"route":"A","order":1,"lon":10,"lat":20},{"route":"A","order":2,"lon":-170,"lat":-20}]"#, "", [.contradiction]),
        ("geographic-route-line", #"[{"route":"A","order":1,"lon":10,"lat":90},{"route":"A","order":2,"lon":40,"lat":-90}]"#, "", [.contradiction]),
        ("geographic-vector-arrows", #"[{"lon":0,"lat":86,"direction":0,"magnitude":1}]"#, "", [.outsideDomain]),
        ("geographic-grid-raster", #"[{"column":0,"row":0,"value":1}]"#, "", []),
        ("geographic-grid-raster", #"[{"column":0,"row":0,"value":1},{"column":0,"row":0,"value":2}]"#, "", [.duplicateKey]),
        ("geographic-grid-raster", #"[{"column":0,"row":0,"value":1},{"column":1,"row":1,"value":2}]"#, "", [.incompleteRange]),
        ("geographic-grid-raster", #"[{"column":0,"row":0,"value":1}]"#, #""grid":{"west":5,"south":0,"east":5,"north":1}"#, [.contradiction]),
        ("geographic-grid-contours", #"[{"column":0,"row":0,"value":1},{"column":1,"row":0,"value":2}]"#, "", [.incompleteRange]),
        ("geographic-grid-contours", #"[{"column":0,"row":0,"value":1},{"column":1,"row":0,"value":1},{"column":0,"row":1,"value":1},{"column":1,"row":1,"value":1}]"#, "", [.contradiction]),
    ]

    @Test(arguments: cases)
    func theRulesFindWhatTheSchemasMiss(id: String, data: String, context: String, kinds: [Kind]) throws {
        let found = try findings(id, JSONValue(json: data), context)
        #expect(found.map(\.kind) == kinds, "\(id) \(data): \(found)")
    }

    /// A border with many positions is checked at a glance.
    @Test func aLongBorderIsCheckedQuickly() throws {
        let count = 4_000
        var ring = (0..<count).map { index -> JSONValue in
            let turn = Double(index) / Double(count)
            // A diamond, so that no edge crosses another.
            let lon = turn < 0.5 ? -40 + turn * 160 : 120 - turn * 160
            let lat = turn < 0.25 ? turn * 160 : turn < 0.75 ? 80 - turn * 160 : -160 + turn * 160
            return .array([.number(lon), .number(lat)])
        }
        ring.append(ring[0])
        let geometry = JSONValue.object(["type": .string("Polygon"), "coordinates": .array([.array(ring)])])
        let clock = ContinuousClock()
        let start = clock.now
        #expect(try findings("region-choropleth", .array([.object(["region": .string("A"), "value": .number(1), "geometry": geometry])])).isEmpty)
        #expect(clock.now - start < .seconds(30))
    }
}
