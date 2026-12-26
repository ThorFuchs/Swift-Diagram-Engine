// SPDX-License-Identifier: Apache-2.0

/// The rules of cards, boards and freeform compositions. A row the schemas
/// already reject is skipped here, so nothing is reported twice.
extension SemanticRules {
    /// The findings for a type of this group, or nil for any other specimen.
    static func compositionFindings(_ id: String, rows: [JSONValue], context: JSONValue?, parameters: JSONValue?) -> [SemanticDiagnostic]? {
        let prefix = "composition."
        guard id.hasPrefix(prefix) else { return nil }
        let least = context?["minimum"]?.numberValue, most = context?["maximum"]?.numberValue
        func onScale(_ fields: [String]) -> [SemanticDiagnostic] { scaled(rows, fields, from: least, to: most) }
        let cards = context?["cards"]?.arrayValue ?? []
        switch String(id.dropFirst(prefix.count)) {
        case "scalar-card", "status-card", "quotation-card", "definition-card", "callout-card", "figure-card", "figure-grid":
            return []
        case "delta-card":
            guard parameters?["deltaMode"]?.stringValue ?? "relative" == "relative", let baseline = rows.first?["baseline"]?.numberValue, baseline <= 0 else { return [] }
            return [contradiction(at: "data[0].baseline", "\(format(baseline)) can't be the whole of a relative difference.", "Choose the absolute difference, or a baseline above zero.")]
        case "progress-card":
            return onScale(["value"])
        case "range-card":
            return onScale(["lower", "upper", "reference"]) + rows.enumerated().compactMap { index, row in
                guard let lower = row["lower"]?.numberValue, let upper = row["upper"]?.numberValue, upper <= lower else { return nil }
                return contradiction(at: "data[\(index)].upper", "The interval runs from \(format(lower)) to \(format(upper)).", "End it above its start.")
            }
        case "trend-card", "checklist-card", "key-value-card":
            return repeats(rows, by: ["label"])
        case "comparison-card", "metric-strip", "metric-grid", "scorecard":
            return repeats(rows, by: ["title"])
        case "fact-sheet":
            return grouped(rows, by: "group", unique: "label", what: "facts")
        case "fact-board":
            return grouped(rows, by: "group", unique: "label", what: "facts") + filledCards(cards, at: "context.cards")
        case "executive-summary":
            return repeats(rows, by: ["title"]) + filledCards(cards, at: "context.cards")
        case "profile-sheet":
            let portrait = context?["portrait"] != nil && context?["portraitText"] == nil
                ? [contradiction(at: "context.portrait", "The portrait has no text for readers who can't see it.", "Say in context.portraitText what it shows.")] : []
            return repeats(rows, by: ["label"]) + portrait + filledCards(cards, at: "context.cards")
        case "explanatory-figure":
            return repeats(rows, by: ["term"]) + (context?["figure"].map { filledCard($0, at: "context.figure") } ?? [])
        case "card-collection", "multi-panel-figure":
            return filledCards(rows, at: "data")
        case "side-by-side":
            let panels = names(rows, "panel")
            let two = panels.count == 2 ? [] : [contradiction(at: "data", "The rows name \(panels.count) \(panels.count == 1 ? "thing" : "things").", "Name exactly two in the field panel.")]
            return two + filledCards(rows, at: "data")
        case "before-after":
            let missing = ["before", "after"].filter { !names(rows, "moment").contains($0) }
            return missing.map { contradiction(at: "data", "No card shows the time \($0) the change.", "Add one.") } + filledCards(rows, at: "data")
        case "dashboard-board":
            return grouped(rows, by: "section", unique: nil, what: "cards") + filledCards(rows, at: "data")
        case "small-multiples":
            return repeats(rows, by: ["panel", "label"]) + sameMoments(rows) + onScale(["value"])
        case "message-figure":
            return figureParts(rows)
        case "freeform":
            return tree(rows) + parts(rows)
        default:
            return nil
        }
    }

    // MARK: Scales and groups

    private static func scaled(_ rows: [JSONValue], _ fields: [String], from least: Double?, to most: Double?) -> [SemanticDiagnostic] {
        guard let least, let most else { return [] }
        guard least < most else { return [contradiction(at: "context.maximum", "The scale runs from \(format(least)) to \(format(most)).", "End it above its start.")] }
        return rows.enumerated().flatMap { index, row in
            fields.compactMap { field in
                guard let value = row[field]?.numberValue, value < least || value > most else { return nil }
                return SemanticDiagnostic(kind: .outsideDomain, severity: .violation, path: "data[\(index)].\(field)", related: ["context.minimum", "context.maximum"],
                                          message: "\(format(value)) is not between \(format(least)) and \(format(most)).", suggestion: "Correct the value, or the scale.")
            }
        }
    }

    /// At most 12 groups of 24 rows, the most that the drawing holds.
    private static func grouped(_ rows: [JSONValue], by group: String, unique: String?, what: String) -> [SemanticDiagnostic] {
        var sizes: [String: Int] = [:]
        var found = unique.map { repeats(rows, by: [group, $0]) } ?? []
        for (index, row) in rows.enumerated() {
            guard let name = row[group]?.stringValue else { continue }
            sizes[name, default: 0] += 1
            if sizes[name] == 1, sizes.count == 13 {
                found.append(contradiction(at: "data[\(index)].\(group)", "\(name) is the 13th \(group); there is room for 12.", "Merge some of them, or split the drawing."))
            }
            if sizes[name] == 25 {
                found.append(contradiction(at: "data[\(index)]", "\(name) has more than 24 \(what).", "Move some of them to another \(group)."))
            }
        }
        return found
    }

