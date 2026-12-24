// SPDX-License-Identifier: Apache-2.0

/// The rules of observations and samples in a plane: densities, fits, layers,
/// contours and neighbourhoods. A row the schemas already reject is skipped
/// here, so nothing is reported twice.
extension SemanticRules {
    /// The findings for a type of this group, or nil for any other specimen.
    static func sampleFindings(_ id: String, rows: [JSONValue], context: JSONValue?, parameters: JSONValue?) -> [SemanticDiagnostic]? {
        switch id {
        case "beeswarm", "hexbin-count", "hexbin-size", "bivariate-hexbin", "grouped-hexbin-overlap":
            return []
        case "bivariate-density-contours":
            return spread(rows)
        case "weighted-density-contours":
            return spread(rows.filter { $0["weight"]?.numberValue != 0 })
        case "raincloud-distribution":
            return grouped(rows, by: "group").flatMap(varied)
        case "scatterplot-matrix":
            return dimensions(rows)
        case "stem-and-leaf":
            return stems(rows)
        case "hypothetical-outcome-swarm":
            return frames(rows, chosen: parameters?["frameIndex"]?.numberValue)
        case "regression-interval-scatter":
            return line(rows, least: 3, name: nil)
        case "stratified-regression":
            return grouped(rows, by: "group").flatMap { line($0.rows, least: 2, name: $0.name) }
        case "wiggle-streamgraph":
            return layers(rows, order: context?["seriesOrder"]?.arrayValue?.compactMap(\.stringValue) ?? [])
        case "folded-horizon-series":
            return folds(rows, parameters: parameters)
        case "sampled-contours":
            return samples(rows)
        case "delaunay-neighborhood":
            return distances(context) + onePlace(rows) + triangle(rows)
        case "planar-voronoi":
            return distances(context) + repeats(rows, by: ["site"]) + onePlace(rows)
        case "image-scatter":
            return pictures(rows, named: "asset", context)
        case "image-beeswarm":
            return pictures(rows, named: "glyph", context)
        default:
            return nil
        }
    }

    /// The characters that all pictures of a drawing may take, each counted as
    /// often as it is drawn. Observable Plot takes sources of 4 million.
    static let maximumPictureCharacters = 3_000_000

    /// Every row names a listed picture, and the drawing stays small enough.
    private static func pictures(_ rows: [JSONValue], named field: String, _ context: JSONValue?) -> [SemanticDiagnostic] {
        let listed = context?["pictures"]?.arrayValue ?? []
        let sizes = Dictionary(listed.map { ($0["picture"]?.stringValue ?? "", $0["image"]?.stringValue?.utf8.count ?? 0) }) { first, _ in first }
        let found = repeats(listed, by: ["picture"], at: "context.pictures")
            + unlisted(rows, field, in: listed.compactMap { $0["picture"]?.stringValue }, at: "context.pictures")
        let total = rows.reduce(0) { $0 + (sizes[$1[field]?.stringValue ?? ""] ?? 0) }
        guard total > maximumPictureCharacters else { return found }
        return found + [contradiction(at: "context.pictures", "The pictures take \(total) characters together.",
                                      "Use smaller files, or fewer rows, for at most \(maximumPictureCharacters).")]
    }

    private struct Point: Hashable {
        var x: Double
        var y: Double
    }

    private static func point(_ row: JSONValue) -> Point? {
        guard let x = row["x"]?.numberValue, let y = row["y"]?.numberValue else { return nil }
        // -0 and 0 are one place.
        return Point(x: x == 0 ? 0 : x, y: y == 0 ? 0 : y)
    }

    private static func sampleFinding(_ kind: SemanticDiagnostic.Kind, _ path: String, related: [String] = [],
                                      _ message: String, _ suggestion: String) -> SemanticDiagnostic {
        SemanticDiagnostic(kind: kind, severity: .violation, path: path, related: related, message: message, suggestion: suggestion)
    }

    private static func grouped(_ rows: [JSONValue], by field: String) -> [(name: String, rows: [JSONValue])] {
        var place: [String: Int] = [:]
        var groups: [(name: String, rows: [JSONValue])] = []
        for row in rows {
            guard let name = row[field]?.stringValue else { continue }
            if let index = place[name] { groups[index].rows.append(row) } else { place[name] = groups.count; groups.append((name, [row])) }
        }
        return groups
    }

    // MARK: Observations

