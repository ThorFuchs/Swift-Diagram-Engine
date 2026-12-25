// SPDX-License-Identifier: Apache-2.0

/// The rules of maps: shapes, routes, grids and places. A row the schemas
/// already reject is skipped here, so nothing is reported twice.
extension SemanticRules {
    /// The findings for a map, or nil for any other specimen.
    static func mapFindings(_ id: String, rows: [JSONValue], context: JSONValue?) -> [SemanticDiagnostic]? {
        let outlines = shapes(context?["outlines"]?.arrayValue ?? [], at: "context.outlines")
        switch id {
        case "region-choropleth":
            return repeats(rows, by: ["region"]) + shapes(rows, at: "data")
        case "bivariate-region-choropleth":
            return repeats(rows, by: ["region"]) + ["classA", "classB"].compactMap { name in
                guard let classes = context?[name], let low = classes["low"]?.stringValue, low == classes["high"]?.stringValue else { return nil }
                return mapFinding(.contradiction, "context.\(name).high", "Both classes are called \(low).", "Say what tells the high class from the low one.")
            } + shapes(rows, at: "data")
        case "geographic-point-map", "geographic-spike-map", "proportional-symbol-map", "geographic-hexbin":
            return outlines
        case "geographic-density-contours":
            let places = Set(rows.compactMap(place))
            guard places.count < 2, !rows.isEmpty else { return outlines }
            return [mapFinding(.contradiction, "data", "All points are at the same place.", "Add points at other places, or show this one on a point map.")] + outlines
        case "geographic-bounding-boxes":
            return repeats(rows, by: ["place"]) + rows.enumerated().flatMap { edges($1, at: "data[\($0)]") } + outlines
        case "geographic-grid-raster", "geographic-grid-contours":
            return cells(rows, least: id == "geographic-grid-contours" ? 2 : 1)
                + (context?["grid"].map { edges($0, at: "context.grid") } ?? []) + outlines
                + (id == "geographic-grid-contours" ? flat(rows) : [])
        case "projected-voronoi-map":
            return repeats(rows, by: ["site"]) + samePlace(rows) + outlines
        case "geographic-route-line", "geographic-valued-route":
            return routes(rows) + outlines
        case "geographic-flow-map":
            return flows(rows, context) + outlines
        case "geographic-vector-arrows":
            return rows.enumerated().compactMap { index, row in
                guard let lat = row["lat"]?.numberValue, abs(lat) > 85 else { return nil }
                return mapFinding(.outsideDomain, "data[\(index)].lat", "\(format(lat)) degrees is beyond the edge of a Mercator map.",
                                  "Leave the point out, or show it on a map of the pole.")
            } + outlines
        case "geographic-land-outline", "political-reference-map", "physical-reference-map", "hydrographic-reference-map":
            return rows.first.map { window($0, at: "data[0]") } ?? []
        case "layered-reference-map":
            return repeats(rows, by: ["layer"]) + covered(rows) + (context?["window"].map { window($0, at: "context.window") } ?? [])
        case "geographic-place-outline", "geographic-locator-map", "geographic-locator-inset":
            return repeats(rows, by: ["country"]) + unknownCountries(rows) + (context?["window"].map { window($0, at: "context.window") } ?? [])
        case "geographic-graticule-map":
            return lines(rows) + outlines
        case "geographic-centered-distance-map":
            return centred(rows, context) + outlines
        default:
            return nil
        }
    }

    // MARK: Reference maps

    /// Unlike a box, a window may cross the 180th meridian.
    private static func window(_ window: JSONValue, at path: String) -> [SemanticDiagnostic] {
        var found: [SemanticDiagnostic] = []
        if let west = window["west"]?.numberValue, let east = window["east"]?.numberValue, west == east || (west == 180 && east == -180) {
            found.append(mapFinding(.contradiction, "\(path).east", "The window has no width: both edges are at \(format(west)) degrees.",
                                    "Correct the edges. The whole earth reaches from -180 to 180."))
        }
        if let south = window["south"]?.numberValue, let north = window["north"]?.numberValue, south >= north {
            found.append(mapFinding(.contradiction, "\(path).north", "The northern edge \(format(north)) is not north of the southern edge \(format(south)).", "Correct the edges."))
        }
        return found
    }

