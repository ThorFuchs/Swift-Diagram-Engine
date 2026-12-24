// SPDX-License-Identifier: Apache-2.0
import Foundation
import Liquid

/// Filters for recipes that write a diagram language instead of JSON. Names
/// in the data are free text; these filters keep them from being read as
/// syntax.
enum GraphFilters {
    static let all = [mermaidText, c4Text, plantUMLText, dotString, alias, endpoints, outline, walk]

    // MARK: Text

    /// `mermaid_text`: text inside a Mermaid label. Characters with a meaning
    /// become Mermaid's `#NN;` entities, line breaks `<br/>`.
    static let mermaidText = LiquidFilter("mermaid_text") { value, _, _ in
        .string(mermaid(plain(value)))
    }

    static func mermaid(_ text: String) -> String {
        encode(text, newline: "<br/>", entity: { "#\($0);" }) { scalar, previous, next in
            switch scalar {
            case "\"", "#", ";", "<", ">", "`", "\\", "{", "}", "~", ":": true
            // Otherwise an entity or a list.
            case "&": next != " "
            case ".", ")": previous?.properties.numericType != nil && next == " "
            case "%", "$": previous == scalar || next == scalar || next == nil
            case "*", "-", "+": previous == nil || next == nil
            default: false
            }
        }
    }

    /// `mermaid_c4_text`: text on a shape of a Mermaid C4 diagram, which shows
    /// entities as they are written. A straight quotation mark would end the
    /// text and becomes `”`; an invisible space splits what would be read as an
    /// entity, a tag or a directive.
    static let c4Text = LiquidFilter("mermaid_c4_text") { value, _, _ in
        .string(c4(plain(value)))
    }

    static func c4(_ text: String) -> String {
        encode(text, newline: "<br/>", entity: { $0 == 0x22 ? "\u{201D}" : "\(Character(Unicode.Scalar($0)!))\u{200B}" }) { scalar, _, next in
            switch scalar {
            case "\"": true
            case "#", "&", "<", "\\", "%": next != nil && next != " "
            default: false
            }
        }
    }

    /// `plantuml_text`: text in PlantUML. Characters of its markup become
    /// `<U+XXXX>`, line breaks `\n`.
    static let plantUMLText = LiquidFilter("plantuml_text") { value, _, _ in
        .string(plantUML(plain(value)))
    }

    static func plantUML(_ text: String) -> String {
        let encoded = encode(text, newline: "\\n", entity: { "<U+" + String(format: "%04X", $0) + ">" }) { scalar, previous, next in
            switch scalar {
            case "\"", "\\", "<", ">", "{", "}", "|", "*", "~": true
            // A function or a variable of the preprocessor.
            case "%", "$": next?.properties.isAlphabetic == true || next == "_"
            case "&": next != " "
            case "/": previous == "/" || next == "/" || next == "'" || previous == nil
            case "_", "-", "=", "[", "]": previous == scalar || next == scalar || previous == nil
            case "#", "!", "'", "@", ":", ".", "+", "^": previous == nil
            default: false
            }
        }
        // A class name that ends with `<…>` would be a generic class.
        return encoded.hasSuffix(">") ? encoded + " " : encoded
    }

    /// Replaces the characters that `isSyntax` finds between their neighbours,
    /// and gives up control characters other than line breaks.
    private static func encode(_ text: String, newline: String, entity: (UInt32) -> String,
                               isSyntax: (Unicode.Scalar, Unicode.Scalar?, Unicode.Scalar?) -> Bool) -> String {
        let scalars = Array(lines(text).unicodeScalars)
        var out = ""
        for (index, scalar) in scalars.enumerated() {
            // Every line starts and ends like a text of its own.
            let previous = index == 0 || scalars[index - 1] == "\n" ? nil : scalars[index - 1]
            let next = index == scalars.count - 1 || scalars[index + 1] == "\n" ? nil : scalars[index + 1]
            if scalar == "\n" {
                out += newline
            } else if scalar.value < 0x20 {
                out += " "
            } else if isSyntax(scalar, previous, next) {
                out += entity(scalar.value)
            } else {
                out.unicodeScalars.append(scalar)
            }
        }
        return out
    }