    /// Every panel has the moments of the first one, in the same order.
    private static func sameMoments(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        var order: [String] = [], moments: [String: [String]] = [:], start: [String: Int] = [:]
        for (index, row) in rows.enumerated() {
            guard let panel = row["panel"]?.stringValue, let label = row["label"]?.stringValue else { continue }
            if start[panel] == nil { order.append(panel); start[panel] = index }
            moments[panel, default: []].append(label)
        }
        guard let first = order.first else { return [] }
        return order.dropFirst().filter { moments[$0] != moments[first] }.map {
            contradiction(at: "data[\(start[$0]!)]", related: ["data[\(start[first]!)]"], "\($0) doesn't have the same moments in the same order as \(first).", "Give every panel the same moments in one order.")
        }
    }

    // MARK: Cards of several kinds

    private static func filledCards(_ cards: [JSONValue], at path: String) -> [SemanticDiagnostic] {
        cards.enumerated().flatMap { filledCard($1, at: "\(path)[\($0)]") }
    }

    private static func filledCard(_ card: JSONValue, at path: String) -> [SemanticDiagnostic] {
        let needs: [String: (Set<String>, may: Set<String>)] = [
            "metric": (["value"], ["unit"]), "trend": (["points"], ["unit"]), "status": (["status", "text"], []), "note": (["text"], []),
        ]
        guard let kind = card["card"]?.stringValue, let (must, may) = needs[kind] else { return [] }
        return ["value", "points", "unit", "status", "text"].compactMap { field in
            if card[field] == nil {
                must.contains(field) ? contradiction(at: path, "A card of the kind \(kind) needs the field \(field).", "Add it, or choose another kind.") : nil
            } else {
                must.contains(field) || may.contains(field) ? nil
                    : contradiction(at: "\(path).\(field)", "A card of the kind \(kind) doesn't show the field \(field).", "Leave it out, or make another card of it.")
            }
        }
    }

    // MARK: Message figures

    /// Every part has what it needs and nothing that it doesn't show.
    private static func figureParts(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        let members: [String: (must: Set<String>, may: Set<String>)] = [
            "diagram": (["diagram"], ["title"]), "number": (["value"], []), "point": ([], ["title"]), "quote": ([], ["speaker"]),
        ]
        let diagrams = rows.count { $0["part"]?.stringValue == "diagram" }, words = rows.count - diagrams
        var found: [SemanticDiagnostic] = []
        if !(1...4).contains(diagrams) {
            found.append(contradiction(at: "data", "\(diagrams) rows are diagrams. The figure needs 1 to 4.", diagrams == 0 ? "Add one, or choose a type without diagrams." : "Make another figure of some of them."))
        }
        if words > 8 {
            found.append(contradiction(at: "data", "\(words) rows are numbers, points or quotes. There is room for 8.", "Keep those that explain the message."))
        }
        return found + rows.enumerated().flatMap { index, row -> [SemanticDiagnostic] in
            guard let part = row["part"]?.stringValue, let (must, may) = members[part] else { return [] }
            return ["diagram", "value", "title", "speaker"].compactMap { field in
                if row[field] == nil {
                    must.contains(field) ? contradiction(at: "data[\(index)]", "A row with the part \(part) needs the field \(field).", "Add it, or choose another part.") : nil
                } else {
                    must.contains(field) || may.contains(field) ? nil
                        : contradiction(at: "data[\(index)].\(field)", "A row with the part \(part) doesn't show the field \(field).", "Leave it out, or make another row of it.")
                }
            }
        }
    }

    // MARK: Freeform

    private static func parts(_ rows: [JSONValue]) -> [SemanticDiagnostic] {
        let containers: Set = ["row", "column", "grid"]
        let holding = names(rows, "parent")
        let kinds = Dictionary(rows.compactMap { row in row["node"]?.stringValue.map { ($0, row["kind"]?.stringValue) } }, uniquingKeysWith: { first, _ in first })
        let needs = ["text": ["text"], "grid": ["columns"], "divider": ["length"], "spacer": ["length"], "rectangle": ["width", "height"], "ellipse": ["width", "height"]]
        return rows.enumerated().flatMap { index, row -> [SemanticDiagnostic] in
            guard let node = row["node"]?.stringValue, let kind = row["kind"]?.stringValue else { return [] }
            var found = (needs[kind] ?? []).filter { row[$0] == nil }.map {
                contradiction(at: "data[\(index)]", "\(node) is a \(kind) without the field \($0).", "Add it.")
            }
            if containers.contains(kind), !holding.contains(node) {
                found.append(contradiction(at: "data[\(index)]", "\(node) is a \(kind) without parts.", "Add a part, or remove the row."))
            }
            if let parent = row["parent"]?.stringValue, case let above?? = kinds[parent], !containers.contains(above) {
                found.append(contradiction(at: "data[\(index)].parent", "\(parent) is a \(above), which holds no parts.", "Name a row, a column or a grid."))
            }
            return found
        }
    }
}