    private static func covered(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        var below: Int?
        return rows.enumerated().compactMap { index, row in
            guard let layer = row["layer"]?.stringValue else { return nil }
            defer { if layer != "land" { below = below ?? index } }
            guard let first = below, layer == "land" || layer == "countries" else { return nil }
            // Rows of countries that repeat are reported as repeated.
            guard let name = rows[first]["layer"]?.stringValue, name != layer else { return nil }
            return mapFinding(.contradiction, "data[\(index)].layer", related: ["data[\(first)]"], "The layer \(layer) covers \(name), which lies below it.",
                              "Put \(layer) before \(name).")
        }
    }

    /// The codes of ISO 3166-1 for which Natural Earth has a country, and XK.
    /// The others are parts of a country there, such as GP of FR.
    private static let countries: Set<String> = Set("""
        AD AE AF AG AI AL AM AO AQ AR AS AT AU AW AX AZ BA BB BD BE BF BG BH BI BJ BL BM BN BO BR BS BT BW BY BZ CA CD CF CG CH
        CI CK CL CM CN CO CR CU CV CW CY CZ DE DJ DK DM DO DZ EC EE EG EH ER ES ET FI FJ FK FM FO FR GA GB GD GE GG GH GL GM GN
        GQ GR GS GT GU GW GY HK HM HN HR HT HU ID IE IL IM IN IO IQ IR IS IT JE JM JO JP KE KG KH KI KM KN KP KR KW KY KZ LA LB
        LC LI LK LR LS LT LU LV LY MA MC MD ME MF MG MH MK ML MM MN MO MP MR MS MT MU MV MW MX MY MZ NA NC NE NF NG NI NL NO NP
        NR NU NZ OM PA PE PF PG PH PK PL PM PN PR PS PT PW PY QA RO RS RU RW SA SB SC SD SE SG SH SI SK SL SM SN SO SR SS ST SV
        SX SY SZ TC TD TF TG TH TJ TL TM TN TO TR TT TV TW TZ UA UG US UY UZ VA VC VE VG VI VN VU WF WS XK YE ZA ZM ZW
        """.split(whereSeparator: \.isWhitespace).map(String.init))

    private static func unknownCountries(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        rows.enumerated().compactMap { index, row in
            guard let code = row["country"]?.stringValue, !countries.contains(code) else { return nil }
            return mapFinding(.unknownReference, "data[\(index)].country", "Natural Earth has no country with the code \(code).",
                              "Use the two letters of ISO 3166-1, or the country that this place belongs to.")
        }
    }

    private static func lines(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        struct Line: Hashable { var axis: String, degrees: Double }
        var first: [Line: Int] = [:]
        return rows.enumerated().compactMap { index, row in
            guard let axis = row["axis"]?.stringValue, let degrees = row["degrees"]?.numberValue else { return nil }
            if axis == "parallel", abs(degrees) >= 90 {
                return mapFinding(.outsideDomain, "data[\(index)].degrees", "There is no parallel at \(format(degrees)) degrees.", "A latitude lies between -90 and 90; the poles are points.")
            }
            let line = Line(axis: axis, degrees: axis == "meridian" && degrees == -180 ? 180 : degrees)
            guard let earlier = first[line] else { first[line] = index; return nil }
            return mapFinding(.duplicateKey, "data[\(index)]", related: ["data[\(earlier)]"], "The \(axis) at \(format(degrees)) degrees occurs twice.", "Keep one of the two rows.")
        }
    }

