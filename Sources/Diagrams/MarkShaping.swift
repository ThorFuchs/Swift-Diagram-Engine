// SPDX-License-Identifier: Apache-2.0
import DiagramKit
import Foundation

/// The shape of data marks that ``MarkShaping`` writes into chart sources.
package struct MarkShape {
    /// The radius of corners and the gap between marks that touch.
    package var radius: Double, gap: Double
    /// How far the upper end of a colour moves towards white, from 0 to 1.
    package var lift: Double
    /// The colours of the categories, as hex text.
    package var palette: [String]
    package var background: String
    /// Colours that have a fill of their own and get no gradient here.
    package var filled: Set<DiagramColor> = []

    package init(radius: Double, gap: Double, lift: Double, palette: [String], background: String, filled: Set<DiagramColor> = []) {
        (self.radius, self.gap, self.lift, self.palette, self.background, self.filled) = (radius, gap, lift, palette, background, filled)
    }
}

/// Writes the shape of marks (corners, gaps, gradient) into chart sources, because the adapters of
/// ECharts, Vega-Lite, G2 and Observable Plot have no style for it.
///
/// - What the source says itself wins, such as its own radius, border or gradient.
/// - A gap appears only between marks that touch: pieces of a stack, sectors and cells.
/// - The gradient lies only on colours of categories and single measures. A colour that stands for a number
///   stays flat, or it would no longer match its scale. Observable Plot has no gradients.
package enum MarkShaping {
    /// The source in `shape`, or nil when nothing changes.
    package static func source(_ source: String, language: DiagramLanguage, shape: MarkShape) -> String? {
        guard shape.radius > 0 || shape.gap > 0 || shape.lift > 0,
              [.echarts, .vegaLite, .g2, plot].contains(language),
              var edit = JSONTextEdit(source) else { return nil }
        switch language {
        case .echarts: shape.echarts(&edit)
        case .vegaLite: shape.vegaLite(&edit)
        case .g2: shape.g2(&edit)
        default: shape.plot(&edit)
        }
        return edit.result
    }

    package static let plot = DiagramLanguage(id: "observable-plot")!
}

private typealias Node = JSONTextEdit.Node

extension MarkShape {
    private var hasGradient: Bool { lift > 0 }

    /// The upper and lower end of the gradient of a colour. Nil for text that is not a hex colour.
    private func ends(_ color: String?) -> (top: String, bottom: String)? {
        guard hasGradient, let color, let base = DiagramColor(hex: color), !filled.contains(base) else { return nil }
        func up(_ channel: UInt8) -> UInt8 { UInt8((Double(channel) + (255 - Double(channel)) * lift).rounded()) }
        let top = DiagramColor(red: up(base.red), green: up(base.green), blue: up(base.blue), alpha: base.alpha)
        return (top.hex, base.hex)
    }
}

// MARK: - ECharts

