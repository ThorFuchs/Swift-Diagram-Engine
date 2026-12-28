// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Foundation
import Liquid

/// Filters for recipes that count, set numbers in columns, make room for labels or place circles.
enum LayoutFilters {
    static let all = [bins, decimals, labelWidth, labelMargin, cellLabels, pack]

    private static func number(_ value: LiquidValue?) throws -> Double? {
        try value.flatMap { try JSONValue(json: JSONFilter.encode($0)).numberValue }
    }

    // MARK: Counting

    /// `bins: 12`: about this many bins with round, equally wide borders, as
    /// rows `lower`, `upper`, `count`. A value on a border counts above it; the
    /// last bin takes both of its ends.
    static let bins = LiquidFilter("bins") { value, arguments, _ in
        let values = try JSONValue(json: JSONFilter.encode(value)).arrayValue?.compactMap(\.numberValue) ?? []
        let rows = bins(of: values, about: Int(try number(arguments.first) ?? 10))
        return try Projector.liquid(.array(rows.map { .object(["lower": .number($0.lower), "upper": .number($0.upper), "count": .number(Double($0.count))]) }))
    }

    static func bins(of values: [Double], about count: Int) -> [(lower: Double, upper: Double, count: Int)] {
        guard let least = values.min(), let most = values.max() else { return [] }
        let range = most > least ? most - least : max(abs(least), 1)
        let rough = range / Double(max(count, 1)), power = Int(floor(log10(rough)))
        let size = pow(10, Double(abs(power)))
        let lead = rough / pow(10, Double(power))
        let step = lead <= 1 ? 1.0 : lead <= 2 ? 2 : lead <= 5 ? 5 : 10
        // Whole multiples, so that a border is 0.3 and not 0.30000000000000004.
        func border(_ place: Double) -> Double { power < 0 ? place * step / size : place * step * size }
        var first = floor(power < 0 ? least * size / step : least / (step * size))
        var last = ceil(power < 0 ? most * size / step : most / (step * size))
        while border(first) > least { first -= 1 }
        while border(last) < most { last += 1 }
        if last <= first { last = first + 1 }
        var counts = [Int](repeating: 0, count: Int(last - first))
        let borders = (0...counts.count).map { border(first + Double($0)) }
        for value in values {
            counts[max(0, (borders.dropLast().lastIndex { $0 <= value } ?? 0))] += 1
        }
        return counts.indices.map { (borders[$0], borders[$0 + 1], counts[$0]) }
    }

    // MARK: Numbers

    /// `decimals: 2`: the number with this many digits after the point and a
    /// comma between thousands. Without a count, it keeps its own digits.
    static let decimals = LiquidFilter("decimals") { value, arguments, _ in
        guard let amount = try number(value) else { return value }
        return .string(decimals(amount, try number(arguments.first).map { Int($0) }))
    }

    static func decimals(_ value: Double, _ digits: Int?) -> String {
        let text = digits.map { String(format: "%.\(min(max($0, 0), 12))f", value) } ?? JSONFilter.encode(.number(value))
        guard !text.contains("e"), !text.contains("E") else { return text }
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        let whole = parts[0].drop { $0 == "-" }
        var grouped = ""
        for (index, digit) in whole.enumerated() {
            if index > 0, (whole.count - index).isMultiple(of: 3) { grouped.append(",") }
            grouped.append(digit)
        }
        let rest = parts.count > 1 ? "." + parts[1] : ""
        let zero = (grouped + rest).allSatisfy { "0.,".contains($0) }
        return (text.hasPrefix("-") && !zero ? "\u{2212}" : "") + grouped + rest
    }

    // MARK: Labels

    /// The room beside a label for its tick and a little air, in pixels.
    static let labelGap = 12.0
    /// The most a margin may take from the width of a drawing.
    static let labelShare = 2.0 / 3

    /// `names | label_width: fontSize`: the room that the widest name, or a single one, needs, in pixels.
    static let labelWidth = LiquidFilter("label_width") { value, arguments, _ in
        guard arguments.count == 1, let size = try number(arguments[0]) else { throw LiquidFilterFailure("label_width: needs the font size") }
        return .number((try names(value).map(ems).max() ?? 0) * size)
    }

    private static func names(_ value: LiquidValue) throws -> [String] {
        let names = try JSONValue(json: JSONFilter.encode(value))
        return names.stringValue.map { [$0] } ?? names.arrayValue?.compactMap(\.stringValue) ?? []
    }

