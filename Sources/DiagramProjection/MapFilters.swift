// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Foundation
import Liquid

/// Filters for recipes that draw maps. They work on rows with `lon` and `lat`,
/// with `west`, `south`, `east` and `north`, or with a GeoJSON `geometry`, or on
/// positions `[lon, lat]`.
enum MapFilters {
    static let all = [frame, window, inside, features, outlines, boxes, cells, extent, distances, circle, country, mix, sqrt]

    private static func json(_ value: LiquidValue) throws -> JSONValue {
        try JSONValue(json: JSONFilter.encode(value))
    }

    private static func liquid(_ value: JSONValue) throws -> LiquidValue {
        try Projector.liquid(value)
    }

    // MARK: Frame

    /// `geo_frame`: the part of the globe that the rows cover, with a margin:
    /// its edges, its centre `lon` and `lat`, `corners` to fit a projection to,
    /// `wide` if it is more than half the globe, and `crosses` if it contains
    /// the 180th meridian. Rows on both sides of that meridian stay together.
    static let frame = LiquidFilter("geo_frame") { value, _, _ in
        try liquid(frame(around: covers(try json(value))))
    }

    /// What a row covers: a point, a box or a ring.
    typealias Cover = (west: Double, east: Double, south: Double, north: Double)

    static func frame(around covers: [Cover]) -> JSONValue {
        let around = (covers.isEmpty ? [(west: 0, east: 0, south: 0, north: 0)] : covers).sorted { $0.west < $1.west }
        // The frame leaves out the widest gap between two neighbours.
        var west = around[0].west, reach = around[0].east
        var span = around.map(\.east).max()! - west
        for next in around.dropFirst() {
            if 360 - (next.west - reach) < span { (west, span) = (next.west, 360 - (next.west - reach)) }
            reach = max(reach, next.east)
        }
        var south = around.map(\.south).min()!, north = around.map(\.north).max()!
        // A single place still needs surroundings.
        let margin = max(max(span, north - south) * 0.06, 1)
        south = max(south - margin, -90)
        north = min(north + margin, 90)
        let aside = min(margin, (360 - span) / 2)
        west -= aside
        span += 2 * aside
        let middle = (west + span / 2, (south + north) / 2)
        let corners = [south, middle.1, north].flatMap { lat in
            (0...4).map { JSONValue.array([.number(wrapped(west + span * Double($0) / 4)), .number(rounded(lat))]) }
        }
        let (left, right) = (wrapped(west), wrapped(west + span))
        return .object([
            "west": .number(left), "east": .number(right), "south": .number(rounded(south)), "north": .number(rounded(north)),
            "lon": .number(wrapped(middle.0)), "lat": .number(rounded(middle.1)), "corners": .array(corners),
            "wide": .bool(span > 180 || north - south > 150), "crosses": .bool(left > right),
        ])
    }

    private static func covers(_ rows: JSONValue) -> [Cover] {
        (rows.arrayValue ?? [rows]).flatMap { row -> [Cover] in
            if let lon = row["lon"]?.numberValue, let lat = row["lat"]?.numberValue { return [(lon, lon, lat, lat)] }
            if let place = row.arrayValue, place.count == 2, let lon = place[0].numberValue, let lat = place[1].numberValue { return [(lon, lon, lat, lat)] }
            if let west = row["west"]?.numberValue, let east = row["east"]?.numberValue,
               let south = row["south"]?.numberValue, let north = row["north"]?.numberValue { return [(west, east, south, north)] }
            return (row["geometry"].map(polygons) ?? []).joined().compactMap { ring in
                let (lons, lats) = (ring.map(\.lon), ring.map(\.lat))
                guard let west = lons.min(), let east = lons.max(), let south = lats.min(), let north = lats.max() else { return nil }
                return (west, east, south, north)
            }
        }
    }