    private static func centred(_ rows: [JSONValue], _ context: JSONValue?) -> [SemanticDiagnostic] {
        var found: [SemanticDiagnostic] = []
        if let center = context?["center"].flatMap(place) {
            found += rows.enumerated().compactMap { index, row in
                guard place(row) == center else { return nil }
                return mapFinding(.contradiction, "data[\(index)]", related: ["context.center"], "The place is the centre itself.", "Leave it out; the centre is always drawn.")
            }
        }
        // Half the way around the earth, in the unit of the rings.
        let farthest = switch context?["unit"]?.stringValue {
        case "mi": 12437.0
        case "nmi": 10807.0
        default: 20015.0
        }
        let rings = context?["rings"]?.arrayValue?.map(\.numberValue) ?? []
        for (index, ring) in rings.enumerated() {
            guard let ring else { continue }
            if ring > farthest {
                found.append(mapFinding(.outsideDomain, "context.rings[\(index)]", "Nothing on the earth is \(format(ring)) away; the farthest point is at \(format(farthest)).", "Correct the distance or the unit."))
            }
            if index > 0, let inner = rings[index - 1], ring <= inner {
                found.append(mapFinding(.outOfOrder, "context.rings[\(index)]", related: ["context.rings[\(index - 1)]"], "The ring at \(format(ring)) is not outside the one at \(format(inner)).", "List the rings from the inside out."))
            }
        }
        return found
    }

    private struct Place: Hashable {
        var lon: Double
        var lat: Double
    }

    private static func place(_ row: JSONValue) -> Place? {
        guard let lon = row["lon"]?.numberValue, let lat = row["lat"]?.numberValue else { return nil }
        // The same meridian, and all meridians meet in the poles.
        return Place(lon: abs(lat) == 90 ? 0 : lon == -180 ? 180 : lon, lat: lat)
    }

    private static func mapFinding(_ kind: SemanticDiagnostic.Kind, _ path: String, related: [String] = [],
                                   _ message: String, _ suggestion: String) -> SemanticDiagnostic {
        SemanticDiagnostic(kind: kind, severity: .violation, path: path, related: related, message: message, suggestion: suggestion)
    }

    // MARK: Places and routes

    private static func samePlace(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        var first: [Place: Int] = [:]
        return rows.enumerated().compactMap { index, row in
            guard let place = place(row) else { return nil }
            guard let earlier = first[place] else { first[place] = index; return nil }
            return mapFinding(.contradiction, "data[\(index)]", related: ["data[\(earlier)]"], "Two sites are at the same place, so no area is nearest to only one of them.",
                              "Join the two sites, or correct a position.")
        }
    }

    private static func routes(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        var found: [SemanticDiagnostic] = []
        var names: [String] = []
        var routes: [String: [(index: Int, order: Double, place: Place)]] = [:]
        for (index, row) in rows.enumerated() {
            guard let name = row["route"]?.stringValue, let order = row["order"]?.numberValue, let place = place(row) else { continue }
            if routes[name] == nil { names.append(name) }
            routes[name, default: []].append((index, order, place))
        }
        for name in names {
            let points = routes[name]!.sorted { ($0.order, $0.index) < ($1.order, $1.index) }
            if points.count == 1 {
                found.append(mapFinding(.contradiction, "data[\(points[0].index)]", "\(name) has only one point.", "Add its other points, or show the place on a point map."))
            }
            for (from, to) in zip(points, points.dropFirst()) {
                let related = ["data[\(from.index)]"]
                if from.order == to.order {
                    found.append(mapFinding(.duplicateKey, "data[\(to.index)].order", related: related, "\(name) has the order \(format(to.order)) twice.",
                                            "Number the points of a route in the order in which it passes them."))
                } else if from.place == to.place {
                    found.append(mapFinding(.contradiction, "data[\(to.index)]", related: related, "\(name) has the same place twice in a row.", "Remove one of the two points."))
                } else if from.place.lat == -to.place.lat, abs(from.place.lat) == 90 || abs(from.place.lon - to.place.lon) == 180 {
                    found.append(mapFinding(.contradiction, "data[\(to.index)]", related: related, "Two points of \(name) are opposite each other on the globe, so no way between them is the shortest.",
                                            "Add a point between them."))
                }
            }
        }
        return found
    }

