// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Foundation
import Liquid

/// Filters for recipes that draw samples and sequences: what a distribution
/// looks like, and letters that take any height.
enum SampleFilters {
    static let all = [density, quantile, letter]

    private static func numbers(_ value: LiquidValue) throws -> [Double] {
        try JSONValue(json: JSONFilter.encode(value)).arrayValue?.compactMap(\.numberValue) ?? []
    }

    // MARK: Distributions

    /// `density: from, to, bandwidth`: a Gaussian density estimate of the
    /// values as 121 rows `x`, `density`. Without a bandwidth, Silverman's rule
    /// chooses it.
    static let density = LiquidFilter("density") { value, arguments, _ in
        let bounds = try arguments.map { try JSONValue(json: JSONFilter.encode($0)).numberValue }
        guard bounds.count >= 2, let from = bounds[0], let to = bounds[1] else { return value }
        let rows = density(of: try numbers(value), from: from, to: to, bandwidth: bounds.count > 2 ? bounds[2] : nil)
        return try Projector.liquid(.array(rows.map { .object(["x": .number($0.x), "density": .number($0.density)]) }))
    }

    static func density(of values: [Double], from: Double, to: Double, bandwidth: Double?) -> [(x: Double, density: Double)] {
        let width = bandwidth ?? silverman(values)
        guard !values.isEmpty, width > 0 else { return [] }
        let share = 1 / (Double(values.count) * width * (2 * Double.pi).squareRoot())
        return (0...120).map { step in
            let x = from + (to - from) * Double(step) / 120
            return (x, share * values.reduce(0) { $0 + exp(-pow((x - $1) / width, 2) / 2) })
        }
    }

    /// 0.9 times the smaller of the standard deviation and the scaled
    /// interquartile range, times the fifth root of the size.
    static func silverman(_ values: [Double]) -> Double {
        guard values.count > 1 else { return 0 }
        let mean = values.reduce(0, +) / Double(values.count)
        let deviation = (values.reduce(0) { $0 + pow($1 - mean, 2) } / Double(values.count - 1)).squareRoot()
        let middle = (quantile(0.75, of: values) - quantile(0.25, of: values)) / 1.34
        return 0.9 * (middle > 0 ? min(middle, deviation) : deviation) * pow(Double(values.count), -0.2)
    }

    /// `quantile: 0.25`: interpolated between the two nearest values (type 7).
    static let quantile = LiquidFilter("quantile") { value, arguments, _ in
        guard let share = try arguments.first.flatMap({ try JSONValue(json: JSONFilter.encode($0)).numberValue }) else { return value }
        let values = try numbers(value)
        return values.isEmpty ? .null : .number(quantile(min(max(share, 0), 1), of: values))
    }

    static func quantile(_ share: Double, of values: [Double]) -> Double {
        let sorted = values.sorted()
        let place = share * Double(sorted.count - 1), below = Int(place)
        let above = min(below + 1, sorted.count - 1)
        return sorted[below] + (sorted[above] - sorted[below]) * (place - Double(below))
    }

    // MARK: Letters

    /// `letter: x0, x1, y0, y1`: the outline of a capital letter that fills
    /// this box exactly, as a GeoJSON geometry.
    static let letter = LiquidFilter("letter") { value, arguments, _ in
        let box = try arguments.compactMap { try JSONValue(json: JSONFilter.encode($0)).numberValue }
        guard case .string(let name) = value, box.count == 4, let strokes = strokes(name) else { return value }
        let polygons = strokes.map { stroke in
            JSONValue.array([.array((stroke + [stroke[0]]).map { point in
                .array([.number(box[0] + (box[1] - box[0]) * point.x), .number(box[2] + (box[3] - box[2]) * point.y)])
            })])
        }
        return try Projector.liquid(.object(["type": .string("MultiPolygon"), "coordinates": .array(polygons)]))
    }

    typealias Point = (x: Double, y: Double)