extension MarkShape {
    fileprivate func echarts(_ edit: inout JSONTextEdit) {
        let root = edit.root
        let series = root["series"]?.elements ?? root["series"].map { [$0] } ?? []
        // A visual map gives colours a value.
        let mapped = root["visualMap"] != nil
        let palette = root["color"].map { $0.elements?.compactMap(\.string) ?? [] } ?? palette
        let background = root["backgroundColor"]?.string ?? background
        let names = series.compactMap { $0["name"]?.string }
        let countsByIndex = Set(names).count == names.count

        for (index, one) in series.enumerated() {
            guard let type = one["type"]?.string else { continue }
            let own = one["itemStyle"]
            // A border of 0 says that the marks touch on purpose.
            let touches = own?["borderWidth"].flatMap { edit.number($0) } == 0
            var style: [String: Any] = [:]
            func separate(_ width: Double) {
                if gap > 0 { style["borderColor"] = background; style["borderWidth"] = width }
            }
            switch type {
            case "bar":
                guard one["coordinateSystem"].map({ $0.string == "cartesian2d" }) ?? true else { continue }
                style["borderRadius"] = radius
                // ECharts draws the border inside the bar, on both neighbours.
                if one["stack"] != nil || one["barCategoryGap"]?.string == "0%" { separate(gap / 2) }
            case "pie", "heatmap", "sunburst":
                guard !touches else { continue }
                style["borderRadius"] = radius
                separate(gap)
            case "sankey":
                if !touches { style["borderRadius"] = radius }
            case "treemap":
                style["borderRadius"] = radius
                if gap > 0, own?["gapWidth"] == nil { style["gapWidth"] = gap }
            case "line":
                if !mapped, let area = one["areaStyle"], area["color"] == nil,
                   let color = own?["color"]?.string ?? (countsByIndex && !palette.isEmpty ? palette[index % palette.count] : nil),
                   let fill = linear(color) {
                    edit.add("color", fill, to: area)
                } else if !mapped, let color = one["areaStyle"]?["color"], let fill = linear(color.string) {
                    edit.replace(color, with: fill)
                }
                continue
            default:
                continue
            }
            // The colours: the series' own, those of its items, or the palette's.
            if !mapped, !["heatmap", "sankey"].contains(type) {
                let items = one["data"]?.elements ?? []
                var painted = false
                func paint(_ node: Node) {
                    if let color = node["itemStyle"]?["color"] {
                        painted = true
                        if let fill = linear(color.string) { edit.replace(color, with: fill) }
                    }
                    node["children"]?.elements?.forEach(paint)
                }
                items.forEach(paint)
                if let color = own?["color"] {
                    if let fill = linear(color.string) { edit.replace(color, with: fill) }
                } else if type == "bar", !painted, one["colorBy"]?.string != "data", countsByIndex, !palette.isEmpty {
                    style["color"] = linear(palette[index % palette.count])
                } else if type == "pie", !painted, series.count == 1, !palette.isEmpty {
                    for (place, item) in items.enumerated() where item.isObject {
                        guard let fill = linear(palette[place % palette.count]) else { continue }
                        edit.merge(["itemStyle": ["color": fill]], into: item)
                    }
                }
            }
            edit.merge(["itemStyle": style], into: one)
        }
    }

    private func linear(_ color: String?) -> [String: Any]? {
        ends(color).map { ["type": "linear", "x": 0, "y": 0, "x2": 0, "y2": 1,
                           "colorStops": [["offset": 0, "color": $0.top], ["offset": 1, "color": $0.bottom]]] }
    }
}

// MARK: - Vega-Lite

extension MarkShape {
    fileprivate func vegaLite(_ edit: inout JSONTextEdit) {
        let config = edit.root["config"]
        visit(edit.root, encoding: [:], config: config, background: edit.root["background"]?.string ?? background, in: &edit)
    }

