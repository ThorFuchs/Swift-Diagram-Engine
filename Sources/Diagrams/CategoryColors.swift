// SPDX-License-Identifier: Apache-2.0
import DiagramKit

/// Replaces colours that chart sources write out for a category or a single measure. A colour of a scale for
/// numbers stays, and so does one that isn't in `colors`.
///
/// A list of colours counts only when all of them are in `palette`. Others, such as those of a map with two
/// measures, are mixed for their data.
package enum CategoryColors {
    /// The changed source, or nil when it names none of the colours.
    package static func source(_ source: String, language: DiagramLanguage, palette: [DiagramColor],
                               replacing colors: [DiagramColor: DiagramColor]) -> String? {
        guard !colors.isEmpty, var edit = JSONTextEdit(source) else { return nil }
        func swap(_ node: JSONTextEdit.Node?) {
            let own = node?.elements ?? node.map { [$0] } ?? []
            guard own.count == 1 || own.allSatisfy({ $0.string.flatMap(DiagramColor.init(hex:)).map(palette.contains) ?? false }) else { return }
            for one in own {
                if let color = one.string.flatMap(DiagramColor.init(hex:)), let new = colors[color] { edit.replace(one, with: new.hex) }
            }
        }
        let root = edit.root
        switch language {
        case .echarts:
            // A visual map gives colours a value.
            guard root["visualMap"] == nil else { return nil }
            swap(root["color"])
            func items(_ node: JSONTextEdit.Node) {
                swap(node["itemStyle"]?["color"])
                for key in ["data", "children"] { node[key]?.elements?.forEach(items) }
            }
            for series in root["series"]?.elements ?? root["series"].map({ [$0] }) ?? [] {
                swap(series["color"])
                swap(series["areaStyle"]?["color"])
                items(series)
            }
        case .vegaLite:
            let config = root["config"]
            swap(config?["range"]?["category"])
            for member in config?.members ?? [] where member.key != "range" {
                swap(member.value["color"])
                swap(member.value["fill"])
            }
            func visit(_ view: JSONTextEdit.Node) {
                swap(view["mark"]?["color"])
                swap(view["mark"]?["fill"])
                for name in ["color", "fill"] {
                    guard let channel = view["encoding"]?[name] else { continue }
                    swap(channel["value"])
                    if ["nominal", "ordinal"].contains(channel["type"]?.string ?? "nominal"),
                       channel["bin"] == nil, channel["aggregate"] == nil { swap(channel["scale"]?["range"]) }
                }
                for key in ["layer", "concat", "hconcat", "vconcat"] { view[key]?.elements?.forEach(visit) }
                if let child = view["spec"] { visit(child) }
            }
            visit(root)
        case .g2:
            func visit(_ node: JSONTextEdit.Node, data outer: JSONTextEdit.Node?) {
                let data = node["data"] ?? outer
                swap(node["style"]?["fill"])
                for key in ["color", "category10", "category20"] { swap(node["theme"]?[key]) }
                let scale = node["scale"]?["color"], type = scale?["type"]?.string
                let rows = data?.elements ?? data?["value"]?.elements
                if scale?["palette"] == nil, type.map({ ["ordinal", "band", "point"].contains($0) })
                    ?? isText(node["encode"]?["color"]?.string, in: rows) { swap(scale?["range"]) }
                node["children"]?.elements?.forEach { visit($0, data: data) }
            }
            visit(root, data: nil)
        case MarkShaping.plot:
            let scale = root["color"], marks = root["marks"]?.elements ?? []
            // Layers of a color and its tints show numbers, as in a horizon chart.
            let page = root["style"]?["background"]?.string.flatMap(DiagramColor.init(hex:)) ?? DiagramColor(red: 255, green: 255, blue: 255)
            let constants = Set(marks.compactMap { $0["options"]?["fill"]?.string.flatMap(DiagramColor.init(hex:)) })
            guard !constants.contains(where: { base in
                colors[base] != nil && constants.contains { $0 != page && isTint($0, of: base, on: page) }
            }) else { return nil }
            func rows(_ mark: JSONTextEdit.Node) -> [JSONTextEdit.Node]? {
                (mark["data"]?.string.flatMap { root["data"]?[$0] } ?? mark["data"])?.elements
            }
            // Without a type, Plot takes numbers in a column for a scale of numbers.
            let columns = marks.flatMap { mark in
                ["fill", "stroke"].compactMap { mark["options"]?[$0] }.compactMap { $0.string ?? $0["value"]?.string }
                    .filter { name in rows(mark)?.first?[name] != nil }.map { (name: $0, rows: rows(mark)) }
            }
            if scale?["type"]?.string.map({ ["ordinal", "categorical"].contains($0) })
                ?? columns.allSatisfy({ isText($0.name, in: $0.rows) }) { swap(scale?["range"]) }
            // Layers of a density or a contour show numbers by lying on each other, so only plain areas count.
            let areas = ["bar", "rect", "cell", "area", "waffle", "box", "hull", "voronoi"]
            for mark in marks where areas.contains(where: { mark["mark"]?.string?.hasPrefix($0) ?? false }) { swap(mark["options"]?["fill"]) }
        default:
            return nil
        }
        return edit.result
    }

    /// Whether `tint` lies between `base` and `page`.
    private static func isTint(_ tint: DiagramColor, of base: DiagramColor, on page: DiagramColor) -> Bool {
        let channels = [(tint.red, base.red, page.red), (tint.green, base.green, page.green), (tint.blue, base.blue, page.blue)]
            .map { (tint: Double($0), base: Double($1), page: Double($2)) }
        guard tint != base, let widest = channels.max(by: { abs($0.page - $0.base) < abs($1.page - $1.base) }),
              widest.page != widest.base else { return false }
        let share = (widest.tint - widest.base) / (widest.page - widest.base)
        return share > 0 && share < 1 && channels.allSatisfy { abs($0.base + ($0.page - $0.base) * share - $0.tint) <= 2 }
    }

    /// Whether a column holds text. False when that can't be seen.
    private static func isText(_ column: String?, in rows: [JSONTextEdit.Node]?) -> Bool {
        guard let column, let values = rows?.compactMap({ $0[column] }), !values.isEmpty else { return false }
        return values.allSatisfy { $0.string != nil }
    }
}
