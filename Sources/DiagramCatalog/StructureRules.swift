// SPDX-License-Identifier: Apache-2.0
import Foundation

/// The rules of prepared trees and networks, and of values on a plane: data
/// whose places were computed before they came here.
extension SemanticRules {
    /// The findings for a type of this group, or nil for any other specimen.
    static func structureFindings(_ id: String, rows: [JSONValue], context: JSONValue?, parameters: JSONValue?) -> [SemanticDiagnostic]? {
        switch id {
        case "tidy-tree":
            return paths(rows, context: context)
        case "indented-tree":
            let found = hierarchy(rows, context: context).found
            return found + once(rows, by: ["row"]) + (found.isEmpty ? preorder(rows) : [])
        case "cluster-dendrogram":
            return branches(rows)
        case "prepared-icicle":
            return layout(rows, context: context, intervals)
        case "prepared-treemap":
            return layout(rows, context: context) { rectangles($0, padding: context?["paddingPolicy"]?.stringValue) }
        case "prepared-circle-packing":
            return layout(rows, context: context) { circles($0, space: context?["coordinateSpace"]?.stringValue) }
        case "arc-network":
            return onePlace(rows, [("source", ["a"]), ("target", ["b"])]) + selfLinks(rows)
        case "prepared-directed-network":
            return onePlace(rows, [("source", ["x1", "y1"]), ("target", ["x2", "y2"])]) + selfLinks(rows)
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
        case "grid-choropleth":
            return once(rows, by: ["region"]) + once(rows, by: ["row", "column"])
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

    // MARK: Trees

    private struct Node {
        var index: Int
        var name: String
        /// The place of the parent in the list; nil for the root.
        var parent: Int?
        var weight: Double?
        var children: [Int] = []
        var row: JSONValue
    }

    /// Nodes with one root, whose parent is the reserved name of the context.
    private static func hierarchy(_ rows: [JSONValue], context: JSONValue?) -> (nodes: [Node], found: [SemanticDiagnostic]) {
        let sentinel = context?["rootSentinel"]?.stringValue ?? "ROOT"
        if let index = rows.firstIndex(where: { $0["node"]?.stringValue == sentinel }) {
            return ([], [chartFinding(.contradiction, "data[\(index)].node", related: ["context.rootSentinel"], "\(sentinel) stands for \"no parent\" and can't be a node.", "Rename the node, or choose another context.rootSentinel.")])
        }
        // The root of the general rule has no parent at all.
        let plain = rows.map { row -> JSONValue in
            guard row["parent"]?.stringValue == sentinel, var members = row.objectValue else { return row }
            members["parent"] = nil
            return .object(members)
        }
        let roots = plain.indices.filter { plain[$0]["parent"] == nil && plain[$0]["node"]?.stringValue != nil }
        var found = repeats(rows, by: ["node"]) + parents(plain)
        if roots.count != 1 {
            found.append(chartFinding(.contradiction, roots.count > 1 ? "data[\(roots[1])].parent" : "data", related: roots.first.map { ["data[\($0)]"] } ?? [],
                                      roots.isEmpty ? "No node has the parent \(sentinel), so nothing is at the top." : "\(roots.count) nodes have the parent \(sentinel).", "Give it to the root only."))
        }
        guard found.isEmpty else { return ([], found) }
        var nodes = rows.enumerated().compactMap { index, row in
            row["node"]?.stringValue.map { Node(index: index, name: $0, weight: row["weight"]?.numberValue, row: row) }
        }
        guard nodes.count == rows.count else { return ([], []) }
        let place = Dictionary(uniqueKeysWithValues: nodes.enumerated().map { ($1.name, $0) })
        for index in nodes.indices {
            nodes[index].parent = rows[index]["parent"]?.stringValue.flatMap { place[$0] }
            if let parent = nodes[index].parent { nodes[parent].children.append(index) }
        }
        for node in nodes {
            guard let depth = node.row["depth"]?.numberValue else { continue }
            let above = node.parent.map { nodes[$0] }
            guard let expected = above.map({ $0.row["depth"]?.numberValue.map { $0 + 1 } }) ?? 0, depth != expected else { continue }
            found.append(chartFinding(.contradiction, "data[\(node.index)].depth", related: above.map { ["data[\($0.index)].depth"] } ?? [],
                                      above.map { "\(node.name) has the depth \(format(depth)), one below \($0.name) is \(format(expected))." } ?? "The root \(node.name) has the depth \(format(depth)), not 0.", "Correct the depth, or the parent."))
        }
        for node in nodes where !node.children.isEmpty {
            let parts = node.children.compactMap { nodes[$0].weight }
            let sum = parts.reduce(0, +)
            guard let weight = node.weight, parts.count == node.children.count, !near(sum, weight, scale: weight) else { continue }
            found.append(chartFinding(.contradiction, "data[\(node.index)].weight", related: node.children.map { "data[\(nodes[$0].index)].weight" },
                                      "\(node.name) weighs \(format(weight)), its children \(rounded(sum)) together.", "Correct a weight, or add the missing child."))
        }
        return (nodes, found)
    }

    /// The tree first; its drawing only if the tree holds together.
    private static func layout(_ rows: [JSONValue], context: JSONValue?, _ geometry: ([Node]) -> [SemanticDiagnostic]) -> [SemanticDiagnostic] {
        let tree = hierarchy(rows, context: context)
        return tree.found.isEmpty ? geometry(tree.nodes) : tree.found
    }

    /// In a list read from top to bottom, a node stands below its parent and
    /// before anything that isn't in its branch.
    private static func preorder(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        var open: [String] = []
        let sorted = rows.enumerated().sorted { ($0.element["row"]?.numberValue ?? 0) < ($1.element["row"]?.numberValue ?? 0) }
        for (index, row) in sorted {
            guard let node = row["node"]?.stringValue, let parent = row["parent"]?.stringValue else { return [] }
            if !open.isEmpty {
                guard let level = open.lastIndex(of: parent) else {
                    return [chartFinding(.outOfOrder, "data[\(index)].row", "\(node) doesn't stand in the branch of its parent \(parent).", "Number the rows so that each node is followed by everything below it.")]
                }
                open.removeSubrange((level + 1)...)
            } else if sorted.first?.offset == index, rows.contains(where: { $0["node"]?.stringValue == parent }) {
                return [chartFinding(.outOfOrder, "data[\(index)].row", "\(node) stands above its parent \(parent).", "Give the root the lowest row, and each parent a lower one than its children.")]
            }
            open.append(node)
        }
        return []
    }

    private static func paths(_ rows: [JSONValue], context: JSONValue?) -> [SemanticDiagnostic] {
        let delimiter = context?["pathDelimiter"]?.stringValue ?? "/", root = context?["rootIdentity"]?.stringValue
        guard !delimiter.isEmpty else {
            return [chartFinding(.contradiction, "context.pathDelimiter", "Nothing separates the names of a path.", "Give a sign such as /.")]
        }
        var found = once(rows, by: ["path"])
        let known = Set(rows.compactMap { $0["path"]?.stringValue })
        var told: Set<String> = []
        for (index, row) in rows.enumerated() {
            guard let path = row["path"]?.stringValue else { continue }
            let names = path.components(separatedBy: delimiter)
            if names.contains("") {
                found.append(chartFinding(.contradiction, "data[\(index)].path", "\(path) has an empty name.", "Remove the extra \(delimiter), or name the part."))
            } else if let root, names[0] != root {
                found.append(chartFinding(.contradiction, "data[\(index)].path", related: ["context.rootIdentity"], "\(path) doesn't start at the root \(root).", "Write \(root)\(delimiter)\(path), or correct context.rootIdentity."))
            } else if names.count > 1 {
                let parent = names.dropLast().joined(separator: delimiter)
                guard !known.contains(parent), told.insert(parent).inserted else { continue }
                found.append(chartFinding(.unknownReference, "data[\(index)].path", "\(parent), above \(path), has no row.", "Add a row with the path \(parent)."))
            }
        }
        return found
    }

    private static func branches(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        var found = once(rows, by: ["child"])
        let children = names(rows, "child"), above = names(rows, "parent")
        let edges = rows.map { row in JSONValue.object(["node": row["child"] ?? .null, "parent": row["parent"] ?? .null]) }
        found += parents(edges + above.subtracting(children).sorted().map { .object(["node": .string($0)]) })
        let roots = above.subtracting(children).sorted()
        if roots.count > 1 {
            let second = rows.firstIndex { $0["parent"]?.stringValue != roots[0] && roots.contains($0["parent"]?.stringValue ?? "") } ?? 0
            found.append(chartFinding(.contradiction, "data[\(second)].parent", "\(roots.joined(separator: " and ")) have nothing above them; a tree has one root.", "Join them below one node, or draw several trees."))
        }
        found += onePlace(rows, [("parent", ["x1", "y1"]), ("child", ["x2", "y2"])])
        let leaves = rows.enumerated().filter { !above.contains($0.element["child"]?.stringValue ?? "") }
        if let first = leaves.first, let edge = first.element["x2"]?.numberValue {
            for leaf in leaves.dropFirst() {
                guard let x = leaf.element["x2"]?.numberValue, !near(x, edge, scale: edge) else { continue }
                found.append(chartFinding(.contradiction, "data[\(leaf.offset)].x2", related: ["data[\(first.offset)].x2"],
                                          "\(leaf.element["child"]?.stringValue ?? "") ends at \(format(x)), \(first.element["child"]?.stringValue ?? "") at \(format(edge)).", "Let all ends of the tree have the same x2."))
            }
        }
        return found
    }

    // MARK: Prepared drawings of trees

    private static func intervals(_ nodes: [Node]) -> [SemanticDiagnostic] {
        let spans = nodes.compactMap { node in node.row["x0"]?.numberValue.flatMap { low in node.row["x1"]?.numberValue.map { (low, $0) } } }
        guard spans.count == nodes.count, let root = nodes.firstIndex(where: { $0.parent == nil }), let whole = nodes[root].weight else { return [] }
        var found: [SemanticDiagnostic] = []
        for (index, node) in nodes.enumerated() where spans[index].0 >= spans[index].1 {
            found.append(chartFinding(.contradiction, "data[\(node.index)].x1", "\(node.name) runs from \(format(spans[index].0)) to \(format(spans[index].1)).", "Let x1 be above x0."))
        }
        guard found.isEmpty else { return found }
        let unit = (spans[root].1 - spans[root].0) / whole
        for (index, node) in nodes.enumerated() {
            let span = spans[index]
            if let weight = node.weight, !near(span.1 - span.0, weight * unit) {
                found.append(chartFinding(.contradiction, "data[\(node.index)].x1", "\(node.name) is \(rounded(span.1 - span.0)) wide; its weight stands for \(rounded(weight * unit)).", "Compute the layout again from the weights."))
            }
            if let parent = node.parent, span.0 < spans[parent].0 - 1e-6 || span.1 > spans[parent].1 + 1e-6 {
                found.append(beyond(node, nodes[parent], "x0"))
            }
            found += overlaps(node.children.map { Box(index: nodes[$0].index, name: nodes[$0].name, x: spans[$0], y: (0, 1)) }, slack: 1e-6, at: "x0")
        }
        return found
    }

    private static func beyond(_ node: Node, _ parent: Node, _ field: String) -> SemanticDiagnostic {
        chartFinding(.contradiction, "data[\(node.index)].\(field)", related: ["data[\(parent.index)].\(field)"], "\(node.name) reaches outside its parent \(parent.name).", "Compute the layout again, or correct the parent.")
    }

    private static func rectangles(_ nodes: [Node], padding: String?) -> [SemanticDiagnostic] {
        let boxes = nodes.compactMap { box($0.row, index: $0.index, name: $0.name, ("x0", "x1", "y0", "y1")) }
        guard boxes.count == nodes.count else { return [] }
        var found = boxes.compactMap { flat($0, ("x1", "y1")) }
        guard found.isEmpty else { return found }
        func area(_ box: Box) -> Double { (box.x.1 - box.x.0) * (box.y.1 - box.y.0) }
        let first = nodes.firstIndex { $0.children.isEmpty } ?? 0
        let unit = nodes[first].weight.map { area(boxes[first]) / $0 }
        for (index, node) in nodes.enumerated() {
            // With padding, areas follow the weights only roughly.
            if padding?.hasPrefix("none") == true, node.children.isEmpty, let unit, let weight = node.weight, abs(area(boxes[index]) / (weight * unit) - 1) > 1e-4 {
                found.append(chartFinding(.contradiction, "data[\(node.index)]", related: ["data[\(nodes[first].index)]"], "The area of \(node.name) doesn't stand for its weight \(format(weight)) as that of \(nodes[first].name) does.",
                                          "Compute the layout again from the weights, or declare the padding."))
            }
            if let parent = node.parent {
                let own = boxes[index], outer = boxes[parent]
                if own.x.0 < outer.x.0 - 1e-6 || own.x.1 > outer.x.1 + 1e-6 || own.y.0 < outer.y.0 - 1e-6 || own.y.1 > outer.y.1 + 1e-6 { found.append(beyond(node, nodes[parent], "x0")) }
            }
            found += overlaps(node.children.map { boxes[$0] }, slack: 1e-6, at: "x0")
        }
        return found
    }

    private static func circles(_ nodes: [Node], space: String?) -> [SemanticDiagnostic] {
        let rings = nodes.compactMap { node -> (x: Double, y: Double, r: Double)? in
            guard let x = node.row["x"]?.numberValue, let y = node.row["y"]?.numberValue, let r = node.row["r"]?.numberValue else { return nil }
            return (x, y, r)
        }
        guard rings.count == nodes.count, let first = nodes.firstIndex(where: { $0.children.isEmpty }), let weight = nodes[first].weight else { return [] }
        var found: [SemanticDiagnostic] = []
        let size = (space ?? "").split(whereSeparator: { !$0.isNumber && $0 != "." }).prefix(2).compactMap { Double($0) }
        let slack = (rings.map(\.r).max() ?? 1) * 1e-6
        let unit = rings[first].r * rings[first].r / weight
        for (index, node) in nodes.enumerated() {
            let ring = rings[index]
            if node.parent == nil, size.count == 2, ring.x - ring.r < -slack || ring.y - ring.r < -slack || ring.x + ring.r > size[0] + slack || ring.y + ring.r > size[1] + slack {
                found.append(chartFinding(.contradiction, "data[\(node.index)].r", related: ["context.coordinateSpace"], "The circle of \(node.name) leaves the space of \(format(size[0])) by \(format(size[1])).", "Compute the layout for this space, or correct context.coordinateSpace."))
            }
            if node.children.isEmpty, let own = node.weight, abs(ring.r * ring.r / (own * unit) - 1) > 1e-2 {
                found.append(chartFinding(.contradiction, "data[\(node.index)].r", related: ["data[\(nodes[first].index)].r"], "The area of \(node.name) doesn't stand for its weight \(format(own)) as that of \(nodes[first].name) does.", "Compute the radius again from the square root of the weight."))
            }
            if let parent = node.parent {
                let outer = rings[parent]
                if hypot(ring.x - outer.x, ring.y - outer.y) + ring.r > outer.r + slack { found.append(beyond(node, nodes[parent], "r")) }
            }
            let sorted = node.children.sorted { rings[$0].x - rings[$0].r < rings[$1].x - rings[$1].r }
            for (place, one) in sorted.enumerated() {
                for other in sorted[(place + 1)...] {
                    if rings[other].x - rings[other].r > rings[one].x + rings[one].r { break }
                    guard hypot(rings[one].x - rings[other].x, rings[one].y - rings[other].y) < rings[one].r + rings[other].r - slack, found.count < maximumListedGaps else { continue }
                    found.append(chartFinding(.contradiction, "data[\(nodes[max(one, other)].index)].x", related: ["data[\(nodes[min(one, other)].index)].x"], "The circle of \(nodes[max(one, other)].name) overlaps that of \(nodes[min(one, other)].name).", "Compute the layout again."))
                }
            }
        }
        return found
    }

    // MARK: Networks and planes

    private static func adjacency(_ rows: [JSONValue], context: JSONValue?) -> [SemanticDiagnostic] {
        guard let order = declaredOrder(context, "nodeOrder") else { return [] }
        var found = ambiguous(order, "nodeOrder") + ["source", "target"].flatMap { unlisted(rows, $0, in: order, at: "context.nodeOrder") }
        if let policy = context?["selfEdgePolicy"]?.stringValue, policy != "allowed" {
            found += rows.enumerated().compactMap { index, row in
                guard let name = row["source"]?.stringValue, row["target"]?.stringValue == name, let weight = row["weight"]?.numberValue, weight > 0 else { return nil }
                return chartFinding(.contradiction, "data[\(index)].weight", related: ["context.selfEdgePolicy"], "\(name) is linked to itself, but context.selfEdgePolicy is \(policy).", "Set the weight to 0, or write allowed there.")
            }
        }
        return found + complete(rows, "source", "target", firsts: order, seconds: order)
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