    /// `geo_window`: a window with `west`, `south`, `east` and `north` as it
    /// is, with the same answers as `geo_frame`. Its western edge is larger
    /// than its eastern one if it crosses the 180th meridian. `world` says
    /// that it leaves nothing out. A cap around a pole is centred on the pole;
    /// any other window ends just before it, because its edge there would be a
    /// single point.
    static let window = LiquidFilter("geo_window") { value, _, _ in
        let row = try json(value)
        guard let west = row["west"]?.numberValue, let east = row["east"]?.numberValue,
              var south = row["south"]?.numberValue, var north = row["north"]?.numberValue else { return .null }
        let span = east > west ? east - west : east - west + 360
        let world = span == 360 && south == -90 && north == 90
        let pole: Double? = span < 360 ? nil : north == 90 && south >= 0 ? 90 : south == -90 && north <= 0 ? -90 : nil
        if !world, pole == nil { (south, north) = (max(south, -89.9), min(north, 89.9)) }
        return try liquid(.object([
            "west": .number(west), "east": .number(east), "south": .number(south), "north": .number(north),
            "lon": .number(wrapped(west + span / 2)), "lat": .number(pole ?? rounded((south + north) / 2)),
            "wide": .bool(pole == nil && (span > 180 || north - south > 150)), "crosses": .bool(west > east), "world": .bool(world),
        ]))
    }

    // MARK: Shapes

    /// `geo_features`: rows with a `geometry` as a GeoJSON feature collection
    /// whose properties are the other fields. The renderers read a ring as the
    /// area on its right-hand side, so outer rings are written clockwise and
    /// holes the other way round, whatever the direction of the data.
    static let features = LiquidFilter("geo_features") { value, _, _ in
        let input = try json(value)
        let rows = input.arrayValue ?? [input]
        return try liquid(.object(["type": .string("FeatureCollection"), "features": .array(rows.map { row in
            var properties = row.objectValue ?? [:]
            let geometry = properties.removeValue(forKey: "geometry") ?? .null
            return .object(["type": .string("Feature"), "properties": .object(properties), "geometry": wound(geometry)])
        })]))
    }

    /// `geo_outlines`: the borders of rows with a `geometry` as author lines of
    /// Swift-Cartography, which takes points and open paths but no areas. Each
    /// ring, holes included, comes back to its first position. An edge along the
    /// 180th meridian or at a pole is where the data was cut, not a border, so
    /// the line has a gap there.
    static let outlines = LiquidFilter("geo_outlines") { value, _, _ in
        func isSeam(_ a: (lon: Double, lat: Double), _ b: (lon: Double, lat: Double)) -> Bool {
            (abs(a.lon) == 180 && abs(b.lon) == 180) || (abs(a.lat) == 90 && a.lat == b.lat)
        }
        let rows = try json(value).arrayValue ?? []
        return try liquid(.array(rows.enumerated().flatMap { index, row -> [JSONValue] in
            let rings = (row["geometry"].map(polygons) ?? []).joined()
            let lines = rings.flatMap { ring -> [[(lon: Double, lat: Double)]] in
                var lines: [[(lon: Double, lat: Double)]] = [[]]
                for (place, next) in zip(ring, ring.dropFirst()) where place != next {
                    if lines[lines.count - 1].isEmpty { lines[lines.count - 1].append(place) }
                    if isSeam(place, next) { lines.append([]) } else { lines[lines.count - 1].append(next) }
                }
                return lines.filter { $0.count > 1 }
            }
            return lines.enumerated().map { part, line in
                .object(["id": .string("outline-\(index)-\(part)"), "geometry": .object([
                    "type": .string("path"), "edge": .string("coordinateLinear"),
                    "coordinates": .array(line.map { .array([.number($0.lon), .number($0.lat)]) }),
                ])])
            }
        }))
    }