    private static func flows(_ rows: [JSONValue], _ context: JSONValue?) -> [SemanticDiagnostic] {
        let places = context?["places"]?.arrayValue ?? []
        let names = Set(places.compactMap { $0["place"]?.stringValue })
        var found = repeats(rows, by: ["origin", "destination"]) + repeats(places, by: ["place"], at: "context.places")
        for (index, row) in rows.enumerated() {
            for end in ["origin", "destination"] {
                guard let name = row[end]?.stringValue, !names.contains(name) else { continue }
                found.append(mapFinding(.unknownReference, "data[\(index)].\(end)", related: ["context.places"], "\(name) is not in context.places.", "Add it there with its position, or correct the name."))
            }
            if let name = row["origin"]?.stringValue, row["destination"]?.stringValue == name {
                found.append(mapFinding(.contradiction, "data[\(index)].destination", "\(name) is both origin and destination; there is no arrow to draw.", "Correct one end, or tell it in a text."))
            }
        }
        var first: [Place: Int] = [:]
        for (index, entry) in places.enumerated() {
            guard let position = place(entry) else { continue }
            guard let earlier = first[position] else { first[position] = index; continue }
            // A place that is declared twice is reported as repeated.
            guard places[earlier]["place"] != entry["place"] else { continue }
            found.append(mapFinding(.contradiction, "context.places[\(index)]", related: ["context.places[\(earlier)]"], "Two places are at the same position, so no arrow can join them.", "Join the two places, or correct a position."))
        }
        let values = rows.compactMap { $0["value"]?.numberValue }
        if !values.isEmpty, values.count == rows.count, values.allSatisfy({ $0 == 0 }) {
            found.append(mapFinding(.contradiction, "data", "Every value is 0, so nothing moves.", "Supply a value above zero, or say so in a text."))
        }
        return found
    }

    // MARK: Grids and boxes

    private static func edges(_ box: JSONValue, at path: String) -> [SemanticDiagnostic] {
        var found: [SemanticDiagnostic] = []
        if let west = box["west"]?.numberValue, let east = box["east"]?.numberValue, west >= east {
            found.append(mapFinding(.contradiction, "\(path).east", "The eastern edge \(format(east)) is not east of the western edge \(format(west)).",
                                    "Correct the edges. Split a box that crosses the 180th meridian there."))
        }
        if let south = box["south"]?.numberValue, let north = box["north"]?.numberValue, south >= north {
            found.append(mapFinding(.contradiction, "\(path).north", "The northern edge \(format(north)) is not north of the southern edge \(format(south)).", "Correct the edges."))
        }
        return found
    }

    private static func cells(_ rows: [JSONValue], least: Double) -> [SemanticDiagnostic] {
        var found: [SemanticDiagnostic] = []
        var first: [Place: Int] = [:]
        var columns = 0.0, lines = 0.0
        for (index, row) in rows.enumerated() {
            guard let column = row["column"]?.numberValue, let line = row["row"]?.numberValue else { continue }
            (columns, lines) = (max(columns, column + 1), max(lines, line + 1))
            let cell = Place(lon: column, lat: line)
            if let earlier = first[cell] {
                found.append(mapFinding(.duplicateKey, "data[\(index)]", related: ["data[\(earlier)]"],
                                        "Column \(format(column)) of row \(format(line)) has two values.", "Keep the right one."))
            } else {
                first[cell] = index
            }
        }
        if columns < least || lines < least {
            found.append(mapFinding(.incompleteRange, "data", "The grid has \(format(lines)) rows and \(format(columns)) columns; a contour runs between cells.",
                                    "Supply at least two of each, or show the cells as a raster."))
        }
        let missing = columns * lines - Double(first.count)
        if missing > 0 {
            found.append(mapFinding(.incompleteRange, "data", "\(format(missing)) of the \(format(columns * lines)) cells of the grid have no value.",
                                    "Supply every cell, or a smaller grid. A gap is not the same as zero."))
        }
        return found
    }

    private static func flat(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        let values = rows.compactMap { $0["value"]?.numberValue }
        guard values.count > 1, let first = values.first, values.allSatisfy({ $0 == first }) else { return [] }
        return [mapFinding(.contradiction, "data", "Every cell has the value \(format(first)), so there is no contour.", "Show the cells as a raster.")]
    }

    // MARK: Shapes