    /// `dot_string`: a quoted Graphviz string. `&` would start an HTML entity.
    static let dotString = LiquidFilter("dot_string") { value, _, _ in
        .string(dot(plain(value)))
    }

    static func dot(_ text: String) -> String {
        "\"" + lines(text).replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "\n", with: "\\n") + "\""
    }

    private static func lines(_ text: String) -> String {
        text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
    }

    private static func plain(_ value: LiquidValue) -> String {
        guard case .string(let text) = value else { return value == .null ? "" : JSONFilter.encode(value) }
        return text
    }

    // MARK: Structure

    /// `name | alias: "n", names`: a short name such as `n3` for the text at
    /// that place in `names`, for languages whose identifiers can't be free text.
    static let alias = LiquidFilter("alias") { value, arguments, _ in
        guard arguments.count == 2, case .string(let prefix) = arguments[0], case .array(let names) = arguments[1],
              let index = names.firstIndex(of: value) else {
            throw LiquidFilterFailure("alias: \(JSONFilter.encode(value)) is not one of the names")
        }
        return .string("\(prefix)\(index)")
    }

    /// `links | endpoints`: every source and target once, in order of appearance.
    static let endpoints = LiquidFilter("endpoints") { value, _, _ in
        var seen = Set<String>()
        var names: [LiquidValue] = []
        for row in rows(value) {
            for end in ["source", "target"] {
                if case .string(let name)? = row[end], seen.insert(name).inserted { names.append(.string(name)) }
            }
        }
        return .array(names)
    }

    /// `nodes | outline`: the rows of a tree, each followed by its children,
    /// with its `depth`. The root has depth 0; siblings keep their order.
    static let outline = LiquidFilter("outline") { value, _, _ in
        func name(_ value: LiquidValue?) -> String? {
            if case .string(let text)? = value { text } else { nil }
        }
        // The root's key is nil.
        let children = Dictionary(grouping: rows(value), by: { name($0["parent"]) })
        var out: [LiquidValue] = []
        var pending = (children[nil] ?? []).reversed().map { ($0, 0) }
        while let (row, depth) = pending.popLast() {
            out.append(.object(LiquidObject(row.entries + [LiquidObject.Entry("depth", .integer(Int64(depth)))])))
            pending += (name(row["node"]).flatMap { children[$0] } ?? []).reversed().map { ($0, depth + 1) }
        }
        return .array(out)
    }

    /// `nodes | walk`: the rows of a tree as a notation with brackets writes
    /// them. Every row comes twice, before its children with the `visit`
    /// `enter` and after them with `leave`; `first` tells that no sibling came
    /// before. Rows without a parent are at the top, siblings keep their order.
    static let walk = LiquidFilter("walk") { value, _, _ in
        func name(_ value: LiquidValue?) -> String? {
            if case .string(let text)? = value { text } else { nil }
        }
        let children = Dictionary(grouping: rows(value), by: { name($0["parent"]) })
        var out: [LiquidValue] = []
        func visit(_ row: LiquidObject, _ step: String, first: Bool) {
            out.append(.object(LiquidObject(row.entries + [LiquidObject.Entry("visit", .string(step)), LiquidObject.Entry("first", .bool(first))])))
        }
        var pending = (children[nil] ?? []).enumerated().reversed().map { ($1, $0 == 0, false) }
        while let (row, first, seen) = pending.popLast() {
            visit(row, seen ? "leave" : "enter", first: first)
            if seen { continue }
            pending.append((row, first, true))
            pending += (name(row["node"]).flatMap { children[$0] } ?? []).enumerated().reversed().map { ($1, $0 == 0, false) }
        }
        return .array(out)
    }

    private static func rows(_ value: LiquidValue) -> [LiquidObject] {
        guard case .array(let items) = value else { return [] }
        return items.compactMap { if case .object(let row) = $0 { row } else { nil } }
    }
}
