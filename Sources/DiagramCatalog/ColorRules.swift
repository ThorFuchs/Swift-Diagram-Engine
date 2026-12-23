// SPDX-License-Identifier: Apache-2.0

/// The rules of the colour profiles. A row the schemas already reject is
/// skipped here, so nothing is reported twice.
extension SemanticRules {
    /// The findings for a colour profile, or nil for any other specimen.
    static func colorFindings(_ id: String, data: JSONValue, context: JSONValue?, parameters: JSONValue?) -> [SemanticDiagnostic]? {
        let rows = data.arrayValue ?? []
        switch id {
        case "color-swatch", "color-table":
            return []
        case "color-palette":
            return groups(rows, context: context, required: parameters?["layout"]?.stringValue == "groups")
        case "color-role-board":
            return duplicates(rows, by: ["role"]) + groups(rows, context: context, required: false)
                + references(context?["pairs"], ["foreground", "background"], at: "context.pairs", in: rows, by: "role")
        case "color-theme-matrix":
            return grid(rows, ("role", "roleOrder"), ("mode", "modeOrder"), context: context)
        case "direct-color-grid":
            return grid(rows, ("row", "rowOrder"), ("column", "columnOrder"), context: context)
        case "color-proportion-strip":
            return duplicates(rows, by: ["name"]) + shares(rows, whole: context?["whole"]?.numberValue)
        case "color-gradient-bar":
            return stops(rows) + increasing(parameters?["tickPositions"], at: "parameters.tickPositions")
        case "color-gradient-samples":
            return stops(rows) + increasing(parameters?["samplePositions"], at: "parameters.samplePositions")
        case "color-tone-scale":
            return increasing(rows.map { $0["index"]?.numberValue }) { "data[\($0)].index" }
        case "color-hue-wheel":
            return duplicates(rows, by: ["name"])
                + references(context?["relations"], ["from", "to"], at: "context.relations", in: rows, by: "name")
        case "color-hue-spectrum":
            return sweep(data, parameters: parameters)
        case "image-palette":
            return pixels(data["pixels"]?.arrayValue ?? [], region: parameters?["region"])
        case "color-contrast-matrix":
            return duplicates(rows, by: ["name", "use"]) + contrastPairs(rows, cards: parameters?["layout"]?.stringValue == "pairCards")
        case "color-vision-preview":
            return duplicates(rows, by: ["name"])
        default:
            return nil
        }
    }

    // MARK: Identity

    /// Rows whose fields together repeat an earlier row's.
    static func duplicates(_ rows: [JSONValue], by fields: [String]) -> [SemanticDiagnostic] {
        var first: [[String]: Int] = [:]
        var found: [SemanticDiagnostic] = []
        for (index, row) in rows.enumerated() {
            let key = fields.compactMap { row[$0]?.stringValue }
            guard key.count == fields.count else { continue }
            if let earlier = first[key] {
                found.append(SemanticDiagnostic(
                    kind: .duplicateKey, severity: .violation, path: "data[\(index)]", related: ["data[\(earlier)]"],
                    message: "\(key.joined(separator: " / ")) appears in data[\(earlier)] and data[\(index)].",
                    suggestion: "Keep one of the rows, or give them different names."))
            } else {
                first[key] = index
            }
        }
        return found
    }

    /// Members of a declared list that have to name rows, and two different ones.
    static func references(_ list: JSONValue?, _ ends: [String], at path: String, in rows: [JSONValue],
                           by field: String) -> [SemanticDiagnostic] {
        let names = rows.compactMap { $0[field]?.stringValue }
        var found: [SemanticDiagnostic] = []
        for (index, item) in (list?.arrayValue ?? []).enumerated() {
            let values = ends.compactMap { item[$0]?.stringValue }
            for end in ends {
                guard let name = item[end]?.stringValue, !names.contains(name) else { continue }
                found.append(SemanticDiagnostic(
                    kind: .unknownReference, severity: .violation, path: "\(path)[\(index)].\(end)",
                    message: "No row has the \(field) \(name).", suggestion: "Use a \(field) of the data, or add the row."))
            }
            if values.count == 2, values[0] == values[1] {
                found.append(SemanticDiagnostic(
                    kind: .contradiction, severity: .violation, path: "\(path)[\(index)]",
                    message: "\(values[0]) is related to itself.", suggestion: "Name two different rows."))
            }
        }
        return found
    }