    private func visit(_ view: Node, encoding outer: [String: Node], config: Node?, background: String, in edit: inout JSONTextEdit) {
        guard view.isObject else { return }
        var encoding = outer
        for member in view["encoding"]?.members ?? [] { encoding[member.key] = member.value }
        for key in ["layer", "concat", "hconcat", "vconcat"] {
            for child in view[key]?.elements ?? [] { visit(child, encoding: encoding, config: config, background: background, in: &edit) }
        }
        if let child = view["spec"] { visit(child, encoding: encoding, config: config, background: background, in: &edit) }
        guard let member = view.members.last(where: { $0.key == "mark" }),
              let type = member.value.string ?? member.value["type"]?.string,
              ["bar", "rect", "arc", "area"].contains(type) else { return }
        let mark = member.value
        func says(_ prefix: String, exactly: Bool = false) -> Bool {
            [mark, config?[type], config?["mark"]].contains {
                $0?.members.contains { exactly ? $0.key == prefix : $0.key.hasPrefix(prefix) } ?? false
            }
        }

        if type == "bar", radius > 0, encoding["x2"] != nil || encoding["y2"] != nil, encoding["color"] == nil {
            // Vega-Lite clips rounded bars by their stack. For bars from one value to another that clip has no width.
            for axis in ["x", "y"] where encoding[axis + "2"] == nil && view["encoding"]?[axis]?["field"] != nil {
                edit.add("stack", NSNull(), to: view["encoding"]![axis]!)
            }
        }
        var added: [(String, Any)] = []
        if type != "area", radius > 0, !says("cornerRadius") { added.append(("cornerRadius", radius)) }
        let color = encoding["color"] ?? encoding["fill"]
        let field = color?["field"]
        // The strokes of two neighbours lie on each other, half of each on its own mark.
        if gap > 0, !says("stroke"), encoding["stroke"] == nil, type == "arc" || type == "rect" || (type == "bar" && touches(encoding, by: field, edit)) {
            added += [("stroke", background), ("strokeWidth", gap)]
        }
        var overlay: String?
        // Fills for the second layer that need no transparency.
        var solid: String?
        if type != "rect", hasGradient, !says("fill", exactly: true), encoding["fill"] == nil {
            if color == nil {
                let own = mark["color"] ?? config?[type]?["color"] ?? config?["mark"]?["color"]
                if let ends = ends(own.map { $0.string ?? "" } ?? palette.first) {
                    added.append(("fill", gradient(ends.top, ends.bottom)))
                }
            } else if let field, ["nominal", "ordinal"].contains(color?["type"]?.string ?? "nominal"), color?["scale"]?["scheme"] == nil,
                      color?["bin"] == nil, color?["aggregate"] == nil, view["params"] == nil,
                      ["row", "column", "facet", "detail", "tooltip"].allSatisfy({ encoding[$0] == nil }) {
                // A colour scale has no room for gradients. The same mark again, in white that fades, gives the same
                // picture: white with the opacity g over a colour is that colour moved by g towards white.
                // Core Graphics loses the transparency of shapes with coordinates outside the page before their transform,
                // and paints the white over them. Sectors lie around the origin, so they get their colours again
                // instead, and stay plain where the source doesn't say which colour belongs to which category.
                if type == "arc" { solid = fills(of: color?["scale"], by: edit.text(field.range), edit) }
                if type != "arc" || solid != nil { overlay = edit.text(field.range) }
            }
        }
        guard !added.isEmpty || overlay != nil, let extra = JSONTextEdit.fragment(added) else { return }
        let own = mark.isObject ? mark.members.map { "\(edit.text($0.keyRange)): \(edit.text($0.value.range))" } : ["\"type\": \(edit.text(mark.range))"]
        let styled = (own + (extra.isEmpty ? [] : [extra])).joined(separator: ", ")
        if let field = overlay, let fade = JSONTextEdit.fragment([("fill", gradient(white(lift), white(0)))]) {
            let kept = own.enumerated().filter { !mark.isObject || !["color", "fill", "line", "point", "tooltip"].contains(mark.members[$0.offset].key) }
                .map(\.element)
            let faded = (kept + (extra.isEmpty ? [] : [extra]) + (solid == nil ? [fade] : [])).joined(separator: ", ")
            let fill = solid.map { "\"fill\": \($0), " } ?? ""
            edit.replace(member.keyRange.lowerBound..<mark.range.upperBound, with:
                "\"layer\": [{\"mark\": {\(styled)}}, {\"mark\": {\(faded)}, \"encoding\": {\"color\": null, \(fill)\"detail\": {\"field\": \(field)}}}]")
        } else {
            edit.replace(mark.range, with: "{\(styled)}")
        }
    }

    /// The gradient of each category of `scale` as a fill channel. Nil when the scale doesn't list its categories
    /// and colours, or none of them gets a gradient.
    private func fills(of scale: Node?, by field: String, _ edit: JSONTextEdit) -> String? {
        guard let domain = scale?["domain"]?.elements, let range = scale?["range"]?.elements, !range.isEmpty else { return nil }
        let conditions = domain.enumerated().compactMap { index, category -> String? in
            guard let ends = ends(range[index % range.count].string),
                  let value = JSONTextEdit.fragment([("value", gradient(ends.top, ends.bottom))]) else { return nil }
            return "{\"test\": {\"field\": \(field), \"equal\": \(edit.text(category.range))}, \(value)}"
        }
        return conditions.isEmpty ? nil : "{\"condition\": [\(conditions.joined(separator: ", "))], \"value\": \"transparent\"}"
    }

    /// Bars that share a place and differ in colour lie on each other. Those of a group stand side by side, without
    /// a space unless its scale has one.
    private func touches(_ encoding: [String: Node], by field: Node?, _ edit: JSONTextEdit) -> Bool {
        if let offset = encoding["xOffset"] ?? encoding["yOffset"] { return offset["scale"] == nil }
        guard let field, encoding["x2"] == nil, encoding["y2"] == nil else { return false }
        for axis in ["x", "y"] {
            if let channel = encoding[axis] {
                if channel["field"]?.string == field.string { return false }
                if let stack = channel["stack"], ["null", "false"].contains(edit.text(stack.range)) { return false }
            }
        }
        return true
    }

    private func gradient(_ top: String, _ bottom: String) -> [String: Any] {
        ["gradient": "linear", "x1": 0, "y1": 0, "x2": 0, "y2": 1,
         "stops": [["offset": 0, "color": top], ["offset": 1, "color": bottom]]]
    }