    private static func spread(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        guard Set(rows.compactMap(point)).count < 2 else { return [] }
        return [sampleFinding(.contradiction, "data", "Fewer than two observations that count are at different places, so there is no density to compare.",
                              "Add observations, or show these as a scatterplot.")]
    }

    private static func varied(_ name: String, _ rows: [JSONValue]) -> [SemanticDiagnostic] {
        guard Set(rows.compactMap { $0["value"]?.numberValue }).count < 2 else { return [] }
        return [sampleFinding(.contradiction, "data", "\(name) has fewer than two different values, so it has no distribution.", "Add observations, or leave it out.")]
    }

    private static func dimensions(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        var found = repeats(rows, by: ["id", "dimension"])
        let groups = grouped(rows, by: "dimension")
        let observations = Set(rows.compactMap { $0["id"]?.stringValue })
        if groups.count < 2 {
            found.append(sampleFinding(.contradiction, "data", "There is one dimension, so there is no pair to compare.", "Add a dimension, or show a histogram."))
        }
        if observations.count < 2 {
            found.append(sampleFinding(.contradiction, "data", "There is one observation, so nothing varies.", "Add observations."))
            return found
        }
        for group in groups {
            if let missing = observations.subtracting(group.rows.compactMap { $0["id"]?.stringValue }).min() {
                found.append(sampleFinding(.missingPair, "data", "\(missing) has no value for \(group.name).", "Add it, or leave the observation out of all dimensions."))
            }
            found += varied(group.name, group.rows)
        }
        return found
    }

    private static func line(_ rows: [JSONValue], least: Int, name: String?) -> [SemanticDiagnostic] {
        let points = rows.compactMap(point)
        let who = name.map { "\($0) has" } ?? "The data has"
        if points.count < least {
            return [sampleFinding(.contradiction, "data", "\(who) \(points.count) observations; a line needs at least \(least).", "Add observations, or leave these out.")]
        }
        guard Set(points.map(\.x)).count < 2 else { return [] }
        return [sampleFinding(.contradiction, "data", "\(who) the same x everywhere, so no line can be fitted.", "Add observations at other values of x.")]
    }

    private static func stems(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        let stems = rows.compactMap { $0["stem"]?.numberValue }
        guard let first = stems.min(), let last = stems.max(), last - first >= 100 else { return [] }
        return [sampleFinding(.outsideDomain, "data", "The stems run from \(format(first)) to \(format(last)); every one between them gets a line.",
                              "Round the values to fewer digits, or show them as a histogram.")]
    }

    private static func frames(_ rows: [JSONValue], chosen: Double?) -> [SemanticDiagnostic] {
        var counts: [Double: Int] = [:]
        for row in rows { if let frame = row["frame"]?.numberValue { counts[frame, default: 0] += 1 } }
        var found: [SemanticDiagnostic] = []
        let frames = counts.sorted { $0.key < $1.key }
        if let first = frames.first, let other = frames.first(where: { $0.value != first.value }) {
            found.append(sampleFinding(.contradiction, "data", "Frame \(format(first.key)) has \(first.value) outcomes and frame \(format(other.key)) has \(other.value).",
                                       "Draw samples of one size, or the frames don't compare."))
        }
        if let chosen, !counts.isEmpty, counts[chosen] == nil {
            found.append(sampleFinding(.unknownReference, "parameters.frameIndex", "There is no frame \(format(chosen)).",
                                       "Choose one from \(format(frames[0].key)) to \(format(frames[frames.count - 1].key))."))
        }
        return found
    }

    // MARK: Series

    private static func layers(_ rows: [JSONValue], order: [String]) -> [SemanticDiagnostic] {
        var found: [SemanticDiagnostic] = []
        let groups = grouped(rows, by: "series")
        let declared = Set(order)
        for group in groups where !declared.contains(group.name) {
            found.append(sampleFinding(.unknownReference, "context.seriesOrder", "\(group.name) is not in the declared order.", "Add it to the order, or remove its rows."))
        }
        let names = Set(groups.map(\.name))
        for name in order where !names.contains(name) {
            found.append(sampleFinding(.emptySegment, "context.seriesOrder", "\(name) has no values.", "Add its values, or remove it from the order."))
        }
        let places = Set(rows.compactMap { $0["x"]?.numberValue })
        if places.count < 2 {
            found.append(sampleFinding(.contradiction, "data", "All values are at one x; a stream runs from one to the next.", "Add values at other places, or show a stacked column."))
        }
        for group in groups {
            let values = group.rows.compactMap { $0["x"]?.numberValue }
            let own = Set(values)
            if own.count < values.count {
                found.append(sampleFinding(.duplicateKey, "data", "\(group.name) has two values at one x.", "Keep one of them."))
            }
            if let missing = places.subtracting(own).min() {
                found.append(sampleFinding(.missingPair, "data", "\(group.name) has no value at \(format(missing)).", "Add it. Zero is a value; a missing one isn't."))
            }
        }
        return found
    }