    /// `geo_inside`: a place `lon` and `lat` inside the `geometry` of a row, for
    /// its name: the middle of the longest way from west to east through the
    /// largest polygon, at the height of that polygon's middle.
    static let inside = LiquidFilter("geo_inside") { value, _, _ in
        guard let geometry = try json(value)["geometry"] else { return .null }
        func size(_ rings: [[(lon: Double, lat: Double)]]) -> Double { rings.first.map { abs(turn($0)) } ?? 0 }
        guard let rings = polygons(geometry).max(by: { size($0) < size($1) }), let outer = rings.first, size(rings) > 0,
              let south = outer.map(\.lat).min(), let north = outer.map(\.lat).max() else { return .null }
        // A little off the middle, where a corner is unlikely.
        let lat = south + (north - south) * 0.4999
        let borders = rings.flatMap { ring in
            zip(ring, ring.dropFirst()).compactMap { a, b in
                (a.lat > lat) == (b.lat > lat) ? nil : a.lon + (b.lon - a.lon) * (lat - a.lat) / (b.lat - a.lat)
            }
        }.sorted()
        let ways = stride(from: 0, to: borders.count - 1, by: 2).map { (borders[$0], borders[$0 + 1]) }
        guard let widest = ways.max(by: { $0.1 - $0.0 < $1.1 - $1.0 }) else { return .null }
        return try liquid(.object(["lon": .number(rounded((widest.0 + widest.1) / 2)), "lat": .number(rounded(lat))]))
    }

    /// Twice the area of a ring, positive if it runs clockwise.
    private static func turn(_ ring: [(lon: Double, lat: Double)]) -> Double {
        zip(ring, ring.dropFirst()).reduce(0) { $0 + ($1.1.lon - $1.0.lon) * ($1.1.lat + $1.0.lat) }
    }

    private static func polygons(_ geometry: JSONValue) -> [[[(lon: Double, lat: Double)]]] {
        let coordinates = geometry["coordinates"]?.arrayValue ?? []
        let polygons = geometry["type"]?.stringValue == "MultiPolygon" ? coordinates.map { $0.arrayValue ?? [] } : [coordinates]
        return polygons.map { rings in
            rings.map { ring in
                (ring.arrayValue ?? []).compactMap { position in
                    guard let pair = position.arrayValue, pair.count == 2, let lon = pair[0].numberValue, let lat = pair[1].numberValue else { return nil }
                    return (lon, lat)
                }
            }
        }
    }

    private static func wound(_ geometry: JSONValue) -> JSONValue {
        let polygons = polygons(geometry).map { rings in
            JSONValue.array(rings.enumerated().map { index, ring in
                .array(((turn(ring) > 0) == (index == 0) ? ring : ring.reversed()).map { .array([.number($0.lon), .number($0.lat)]) })
            })
        }
        return .object(["type": .string("MultiPolygon"), "coordinates": .array(polygons)])
    }

    /// `geo_boxes`: gives rows with `west`, `south`, `east` and `north` a
    /// `geometry`. Its northern and southern edges follow the parallels, which
    /// a line with two ends would not.
    static let boxes = LiquidFilter("geo_boxes") { value, _, _ in
        let rows = try json(value).arrayValue ?? []
        return try liquid(.array(rows.map { row in
            guard var fields = row.objectValue, let west = row["west"]?.numberValue, let east = row["east"]?.numberValue,
                  let south = row["south"]?.numberValue, let north = row["north"]?.numberValue else { return row }
            fields["geometry"] = box(west: west, south: south, east: east, north: north)
            return .object(fields)
        }))
    }

    private static func box(west: Double, south: Double, east: Double, north: Double) -> JSONValue {
        let steps = max(Int(((east - west) / 2).rounded(.up)), 1)
        // No edge may be half the globe long, or its way would be ambiguous.
        let heights = max(Int(((north - south) / 60).rounded(.up)), 1)
        let along = (0...steps).map { rounded(west + (east - west) * Double($0) / Double(steps)) }
        let up = (0...heights).map { rounded(south + (north - south) * Double($0) / Double(heights)) }
        let ring = up.map { (west, $0) } + along.dropFirst().map { ($0, north) }
            + up.reversed().dropFirst().map { (east, $0) } + along.reversed().dropFirst().map { ($0, south) }
        return .object(["type": .string("Polygon"), "coordinates": .array([.array(ring.map { .array([.number($0.0), .number($0.1)]) })])])
    }