    /// `names | label_margin: fontSize, least, width`: the margin that shows
    /// every name in full, in whole pixels, and at least `least`.
    ///
    /// Observable Plot draws a label past the edge without a warning. So names
    /// that would take more than two thirds of the width are an error.
    static let labelMargin = LiquidFilter("label_margin") { value, arguments, _ in
        guard arguments.count == 3, let size = try number(arguments[0]), let least = try number(arguments[1]),
              let width = try number(arguments[2]) else {
            throw LiquidFilterFailure("label_margin: needs the font size, the least margin and the width")
        }
        return .number(try labelMargin(names(value), size: size, least: least, width: width))
    }

    static func labelMargin(_ names: [String], size: Double, least: Double, width: Double) throws(ProjectionError) -> Double {
        guard let widest = names.max(by: { ems($0) < ems($1) }) else { return least }
        let needed = (ems(widest) * size + labelGap).rounded(.up)
        guard needed > max(least, width * labelShare) else { return max(needed, least) }
        let enough = Int((needed / labelShare).rounded(.up))
        throw .semanticViolations([SemanticDiagnostic(
            kind: .contradiction, severity: .violation, path: "parameters.width",
            message: "The name \"\(widest.prefix(40))\(widest.count > 40 ? "…" : "")\" needs about \(Int(needed)) px beside the drawing, more than two thirds of its width.",
            suggestion: "Make the drawing at least \(enough) px wide, shorten the name, or choose an engine that measures its labels.")])
    }

    /// The width of a text in ems, rather too wide than too narrow: the widest
    /// of the common sans-serif fonts, by kind of character.
    static func ems(_ text: String) -> Double {
        text.reduce(0) { $0 + ems($1) }
    }

    private static func ems(_ character: Character) -> Double {
        // An accent takes no room of its own, and a flag or a family is one picture.
        guard let scalar = String(character).decomposedStringWithCanonicalMapping.unicodeScalars.first else { return 0 }
        if character.unicodeScalars.contains(where: { $0.properties.isEmojiPresentation || $0.value == 0xFE0F }) { return 1.4 }
        switch scalar.value {
        case 0x1100...0x115F, 0x2E80...0xA4CF, 0xA960...0xA97F, 0xAC00...0xD7FF, 0xF900...0xFAFF, 0xFE30...0xFE6F,
             0xFF01...0xFF60, 0xFFE0...0xFFE6, 0x1F000...0x1FAFF, 0x20000...0x3FFFF: return 1.05
        case 0x80...: return scalar.properties.isUppercase ? 1.05 : 0.9
        default: break
        }
        switch Character(scalar) {
        case "i", "j", "l", "t", "f", "r", "I", ".", ",", ":", ";", "'", "|", "!", "(", ")", "[", "]", "/", " ": return 0.38
        case "m", "w", "M", "W", "@", "%", "&": return 1
        case "A"..."Z": return 0.78
        default: return 0.66
        }
    }

    // MARK: Numbers in cells

    /// The smallest size of a number in a cell, in pixels.
    static let leastCellLabel = 8.0

    /// `data | cell_labels: style, across, down`: what a heatmap writes into its cells when they share this many
    /// pixels. `size` is the font size, at most that of the style. `cells` has a row for each row of `data`, in the same order, with
    /// `row`, `column`, `value`, `text` and `color`: the text or the background colour, whichever stands out more from the colour
    /// of the cell. That colour runs from the stroke to the first palette colour, mixed in sRGB as the engines do it.
    ///
    /// An engine would write a number over its neighbours or leave it out. So numbers without room are an error.
    static let cellLabels = LiquidFilter("cell_labels") { value, arguments, _ in
        guard arguments.count == 3, let across = try number(arguments[1]), let down = try number(arguments[2]) else {
            throw LiquidFilterFailure("cell_labels: needs the style and the room across and down")
        }
        let style = try JSONValue(json: JSONFilter.encode(arguments[0]))
        guard let size = style["fontSize"]?.numberValue, let pale = style["stroke"]?.stringValue,
              let strong = style["palette"]?.arrayValue?.first?.stringValue, let ink = style["labelColor"]?.stringValue,
              let paper = style["background"]?.stringValue else {
            throw LiquidFilterFailure("cell_labels: the first argument is not a style")
        }
        let rows = try JSONValue(json: JSONFilter.encode(value)).arrayValue ?? []
        let labels = try cellLabels(rows, size: size, ramp: (pale, strong), inks: [ink, paper], across: across, down: down)
        return try Projector.liquid(.object(["size": .number(labels.size), "cells": .array(labels.cells)]))
    }