    /// The strokes of a letter in the unit square. They overlap, and all run
    /// the same way round, so that a fill joins them.
    static func strokes(_ letter: String) -> [[Point]]? {
        let left = bar(0, 0, 0.22, 1), right = bar(0.78, 0, 1, 1), stem = bar(0.39, 0, 0.61, 1)
        let top = bar(0, 0.84, 1, 1), bottom = bar(0, 0, 1, 0.16)
        let round = arc(0.5, 0.5, 0.5, 0.5, 0, 360)
        let bowl = [arc(0.42, 0.71, 0.58, 0.29, -90, 90), bar(0, 0.84, 0.43, 1), bar(0, 0.42, 0.43, 0.58)]
        let strokes: [[Point]]
        switch letter {
        case "A": strokes = [slant(0, 0, 0.39, 1), slant(0.78, 0, 0.39, 1), bar(0.2, 0.22, 0.8, 0.37)]
        case "B": strokes = [left, arc(0.42, 0.29, 0.58, 0.29, -90, 90), bar(0, 0, 0.43, 0.16)] + bowl
        case "C": strokes = [arc(0.5, 0.5, 0.5, 0.5, 40, 320)]
        case "D": strokes = [left, arc(0.4, 0.5, 0.6, 0.5, -90, 90), bar(0, 0.84, 0.41, 1), bar(0, 0, 0.41, 0.16)]
        case "E": strokes = [left, top, bottom, bar(0, 0.42, 0.85, 0.58)]
        case "F": strokes = [left, top, bar(0, 0.42, 0.85, 0.58)]
        case "G": strokes = [arc(0.5, 0.5, 0.5, 0.5, 40, 330), bar(0.78, 0.1, 1, 0.5), bar(0.52, 0.36, 1, 0.5)]
        case "H": strokes = [left, right, bar(0, 0.42, 1, 0.58)]
        case "I": strokes = [stem, bar(0.12, 0.84, 0.88, 1), bar(0.12, 0, 0.88, 0.16)]
        case "J": strokes = [bar(0.78, 0.35, 1, 1), arc(0.5, 0.36, 0.5, 0.36, 180, 360)]
        case "K": strokes = [left, slant(0.12, 0.3, 0.76, 1), slant(0.78, 0, 0.32, 0.62)]
        case "L": strokes = [left, bottom]
        case "M": strokes = [left, right, slant(0.39, 0.25, 0, 1), slant(0.39, 0.25, 0.78, 1)]
        case "N": strokes = [left, right, slant(0.78, 0, 0, 1)]
        case "O": strokes = [round]
        case "P": strokes = [left] + bowl
        case "Q": strokes = [round, slant(0.78, 0, 0.45, 0.35)]
        case "R": strokes = [left, slant(0.78, 0, 0.36, 0.5)] + bowl
        case "S": strokes = [arc(0.5, 0.71, 0.5, 0.29, 30, 270), arc(0.5, 0.29, 0.5, 0.29, -150, 90)]
        case "T": strokes = [stem, top]
        case "U": strokes = [bar(0, 0.39, 0.22, 1), bar(0.78, 0.39, 1, 1), arc(0.5, 0.4, 0.5, 0.4, 180, 360)]
        case "V": strokes = [slant(0.39, 0, 0, 1), slant(0.39, 0, 0.78, 1)]
        case "W": strokes = [slant(0.17, 0, 0, 1, 0.18), slant(0.17, 0, 0.41, 0.8, 0.18), slant(0.65, 0, 0.41, 0.8, 0.18), slant(0.65, 0, 0.82, 1, 0.18)]
        case "X": strokes = [slant(0, 0, 0.78, 1), slant(0.78, 0, 0, 1)]
        case "Y": strokes = [bar(0.39, 0, 0.61, 0.46), slant(0.39, 0.42, 0, 1), slant(0.39, 0.42, 0.78, 1)]
        case "Z": strokes = [top, bottom, slant(0, 0.1, 0.72, 0.9, 0.28)]
        default: return nil
        }
        return strokes.map { stroke in
            let area = zip(stroke, stroke.dropFirst() + stroke.prefix(1)).reduce(0) { $0 + $1.0.x * $1.1.y - $1.1.x * $1.0.y }
            return area < 0 ? stroke.reversed() : stroke
        }
    }

    private static func bar(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) -> [Point] {
        [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
    }

    /// A stroke from `x0` at the height `y0` to `x1` at `y1`, measured at its left edge.
    private static func slant(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, _ width: Double = 0.22) -> [Point] {
        [(x0, y0), (x0 + width, y0), (x1 + width, y1), (x1, y1)]
    }

    /// A part of an elliptic ring, in degrees against the clock from the right.
    /// In multiples of ten, so that it touches its box.
    private static func arc(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ from: Double, _ to: Double) -> [Point] {
        let steps = Int(abs(to - from) / 10)
        func edge(_ rx: Double, _ ry: Double) -> [Point] {
            (0...steps).map { step in
                let angle = (from + (to - from) * Double(step) / Double(steps)) * .pi / 180
                return (x + rx * cos(angle), y + ry * sin(angle))
            }
        }
        return edge(rx, ry) + edge(rx - 0.22, ry - 0.16).reversed()
    }
}