    /// `geo_cells: grid`: gives rows with `column` and `row` the edges of their
    /// cell and its centre `lon` and `lat`. Row 0 is in the north.
    static let cells = LiquidFilter("geo_cells") { value, arguments, _ in
        let rows = try json(value).arrayValue ?? []
        guard let grid = try arguments.first.map(json), let west = grid["west"]?.numberValue, let east = grid["east"]?.numberValue,
              let south = grid["south"]?.numberValue, let north = grid["north"]?.numberValue else { return value }
        let width = (east - west) / ((rows.compactMap { $0["column"]?.numberValue }.max() ?? 0) + 1)
        let height = (north - south) / ((rows.compactMap { $0["row"]?.numberValue }.max() ?? 0) + 1)
        return try liquid(.array(rows.map { row in
            guard var fields = row.objectValue, let column = row["column"]?.numberValue, let line = row["row"]?.numberValue else { return row }
            fields["west"] = .number(rounded(west + column * width))
            fields["east"] = .number(rounded(west + (column + 1) * width))
            fields["north"] = .number(rounded(north - line * height))
            fields["south"] = .number(rounded(north - (line + 1) * height))
            fields["lon"] = .number(rounded(west + (column + 0.5) * width))
            fields["lat"] = .number(rounded(north - (line + 0.5) * height))
            return .object(fields)
        }))
    }

    /// `geo_extent`: the box around the `lon` and `lat` of the rows, as a shape.
    static let extent = LiquidFilter("geo_extent") { value, _, _ in
        let places = (try json(value).arrayValue ?? []).compactMap { row in
            row["lon"]?.numberValue.flatMap { lon in row["lat"]?.numberValue.map { (lon: lon, lat: $0) } }
        }
        let lons = places.map(\.lon), lats = places.map(\.lat)
        guard let west = lons.min(), let east = lons.max(), let south = lats.min(), let north = lats.max() else { return .null }
        return try liquid(box(west: west, south: south, east: east, north: north))
    }

    // MARK: Distances

    /// The mean radius of the earth in the units of a contract.
    static func radius(_ unit: String?) -> Double {
        let kilometres = 6371.0088
        return switch unit {
        case "mi": kilometres / 1.609344
        case "nmi": kilometres / 1.852
        default: kilometres
        }
    }

    /// `geo_distances: center, unit`: gives rows with `lon` and `lat` their
    /// `distance` from the centre along the surface of a sphere, in `km`, `mi`
    /// or `nmi`, and their `bearing` at the centre, clockwise from the north.
    /// The distance differs from the ellipsoid by at most about half a percent.
    static let distances = LiquidFilter("geo_distances") { value, arguments, _ in
        let rows = try json(value).arrayValue ?? []
        guard arguments.count == 2, let center = place(try json(arguments[0])) else { return value }
        let radius = radius(try json(arguments[1]).stringValue)
        return try liquid(.array(rows.map { row in
            guard var fields = row.objectValue, let place = place(row) else { return row }
            fields["distance"] = .number((angle(center, place) * radius * 10).rounded() / 10)
            fields["bearing"] = .number(bearing(center, place))
            return .object(fields)
        }))
    }