    static func cellLabels(_ data: [JSONValue], size: Double, ramp: (String, String), inks: [String],
                           across: Double, down: Double) throws(ProjectionError) -> (size: Double, cells: [JSONValue]) {
        let values = data.map { $0["value"]?.numberValue ?? 0 }, texts = values.map { decimals($0, nil) }
        guard let least = values.min(), let most = values.max(), let widest = texts.max(by: { ems($0) < ems($1) }) else { return (size, []) }
        let columns = Double(Set(data.compactMap { $0["column"]?.stringValue }).count), rows = Double(Set(data.compactMap { $0["row"]?.stringValue }).count)
        // Air on both sides, and lines of 1.2 ems.
        let air = 8.0, wide = ems(widest)
        let fitting = min(size, (across / columns - air) / wide, (down / rows - air) / 1.2)
        guard fitting >= min(size, leastCellLabel) else {
            throw .semanticViolations([SemanticDiagnostic(
                kind: .contradiction, severity: .violation, path: "parameters.showCellLabels",
                message: "The cells have no room for their numbers, such as \(widest).",
                suggestion: "Give the cells \(Int(((wide * leastCellLabel + air) * columns).rounded(.up))) × \(Int(((1.2 * leastCellLabel + air) * rows).rounded(.up))) px together, round the values, or leave out showCellLabels.")])
        }
        let cells = zip(data, zip(values, texts)).map { row, label -> JSONValue in
            let share = most > least ? (label.0 - least) / (most - least) : 0
            let color = StyleRoles.mostReadable(inks, on: ramp, at: share)
            return .object(["row": row["row"] ?? .null, "column": row["column"] ?? .null, "value": .number(label.0),
                            "text": .string(label.1), "color": .string(color)])
        }
        return ((fitting * 10).rounded(.down) / 10, cells)
    }

    // MARK: Circles

    /// `nodes | pack: width, height`: the rows of a tree as circles in circles.
    /// Every row gets `x`, `y`, `r`, `depth`, `leaf`, `root` (the row at the top
    /// above it) and `total`, with parents before their children. The area of a
    /// leaf is in proportion to its `value`.
    static let pack = LiquidFilter("pack") { value, arguments, _ in
        guard let rows = try JSONValue(json: JSONFilter.encode(value)).arrayValue,
              let width = try number(arguments.first), let height = try number(arguments.dropFirst().first) else { return value }
        return try Projector.liquid(.array(pack(rows, width: width, height: height)))
    }

    struct Circle: Equatable {
        var x = 0.0
        var y = 0.0
        var r: Double
    }

    static func pack(_ rows: [JSONValue], width: Double, height: Double) -> [JSONValue] {
        let children = Dictionary(grouping: rows.indices, by: { rows[$0]["parent"]?.stringValue })
        func inside(_ index: Int) -> [Int] { rows[index]["node"]?.stringValue.flatMap { children[$0] } ?? [] }
        // Parents before children; the way back up gives sizes.
        var order: [(index: Int, depth: Int, root: Int)] = []
        var open = (children[nil] ?? []).reversed().map { (index: $0, depth: 0, root: $0) }
        while let next = open.popLast() {
            order.append(next)
            open += inside(next.index).reversed().map { (index: $0, depth: next.depth + 1, root: next.root) }
        }
        var circles = [Int: Circle](), totals = [Int: Double]()
        func arrange(_ members: [Int]) -> Double {
            let sorted = members.sorted { (circles[$0]!.r, $1) > (circles[$1]!.r, $0) }
            // A little air between siblings.
            let air = (sorted.first.map { circles[$0]!.r } ?? 0) * 0.04
            let (placed, radius) = cluster(sorted.map { circles[$0]!.r + air })
            for (member, circle) in zip(sorted, placed) { circles[member]!.x = circle.x; circles[member]!.y = circle.y }
            return radius
        }
        for (index, _, _) in order.reversed() {
            let members = inside(index)
            if members.isEmpty {
                let amount = max(rows[index]["value"]?.numberValue ?? 0, 0)
                totals[index] = amount
                circles[index] = Circle(r: amount.squareRoot())
            } else {
                totals[index] = members.reduce(0) { $0 + totals[$1]! }
                // Room above for the name of the group.
                circles[index] = Circle(r: arrange(members) * 1.2)
            }
        }
        let tops = children[nil] ?? []
        guard !order.isEmpty else { return [] }
        let whole = tops.count == 1 ? circles[tops[0]]!.r : arrange(tops)
        let scale = whole > 0 ? min(width, height) / 2 / whole : 0
        var centres = [Int: (Double, Double)]()
        return order.map { index, depth, root in
            let parent = rows[index]["parent"]?.stringValue.flatMap { name in order.first { rows[$0.index]["node"]?.stringValue == name }?.index }
            let middle = parent.flatMap { centres[$0] } ?? (width / 2, height / 2)
            let own = circles[index]!, alone = tops.count == 1 && depth == 0
            let place = alone ? middle : (middle.0 + own.x * scale, middle.1 + own.y * scale)
            // What is in a group stands a little lower, below its name.
            centres[index] = inside(index).isEmpty ? place : (place.0, place.1 + own.r * scale * 0.14)
            var row = rows[index].objectValue ?? [:]
            row.merge(["x": .number(place.0), "y": .number(place.1), "r": .number(own.r * scale), "depth": .number(Double(depth)),
                       "leaf": .bool(inside(index).isEmpty), "root": rows[root]["node"] ?? .null, "total": .number(totals[index]!)]) { $1 }
            return .object(row)
        }
    }