    private static func folds(_ rows: [JSONValue], parameters: JSONValue?) -> [SemanticDiagnostic] {
        var found: [SemanticDiagnostic] = []
        var first: [Double: Int] = [:]
        for (index, row) in rows.enumerated() {
            guard let x = row["x"]?.numberValue else { continue }
            if let earlier = first[x] {
                found.append(sampleFinding(.duplicateKey, "data[\(index)].x", related: ["data[\(earlier)]"], "There are two values at \(format(x)).", "Keep one of them."))
            } else {
                first[x] = index
            }
        }
        if first.count < 2 {
            found.append(sampleFinding(.contradiction, "data", "There is one value; a series needs at least two.", "Add values at other places."))
        }
        let largest = rows.compactMap { $0["value"]?.numberValue }.map(abs).max() ?? 0
        if let width = parameters?["bandWidth"]?.numberValue, let count = parameters?["bandCount"]?.numberValue, width * count < largest * (1 - 1e-12) {
            found.append(sampleFinding(.outsideDomain, "parameters.bandWidth", "\(format(count)) folds of \(format(width)) end at \(format(width * count)), below the largest deviation \(format(largest)).",
                                       "Use wider or more folds, or leave the width out."))
        }
        return found
    }

    // MARK: Plane

    private static func onePlace(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        var first: [Point: Int] = [:]
        return rows.enumerated().compactMap { index, row in
            guard let point = point(row) else { return nil }
            guard let earlier = first[point] else { first[point] = index; return nil }
            return sampleFinding(.contradiction, "data[\(index)]", related: ["data[\(earlier)]"], "Two rows are at the same place, \(format(point.x)), \(format(point.y)).",
                                 "Join them, or correct a position.")
        }
    }

    private static func triangle(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        let points = rows.compactMap(point)
        if let a = points.first, let b = points.first(where: { $0 != a }) {
            let (dx, dy) = (b.x - a.x, b.y - a.y)
            // Off the line by more than the rounding of the positions.
            let off = points.contains { abs(dx * ($0.y - a.y) - dy * ($0.x - a.x)) > 1e-9 * (abs(dx) + abs(dy)) * (abs($0.x - a.x) + abs($0.y - a.y)) }
            if off { return [] }
        }
        return [sampleFinding(.contradiction, "data", "All places are on one line, so they form no triangle.", "Add a place beside the line.")]
    }

    private static func distances(_ context: JSONValue?) -> [SemanticDiagnostic] {
        guard let x = context?["xUnit"]?.stringValue, let y = context?["yUnit"]?.stringValue, x != y else { return [] }
        return [sampleFinding(.contradiction, "context.yUnit", "x is in \(x) and y in \(y), so there is no distance between two places.",
                              "Give both in one unit, or show the rows as a scatterplot.")]
    }

    private static func samples(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        var found = onePlace(rows)
        let points = Set(rows.compactMap(point))
        let columns = Set(points.map(\.x)).count, lines = Set(points.map(\.y)).count
        if columns < 2 || lines < 2 {
            found.append(sampleFinding(.incompleteRange, "data", "The samples have \(columns) values of x and \(lines) of y; a contour runs between samples.", "Supply at least two of each."))
        } else if columns * lines > points.count {
            found.append(sampleFinding(.incompleteRange, "data", "\(columns * lines - points.count) of the \(columns * lines) places of the grid have no sample.",
                                       "Supply every sample. A gap is not the same as zero."))
        }
        let values = rows.compactMap { $0["value"]?.numberValue }
        if values.count > 1, let first = values.first, values.allSatisfy({ $0 == first }) {
            found.append(sampleFinding(.contradiction, "data", "Every sample has the value \(format(first)), so there is no contour.", "Name the value in a text."))
        }
        return found
    }
}