    private func white(_ opacity: Double) -> String { "rgba(255,255,255,\(opacity))" }
}

// MARK: - G2

extension MarkShape {
    fileprivate func g2(_ edit: inout JSONTextEdit) {
        let filled = ["interval", "cell", "rect", "area"]
        var types: [String] = []
        func visit(_ node: Node, polar outer: Bool) {
            guard let type = node["type"]?.string else { return }
            let coordinate = node["coordinate"]?["type"]?.string
            let polar = coordinate.map { ["polar", "theta", "radial", "helix"].contains($0) } ?? outer
            for child in node["children"]?.elements ?? [] { visit(child, polar: polar) }
            guard node["children"] == nil else { return }
            types.append(type)
            guard filled.contains(type) else { return }
            let own = node["style"]
            var style: [String: Any] = [:]
            if type != "area", own?["radius"] == nil { style["radius"] = radius }
            let stacked = node["transform"]?.elements?.contains { $0["type"]?.string == "stackY" } ?? false
            if gap > 0, own.map({ !$0.members.contains { $0.key.hasPrefix("inset") } }) ?? true {
                if type == "cell" || (polar && stacked) {
                    style["inset"] = gap / 2
                } else if type == "interval", stacked {
                    style["insetTop"] = gap / 2
                    style["insetBottom"] = gap / 2
                }
            }
            if type != "cell" {
                if let color = own?["fill"], let fill = css(color.string) { edit.replace(color, with: fill) }
                for color in node["scale"]?["color"]?["range"]?.elements ?? [] {
                    if let fill = css(color.string) { edit.replace(color, with: fill) }
                }
            }
            if !style.isEmpty { edit.merge(["style": style], into: node) }
        }
        visit(edit.root, polar: false)
        // The palette also colours lines and points, which stay plain.
        guard hasGradient, !types.isEmpty, types.allSatisfy(filled.contains), !palette.isEmpty else { return }
        let palette = palette.compactMap(css)
        var theme: [String: Any] = ["category10": palette, "category20": palette]
        theme["color"] = palette.first
        edit.merge(["theme": theme], into: edit.root)
    }

    private func css(_ color: String?) -> String? {
        ends(color).map { "linear-gradient(90deg, \($0.top) 0%, \($0.bottom) 100%)" }
    }
}

// MARK: - Observable Plot

extension MarkShape {
    fileprivate func plot(_ edit: inout JSONTextEdit) {
        for mark in edit.root["marks"]?.elements ?? [] {
            guard let name = mark["mark"]?.string,
                  ["barX", "barY", "rect", "rectX", "rectY", "cell", "cellX", "cellY"].contains(name) else { continue }
            let own = mark["options"]
            func says(_ prefix: String) -> Bool { own?.members.contains { $0.key.hasPrefix(prefix) } ?? false }
            var options: [String: Any] = [:]
            if radius > 0, !says("rx"), !says("ry"), own?["r"] == nil { options["r"] = radius }
            if gap > 0, !says("inset") {
                if name.hasPrefix("cell") {
                    options["inset"] = gap / 2
                } else if name.hasPrefix("bar"), (own?["fx"] ?? own?["fy"]) != nil {
                    // The bars of a group stand side by side.
                    options[name == "barY" ? "insetLeft" : "insetTop"] = gap / 2
                    options[name == "barY" ? "insetRight" : "insetBottom"] = gap / 2
                } else if name.hasPrefix("bar"), isStacked(mark, across: name == "barY" ? "x" : "y", along: name == "barY" ? "y" : "x", edit) {
                    options[name == "barY" ? "insetTop" : "insetLeft"] = gap / 2
                    options[name == "barY" ? "insetBottom" : "insetRight"] = gap / 2
                }
            }
            if !options.isEmpty { edit.merge(["options": options], into: mark) }
        }
    }

    /// Plot stacks bars that share a place when the fill is a column other than the place itself.
    private func isStacked(_ mark: Node, across: String, along: String, _ edit: JSONTextEdit) -> Bool {
        guard let options = mark["options"], options[along + "1"] == nil, options[along + "2"] == nil,
              let fill = options["fill"], let column = fill.string ?? fill["value"]?.string,
              column != options[across]?.string else { return false }
        if fill.isObject { return true }
        // A text is a column when the rows have it, and a colour otherwise.
        let rows = mark["data"]?.string.flatMap { edit.root["data"]?[$0] } ?? mark["data"]
        return rows?.elements?.first?[column] != nil
    }
}