    /// Circles side by side, each as near to the middle as it fits, and the
    /// radius of a circle around all of them, whose middle is 0, 0.
    static func cluster(_ radii: [Double]) -> ([Circle], Double) {
        var placed: [Circle] = []
        for radius in radii {
            if placed.isEmpty { placed.append(Circle(r: radius)); continue }
            if placed.count == 1 { placed.append(Circle(x: placed[0].r + radius, r: radius)); continue }
            let weight = placed.reduce(0) { $0 + $1.r * $1.r }
            let middle = weight > 0 ? (placed.reduce(0) { $0 + $1.x * $1.r * $1.r } / weight, placed.reduce(0) { $0 + $1.y * $1.r * $1.r } / weight) : (0, 0)
            var spots: [(Circle, Double)] = []
            for (index, first) in placed.enumerated() {
                for second in placed[..<index] {
                    let (dx, dy) = (second.x - first.x, second.y - first.y), distance = (dx * dx + dy * dy).squareRoot()
                    let (a, b) = (first.r + radius, second.r + radius)
                    guard distance > 0, distance <= a + b else { continue }
                    let along = (a * a - b * b + distance * distance) / (2 * distance), across = max(a * a - along * along, 0).squareRoot()
                    for side in [-1.0, 1.0] {
                        let spot = Circle(x: first.x + (along * dx - side * across * dy) / distance, y: first.y + (along * dy + side * across * dx) / distance, r: radius)
                        spots.append((spot, pow(spot.x - middle.0, 2) + pow(spot.y - middle.1, 2)))
                    }
                }
            }
            let free = spots.sorted { $0.1 < $1.1 }.first { spot, _ in
                placed.allSatisfy { pow($0.x - spot.x, 2) + pow($0.y - spot.y, 2) >= pow(($0.r + radius) * (1 - 1e-9), 2) }
            }
            // Beside everything, should no two circles leave a place between them.
            placed.append(free?.0 ?? Circle(x: placed.map { $0.x + $0.r }.max()! + radius, r: radius))
        }
        // The middle moves towards the farthest circle, in smaller and smaller steps.
        var middle = (x: 0.0, y: 0.0)
        func reach(_ circle: Circle) -> Double { ((circle.x - middle.x) * (circle.x - middle.x) + (circle.y - middle.y) * (circle.y - middle.y)).squareRoot() + circle.r }
        if placed.count == 1 { return (placed, placed[0].r) }
        for step in 1...400 {
            guard let far = placed.max(by: { reach($0) < reach($1) }) else { break }
            let gap = reach(far) - far.r
            guard gap > 0 else { break }
            let share = reach(far) / Double(step + 1) / gap
            middle.x += (far.x - middle.x) * share
            middle.y += (far.y - middle.y) * share
        }
        let radius = placed.map(reach).max() ?? 0
        return (placed.map { Circle(x: $0.x - middle.x, y: $0.y - middle.y, r: $0.r) }, radius)
    }
}
