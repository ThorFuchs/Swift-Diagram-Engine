// SPDX-License-Identifier: Apache-2.0

/// The rules of gauges, tables, rings, additive trees and placed networks. A
/// row the schemas already reject is skipped here, so nothing is reported twice.
extension SemanticRules {
    /// The findings for a type of this group, or nil for any other specimen.
    static func gaugeFindings(_ id: String, rows: [JSONValue], context: JSONValue?) -> [SemanticDiagnostic]? {
        func list(_ name: String) -> [JSONValue] { context?[name]?.arrayValue ?? [] }
        switch id {
        case "bounded-value-gauge":
            return scale(rows, context)
        case "concentric-progress-rings":
            return repeats(rows, by: ["category"]) + rows.enumerated().compactMap { filled($1, upTo: $1["maximum"]?.numberValue, at: "data[\($0)].value") }
        case "liquid-fill-gauge":
            return rows.enumerated().compactMap { filled($1, upTo: context?["maximum"]?.numberValue, at: "data[\($0)].value") }
        case "proportional-tile-composition":
            return repeats(rows, by: ["category"])
        case "regression-with-marginals":
            let values = rows.compactMap { $0["x"]?.numberValue }
            guard let first = values.first, values.allSatisfy({ $0 == first }) else { return [] }
            return [contradiction(at: "data", "Every x is \(format(first)), so no line fits.", "Add observations with another x, or show one distribution.")]
        case "typed-data-table":
            return repeats(list("columns"), by: ["name"], at: "context.columns") + cells(rows, columns: list("columns")) + circles(rows, columns: list("columns"))
        case "hierarchical-index-table":
            return repeats(rows, by: ["rowGroup", "row", "columnGroup", "column"])
        case "consistent-hash-ring":
            let size = context?["size"]?.numberValue ?? .infinity
            return repeats(rows, by: ["key"]) + repeats(list("nodes"), by: ["position"], at: "context.nodes")
                + onRing(rows, "data", size) + onRing(list("nodes"), "context.nodes", size)
        case "radial-hierarchy", "weighted-packed-containment", "icicle", "treemap":
            return repeats(rows, by: ["node"]) + parents(rows) + leaves(rows)
        case "chord-flow":
            return repeats(rows, by: ["source", "target"]) + loops(rows)
        case "weighted-schematic-routes":
            return repeats(list("stops"), by: ["stop"], at: "context.stops") + repeats(list("stops"), by: ["x", "y"], at: "context.stops")
                + unknownEnds(of: rows, at: "data", names: names(list("stops"), "stop"), what: "listed in context.stops") + loops(rows) + doubled(rows)
        case "planar-region-map":
            return repeats(rows, by: ["region"]) + repeats(list("regions"), by: ["region"], at: "context.regions")
                + unlisted(rows, "region", in: list("regions").compactMap { $0["region"]?.stringValue }, at: "context.regions") + outlines(list("regions"))
        default:
            return nil
        }
    }

    // MARK: Gauges

    private static func outside(_ path: String, _ message: String, _ suggestion: String) -> SemanticDiagnostic {
        SemanticDiagnostic(kind: .outsideDomain, severity: .violation, path: path, message: message, suggestion: suggestion)
    }

    private static func filled(_ row: JSONValue, upTo most: Double?, at path: String) -> SemanticDiagnostic? {
        guard let value = row["value"]?.numberValue, let most, value > most else { return nil }
        return outside(path, "\(format(value)) is above the maximum \(format(most)).", "Correct one of them.")
    }

    private static func scale(_ rows: [JSONValue], _ context: JSONValue?) -> [SemanticDiagnostic] {
        guard let least = context?["minimum"]?.numberValue, let most = context?["maximum"]?.numberValue else { return [] }
        guard least < most else { return [contradiction(at: "context.maximum", "The scale runs from \(format(least)) to \(format(most)).", "End it above its start.")] }
        var found = rows.enumerated().compactMap { index, row -> SemanticDiagnostic? in
            guard let value = row["value"]?.numberValue, value < least || value > most else { return nil }
            return outside("data[\(index)].value", "\(format(value)) is not on the scale from \(format(least)) to \(format(most)).", "Correct it, or extend the scale.")
        }
        let ends = (context?["zones"]?.arrayValue ?? []).map { $0["upTo"]?.numberValue }
        var before = least
        for (index, end) in ends.enumerated() {
            guard let end else { continue }
            let path = "context.zones[\(index)].upTo"
            if end > most {
                found.append(outside(path, "The zone ends at \(format(end)), beyond the scale.", "End it at \(format(most)) or before."))
            } else if end <= before {
                found.append(SemanticDiagnostic(kind: .outOfOrder, severity: .violation, path: path, message: "The zone ends at \(format(end)), but starts at \(format(before)).",
                                                suggestion: "List the zones from the start of the scale to its end."))
            }
            before = max(before, end)
        }
        if case let last?? = ends.last, last < most {
            found.append(SemanticDiagnostic(kind: .incompleteRange, severity: .violation, path: "context.zones", message: "No zone covers the scale from \(format(last)) to \(format(most)).",
                                            suggestion: "End the last zone at \(format(most))."))
        }
        return found
    }