    /// Groups are given for every row or for none, and a declared order
    /// lists exactly the groups there are.
    static func groups(_ rows: [JSONValue], context: JSONValue?, required: Bool) -> [SemanticDiagnostic] {
        let given = rows.map { $0["group"]?.stringValue }
        let present = Set(given.compactMap { $0 })
        let declared = context?["groupOrder"]?.arrayValue?.compactMap(\.stringValue)
        guard !present.isEmpty || declared != nil || required else { return [] }
        var found: [SemanticDiagnostic] = []
        for (index, group) in given.enumerated() where group == nil {
            found.append(SemanticDiagnostic(
                kind: .contradiction, severity: .violation, path: "data[\(index)]",
                message: "This row has no group, but the drawing is arranged in groups.",
                suggestion: "Give every row a group, or none."))
        }
        if let declared {
            for (index, group) in given.enumerated() {
                if let group, !declared.contains(group) {
                    found.append(outside(value: group, role: "group", path: "data[\(index)].group", declared: declared,
                                         domainPath: "context.groupOrder"))
                }
            }
            found += declared.filter { !present.contains($0) }.map { unused($0, in: "context.groupOrder") }
        }
        return found
    }

    static func unused(_ name: String, in path: String) -> SemanticDiagnostic {
        SemanticDiagnostic(kind: .emptySegment, severity: .violation, path: path,
                           message: "\(name) is declared but has no row.", suggestion: "Add its rows, or remove \(name) from \(path).")
    }

    /// Exactly one row for every pair of two declared orders.
    static func grid(_ rows: [JSONValue], _ first: (field: String, order: String), _ second: (field: String, order: String),
                     context: JSONValue?) -> [SemanticDiagnostic] {
        var found = duplicates(rows, by: [first.field, second.field])
        guard let across = context?[first.order]?.arrayValue?.compactMap(\.stringValue),
              let down = context?[second.order]?.arrayValue?.compactMap(\.stringValue) else { return found }
        var present: Set<[String]> = []
        for (index, row) in rows.enumerated() {
            guard let a = row[first.field]?.stringValue, let b = row[second.field]?.stringValue else { continue }
            present.insert([a, b])
            for (value, side, declared) in [(a, first, across), (b, second, down)] where !declared.contains(value) {
                found.append(outside(value: value, role: side.field, path: "data[\(index)].\(side.field)", declared: declared,
                                     domainPath: "context.\(side.order)"))
            }
        }
        var gaps = 0
        for a in across {
            for b in down where !present.contains([a, b]) {
                gaps += 1
                guard gaps <= maximumListedGaps else { continue }
                found.append(SemanticDiagnostic(
                    kind: .missingPair, severity: .violation, path: "data", message: "\(a) / \(b) has no row.",
                    suggestion: "Add the row; write null as its color if there is none."))
            }
        }
        if gaps > maximumListedGaps {
            found.append(SemanticDiagnostic(
                kind: .missingPair, severity: .violation, path: "data",
                message: "\(gaps - maximumListedGaps) more declared pairs have no row.", suggestion: "Complete the grid or narrow the declared orders."))
        }
        return found
    }

    // MARK: Order and amounts

    /// Numbers that have to grow from one to the next.
    static func increasing(_ values: [Double?], at path: (Int) -> String) -> [SemanticDiagnostic] {
        var found: [SemanticDiagnostic] = []
        for index in values.indices.dropFirst() {
            guard let value = values[index], let previous = values[index - 1], value <= previous else { continue }
            found.append(SemanticDiagnostic(
                kind: .outOfOrder, severity: .violation, path: path(index), related: [path(index - 1)],
                message: "\(format(value)) follows \(format(previous)); the values have to increase.",
                suggestion: "Put them in order and remove repeated ones; nothing is sorted automatically."))
        }
        return found
    }

    static func increasing(_ list: JSONValue?, at path: String) -> [SemanticDiagnostic] {
        increasing((list?.arrayValue ?? []).map(\.numberValue)) { "\(path)[\($0)]" }
    }

