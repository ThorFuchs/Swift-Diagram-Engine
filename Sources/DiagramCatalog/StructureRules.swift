// SPDX-License-Identifier: Apache-2.0
import Foundation

/// The rules of trees and networks, and of values on a plane.
extension SemanticRules {
    /// The findings for a type of this group, or nil for any other specimen.
    static func structureFindings(_ id: String, rows: [JSONValue], context: JSONValue?, parameters: JSONValue?) -> [SemanticDiagnostic]? {
        switch id {
        case "tidy-tree", "indented-tree", "cluster-dendrogram":
            return tree(rows)
        case "arc-network":
            let order = declaredOrder(context, "nodeOrder") ?? []
            return ambiguous(order, "nodeOrder") + ["source", "target"].flatMap { unlisted(rows, $0, in: order, at: "context.nodeOrder") } + selfLinks(rows)
        case "directed-network":
            return once(rows, by: ["source", "target"]) + selfLinks(rows)
        case "weighted-adjacency-matrix":
            return once(rows, by: ["source", "target"]) + adjacency(rows, context: context)
        case "paired-displacement-arrows":
            return once(rows, by: ["id"])
        case "vector-field":
            return []
        case "categorical-field-raster":
            return once(rows, by: ["x", "y"])
        case "sampled-field-raster":
            return once(rows, by: ["x", "y"]) + sampled(rows, context: context, parameters: parameters)
        case "group-convex-hull":
            return hulls(rows)
        case "continuous-grid-heatmap":
            return extents(rows)
        case "rectangular-binned-bubble":
            return once(rows, by: ["x", "y"]) + [("binWidthX", "x"), ("binWidthY", "y")].flatMap { key, field in
                let width = declaredNumber(context, key, above: 0)
                return width.found + (width.value.map { offGrid(rows, field, width: $0, key) } ?? [])
            }
        default:
            return nil
        }
    }

    // MARK: Networks and planes

    private static func adjacency(_ rows: [JSONValue], context: JSONValue?) -> [SemanticDiagnostic] {
        guard let order = declaredOrder(context, "nodeOrder") else { return [] }
        return ambiguous(order, "nodeOrder") + ["source", "target"].flatMap { unlisted(rows, $0, in: order, at: "context.nodeOrder") }
            + complete(rows, "source", "target", firsts: order, seconds: order)
    }

    private static func sampled(_ rows: [JSONValue], context: JSONValue?, parameters: JSONValue?) -> [SemanticDiagnostic] {
        var found: [SemanticDiagnostic] = []
        if context?["sampling"]?.stringValue?.lowercased() == "regular grid" {
            for field in ["x", "y"] {
                guard let gap = uneven(Set(rows.compactMap { $0[field]?.numberValue }).sorted()) else { continue }
                found.append(chartFinding(.contradiction, "context.sampling", "The next \(field) after \(format(gap.after)) is \(rounded(gap.distance)) away, unlike the others; that isn't a regular grid.",
                                          "Correct \(field), or write rectilinear grid if the distances differ on purpose."))
            }
        }
        guard parameters?["colorScale"]?.stringValue == "log" else { return found }
        return found + rows.enumerated().compactMap { index, row in
            guard let value = row["value"]?.numberValue, value <= 0 else { return nil }
            return chartFinding(.outsideDomain, "data[\(index)].value", related: ["parameters.colorScale"], "\(format(value)) has no place on a logarithmic scale.", "Choose the linear scale, or leave out what isn't above zero.")
        }
    }

    private static func hulls(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        named(rows, by: "group").compactMap { group in
            let points = group.rows.compactMap { item in item.row["x"]?.numberValue.flatMap { x in item.row["y"]?.numberValue.map { (x, $0) } } }
            guard points.count == group.rows.count, let start = points.first else { return nil }
            // The farthest point gives the line that the others would lie on.
            let far = points.max { hypot($0.0 - start.0, $0.1 - start.1) < hypot($1.0 - start.0, $1.1 - start.1) } ?? start
            let along = (far.0 - start.0, far.1 - start.1), length = hypot(along.0, along.1)
            let wide = points.contains { abs(along.0 * ($0.1 - start.1) - along.1 * ($0.0 - start.0)) > length * length * 1e-9 }
            guard length == 0 || !wide else { return nil }
            return chartFinding(.contradiction, "data[\(group.rows[0].index)].group", "\(group.name) has no three points that span an area.", "Add a point off the line, or show the points without a hull.")
        }
    }

    private static func box(_ row: JSONValue, index: Int, name: String? = nil, _ fields: (String, String, String, String)) -> Box? {
        guard let x0 = row[fields.0]?.numberValue, let x1 = row[fields.1]?.numberValue, let y0 = row[fields.2]?.numberValue, let y1 = row[fields.3]?.numberValue else { return nil }
        return Box(index: index, name: name, x: (x0, x1), y: (y0, y1))
    }

    /// A box without an area.
    private static func flat(_ box: Box, _ fields: (String, String)) -> SemanticDiagnostic? {
        guard box.x.0 >= box.x.1 || box.y.0 >= box.y.1 else { return nil }
        let (field, side) = box.x.0 >= box.x.1 ? (fields.0, box.x) : (fields.1, box.y)
        return chartFinding(.contradiction, "data[\(box.index)].\(field)", "\(box.name ?? "The cell") runs from \(format(side.0)) to \(format(side.1)).", "Let \(field) be above the other edge.")
    }

    private static func extents(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        let boxes = rows.enumerated().compactMap { box($0.element, index: $0.offset, ("x1", "x2", "y1", "y2")) }
        let empty = boxes.compactMap { flat($0, ("x2", "y2")) }
        guard empty.isEmpty else { return empty }
        let side = boxes.map { min($0.x.1 - $0.x.0, $0.y.1 - $0.y.0) }.min() ?? 0
        return overlaps(boxes, slack: side * 1e-6, at: "x1")
    }
}