    /// `geo_circle: distance, unit`: the positions at that distance around the
    /// centre, clockwise from the north, the first one repeated at the end.
    static let circle = LiquidFilter("geo_circle") { value, arguments, _ in
        guard arguments.count == 2, let center = place(try json(value)), let distance = try json(arguments[0]).numberValue else { return value }
        let angle = min(distance / radius(try json(arguments[1]).stringValue), .pi)
        let (lon, lat) = (center.lon * .pi / 180, center.lat * .pi / 180)
        return try liquid(.array((0...72).map { step in
            let bearing = Double(step % 72) * 5 * .pi / 180
            let sine = sin(lat) * cos(angle) + cos(lat) * sin(angle) * cos(bearing)
            let north = asin(min(max(sine, -1), 1))
            let east = lon + atan2(sin(bearing) * sin(angle) * cos(lat), cos(angle) - sin(lat) * sine)
            return .array([.number(wrapped(east * 180 / .pi)), .number(rounded(north * 180 / .pi))])
        }))
    }

    private static func place(_ row: JSONValue) -> (lon: Double, lat: Double)? {
        guard let lon = row["lon"]?.numberValue, let lat = row["lat"]?.numberValue else { return nil }
        return (lon, lat)
    }

    /// The angle between two places, seen from the middle of the earth.
    private static func angle(_ a: (lon: Double, lat: Double), _ b: (lon: Double, lat: Double)) -> Double {
        let (from, to) = (a.lat * .pi / 180, b.lat * .pi / 180)
        let across = sin((b.lon - a.lon) * .pi / 360), up = sin((to - from) / 2)
        return 2 * asin(min((up * up + cos(from) * cos(to) * across * across).squareRoot(), 1))
    }

    /// The direction in which the shortest way to a place starts, below 360.
    private static func bearing(_ a: (lon: Double, lat: Double), _ b: (lon: Double, lat: Double)) -> Double {
        let (from, to, turn) = (a.lat * .pi / 180, b.lat * .pi / 180, (b.lon - a.lon) * .pi / 180)
        let degrees = atan2(sin(turn) * cos(to), cos(from) * sin(to) - sin(from) * cos(to) * cos(turn)) * 180 / .pi
        return (degrees * 10).rounded() / 10 + (degrees < -0.05 ? 360 : 0)
    }

    // MARK: Countries

    /// `geo_country`: the reference to a country of Swift-Cartography for an
    /// ISO 3166-1 alpha-2 code. Natural Earth has no such code for a few.
    static let country = LiquidFilter("geo_country") { value, _, _ in
        guard case .string(let code) = value else { return value }
        let own = ["FR": "FRA", "NO": "NOR", "TW": "TWN", "XK": "KOS"][code]
        return try liquid(.object([
            "kind": .string("admin0"), "namespace": .string(own == nil ? "iso3166-1:alpha2" : "naturalEarth:adm0A3"), "value": .string(own ?? code),
        ]))
    }

    // MARK: Colours

    /// `mix: color, share`: a colour with a share of another, both `#RRGGBB`.
    static let mix = LiquidFilter("mix") { value, arguments, _ in
        guard case .string(let first) = value, let a = ColorFilter.components(first),
              arguments.count == 2, case .string(let second) = arguments[0], let b = ColorFilter.components(second),
              let share = try json(arguments[1]).numberValue else { return value }
        let hex = zip(a, b).map { String(format: "%02X", Int((($0 + ($1 - $0) * min(max(share, 0), 1)) * 255).rounded())) }
        return .string("#" + hex.joined())
    }

    // MARK: Numbers

    /// `sqrt`: the radius of a circle grows with the root of its area.
    static let sqrt = LiquidFilter("sqrt") { value, _, _ in
        try json(value).numberValue.map { .number($0 > 0 ? $0.squareRoot() : 0) } ?? value
    }

    /// A millionth of a degree is about ten centimetres.
    private static func rounded(_ degrees: Double) -> Double { (degrees * 1e6).rounded() / 1e6 }

    /// A longitude from -180 to 180.
    private static func wrapped(_ lon: Double) -> Double {
        rounded(lon > 180 ? lon - 360 : lon < -180 ? lon + 360 : lon)
    }
}