    // MARK: Tables

    private static func cells(_ rows: [JSONValue], columns: [JSONValue]) -> [SemanticDiagnostic] {
        rows.enumerated().flatMap { index, row -> [SemanticDiagnostic] in
            guard let cells = row["cells"]?.arrayValue else { return [] }
            guard cells.count == columns.count else {
                return [contradiction(at: "data[\(index)].cells", "The row has \(cells.count) cells for \(columns.count) columns.", "Give it one for each column; null is an empty cell.")]
            }
            return zip(cells, columns).enumerated().compactMap { place, pair in
                let (cell, column) = pair
                guard let type = column["type"]?.stringValue, cell != .null else { return nil }
                let fits = switch type {
                case "text": cell.stringValue != nil
                case "flag": if case .bool = cell { true } else { false }
                default: cell.numberValue != nil
                }
                return fits ? nil : contradiction(at: "data[\(index)].cells[\(place)]", "The cell doesn't fit the column \(column["name"]?.stringValue ?? "") of type \(type).", "Correct the cell, or the type of the column.")
            }
        }
    }

    /// A circle can't show less than nothing or more than the whole.
    private static func circles(_ rows: [JSONValue], columns: [JSONValue]) -> [SemanticDiagnostic] {
        columns.enumerated().flatMap { place, column -> [SemanticDiagnostic] in
            let path = "context.columns[\(place)]", name = column["name"]?.stringValue ?? ""
            guard let display = column["display"]?.stringValue, display != "value" else {
                return column["maximum"] == nil ? [] : [contradiction(at: "\(path).maximum", "The column \(name) has steps, but no filled circles.", "Set display to filledCircle, or remove maximum.")]
            }
            guard let type = column["type"]?.stringValue, ["number", "percent"].contains(type) else {
                return [contradiction(at: "\(path).display", "A filled circle needs numbers, but \(name) holds \(column["type"]?.stringValue ?? "something else").", "Use a column of type number or percent.")]
            }
            let most = type == "percent" ? 1 : column["maximum"]?.numberValue ?? 4
            return rows.enumerated().compactMap { index, row in
                guard let cells = row["cells"]?.arrayValue, cells.indices.contains(place), let value = cells[place].numberValue, !(0...most).contains(value) else { return nil }
                return outside("data[\(index)].cells[\(place)]", "\(format(value)) is not between 0 and \(format(most)).", type == "percent" ? "Write a share, such as 0.25 for 25 %." : "Correct it, or raise the maximum of the column.")
            }
        }
    }

    // MARK: Rings, trees and plans

    private static func onRing(_ rows: [JSONValue], _ path: String, _ size: Double) -> [SemanticDiagnostic] {
        rows.enumerated().compactMap { index, row in
            guard let position = row["position"]?.numberValue, position >= size else { return nil }
            return outside("\(path)[\(index)].position", "\(format(position)) is beyond the ring of \(format(size)) places.", "Use a position below \(format(size)).")
        }
    }

    private static func leaves(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        let withParts = names(rows, "parent")
        return rows.enumerated().compactMap { index, row in
            guard let node = row["node"]?.stringValue, withParts.contains(node) == (row["value"] != nil) else { return nil }
            return withParts.contains(node)
                ? contradiction(at: "data[\(index)].value", "\(node) has a value and parts with values.", "Leave it out; the parts add up to it.")
                : contradiction(at: "data[\(index)]", "\(node) has neither a value nor parts.", "Add its value.")
        }
    }

    private static func doubled(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        var seen: [Set<String>: Int] = [:]
        return rows.enumerated().compactMap { index, row in
            guard let source = row["source"]?.stringValue, let target = row["target"]?.stringValue, source != target else { return nil }
            guard let earlier = seen[[source, target]] else { seen[[source, target]] = index; return nil }
            return SemanticDiagnostic(kind: .duplicateKey, severity: .violation, path: "data[\(index)]", related: ["data[\(earlier)]"], message: "\(source) and \(target) are joined twice.",
                                      suggestion: "Add up both sections, or place a stop between them.")
        }
    }

    private static func outlines(_ regions: [JSONValue]) -> [SemanticDiagnostic] {
        regions.enumerated().flatMap { index, region in
            (region["parts"]?.arrayValue ?? []).enumerated().compactMap { place, part -> SemanticDiagnostic? in
                let corners = (part.arrayValue ?? []).compactMap { corner -> (x: Double, y: Double)? in
                    guard let pair = corner.arrayValue?.compactMap(\.numberValue), pair.count == 2 else { return nil }
                    return (pair[0], pair[1])
                }
                guard let first = corners.first, corners.count >= 3 else { return nil }
                // Twice the area; measured from a corner, so that a far away plan stays exact.
                let area = zip(corners, corners.dropFirst()).reduce(0) { $0 + ($1.0.x - first.x) * ($1.1.y - first.y) - ($1.1.x - first.x) * ($1.0.y - first.y) }
                return area == 0 ? contradiction(at: "context.regions[\(index)].parts[\(place)]", "The corners enclose no area.", "Name them in order around the part.") : nil
            }
        }
    }
}