    private static func shapes(_ rows: [JSONValue], at path: String) -> [SemanticDiagnostic] {
        rows.enumerated().flatMap { index, row -> [SemanticDiagnostic] in
            guard let geometry = row["geometry"], let coordinates = geometry["coordinates"]?.arrayValue else { return [] }
            let polygons = geometry["type"]?.stringValue == "MultiPolygon" ? coordinates.map { $0.arrayValue ?? [] } : [coordinates]
            let several = geometry["type"]?.stringValue == "MultiPolygon"
            return polygons.enumerated().flatMap { part, rings in
                polygon(rings, at: "\(path)[\(index)].geometry.coordinates" + (several ? "[\(part)]" : ""))
            }
        }
    }

    private static func polygon(_ rings: [JSONValue], at path: String) -> [SemanticDiagnostic] {
        var found: [SemanticDiagnostic] = []
        var outer: [Place]?
        for (index, ring) in rings.enumerated() {
            let points = (ring.arrayValue ?? []).compactMap { position -> Place? in
                guard let pair = position.arrayValue, pair.count == 2, let lon = pair[0].numberValue, let lat = pair[1].numberValue else { return nil }
                return Place(lon: lon, lat: lat)
            }
            let here = "\(path)[\(index)]"
            if let flaw = flaw(of: points) {
                found.append(mapFinding(.contradiction, here, flaw.message, flaw.suggestion))
            } else if index == 0 {
                outer = points
            } else if let outer, !points.allSatisfy({ contains(outer, $0) }) {
                found.append(mapFinding(.contradiction, here, "The hole reaches out of its outer ring.", "Correct the hole, or make it a polygon of its own."))
            }
        }
        return found
    }

    private static func flaw(of ring: [Place]) -> (message: String, suggestion: String)? {
        guard ring.count > 1, ring.first == ring.last else {
            return ("The ring is not closed.", "Repeat its first position at the end.")
        }
        guard Set(ring).count > 2 else {
            return ("The ring has fewer than three corners.", "Supply the whole border.")
        }
        if zip(ring, ring.dropFirst()).contains(where: { abs($0.lon - $1.lon) > 180 }) {
            return ("The ring crosses the 180th meridian.", "Split the shape there into two polygons of a MultiPolygon.")
        }
        if let crossing = crossing(in: ring) {
            return ("The ring crosses itself near \(format(crossing.lon)), \(format(crossing.lat)).", "Correct the order of its positions.")
        }
        return nil
    }

    /// Which side of the line from `a` to `b` the point is on.
    private static func side(_ a: Place, _ b: Place, _ point: Place) -> Double {
        ((b.lon - a.lon) * (point.lat - a.lat) - (b.lat - a.lat) * (point.lon - a.lon))
    }

    /// The start of an edge that another one crosses. Edges that only touch are fine.
    private static func crossing(in ring: [Place]) -> Place? {
        let edges = zip(ring, ring.dropFirst()).map { ($0, $1) }.sorted { min($0.0.lon, $0.1.lon) < min($1.0.lon, $1.1.lon) }
        for (index, (a, b)) in edges.enumerated() {
            let east = max(a.lon, b.lon), south = min(a.lat, b.lat), north = max(a.lat, b.lat)
            for (c, d) in edges[(index + 1)...] {
                if min(c.lon, d.lon) > east { break }
                if max(c.lat, d.lat) < south || min(c.lat, d.lat) > north { continue }
                if side(a, b, c) * side(a, b, d) < 0, side(c, d, a) * side(c, d, b) < 0 { return a }
            }
        }
        return nil
    }

    /// Whether the ring contains the point; its border counts as inside.
    private static func contains(_ ring: [Place], _ point: Place) -> Bool {
        var inside = false
        for (a, b) in zip(ring, ring.dropFirst()) {
            if side(a, b, point) == 0, min(a.lon, b.lon) <= point.lon, point.lon <= max(a.lon, b.lon),
               min(a.lat, b.lat) <= point.lat, point.lat <= max(a.lat, b.lat) { return true }
            if (a.lat > point.lat) != (b.lat > point.lat),
               point.lon < (b.lon - a.lon) * (point.lat - a.lat) / (b.lat - a.lat) + a.lon { inside.toggle() }
        }
        return inside
    }
}