    static func stops(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        let positions = rows.map { $0["position"]?.numberValue }
        var found = increasing(positions) { "data[\($0)].position" }
        for (index, end, name) in [(0, 0.0, "first"), (positions.count - 1, 1.0, "last")] where positions.count > 1 {
            guard let position = positions[index], position != end else { continue }
            found.append(SemanticDiagnostic(
                kind: .incompleteRange, severity: .violation, path: "data[\(index)].position",
                message: "The \(name) stop is at \(format(position)); a gradient has colours from 0 to 1.",
                suggestion: "Move the stop to \(format(end)), or add one there."))
        }
        return found
    }

    static func shares(_ rows: [JSONValue], whole: Double?) -> [SemanticDiagnostic] {
        guard let whole else { return [] }
        let sum = rows.compactMap { $0["weight"]?.numberValue }.reduce(0, +)
        guard sum > whole * (1 + 1e-9) else { return [] }
        return [SemanticDiagnostic(
            kind: .exceedsWhole, severity: .violation, path: "data", related: ["context.whole"],
            message: "The weights add up to \(format(sum)), more than the whole of \(format(whole)).",
            suggestion: "Correct a weight or the whole; shares are never scaled to fit.")]
    }

    // MARK: Data and settings

    static func sweep(_ data: JSONValue, parameters: JSONValue?) -> [SemanticDiagnostic] {
        var found: [SemanticDiagnostic] = []
        if data["spanDegrees"]?.numberValue == 0 {
            found.append(SemanticDiagnostic(kind: .contradiction, severity: .violation, path: "data.spanDegrees",
                                            message: "A sweep of 0 degrees is a single colour.",
                                            suggestion: "Give an angle up to 360 or down to -360, or use a colour swatch."))
        }
        if parameters?["layout"]?.stringValue == "swatchStrip", parameters?["sampleCount"] == nil {
            found.append(SemanticDiagnostic(kind: .contradiction, severity: .violation, path: "parameters.layout",
                                            message: "A strip of separate colours needs their number.",
                                            suggestion: "Give a sampleCount, or draw the continuous sweep as ring or rainbowArc."))
        }
        return found
    }

    static func pixels(_ rows: [JSONValue], region: JSONValue?) -> [SemanticDiagnostic] {
        let widths = rows.map { $0.arrayValue?.count ?? 0 }
        guard let width = widths.first else { return [] }
        var found = widths.enumerated().filter { $0.element != width }.map { index, count in
            SemanticDiagnostic(kind: .contradiction, severity: .violation, path: "data.pixels[\(index)]", related: ["data.pixels[0]"],
                               message: "This row has \(count) pixels, the first one \(width).",
                               suggestion: "Give every row the same number of pixels.")
        }
        if let x = region?["x"]?.numberValue, let y = region?["y"]?.numberValue, let w = region?["width"]?.numberValue,
           let h = region?["height"]?.numberValue, x + w > Double(width) || y + h > Double(rows.count) {
            found.append(SemanticDiagnostic(kind: .contradiction, severity: .violation, path: "parameters.region",
                                            message: "The region reaches beyond the picture of \(width) × \(rows.count) pixels.",
                                            suggestion: "Choose a region inside the picture, or leave it out."))
        }
        return found
    }

    static func contrastPairs(_ rows: [JSONValue], cards: Bool) -> [SemanticDiagnostic] {
        let counts = ["foreground", "background"].map { (use: String) in (use, rows.filter { $0["use"]?.stringValue == use }.count) }
        var found = counts.filter { $0.1 == 0 }.map { use, _ in
            SemanticDiagnostic(kind: .emptySegment, severity: .violation, path: "data", message: "No row is a \(use).",
                               suggestion: "Add a colour with the use \(use).")
        }
        let pairs = counts[0].1 * counts[1].1
        if pairs > (cards ? 12 : 64) {
            found.append(SemanticDiagnostic(
                kind: .gridTooLarge, severity: .violation, path: cards ? "parameters.layout" : "data",
                message: "\(pairs) pairs are more than \(cards ? "12 cards" : "the 64 a matrix") can show.",
                suggestion: cards && pairs <= 64 ? "Use the matrix, or fewer colours." : "Use fewer colours, or split them into several drawings."))
        }
        return found
    }
}
