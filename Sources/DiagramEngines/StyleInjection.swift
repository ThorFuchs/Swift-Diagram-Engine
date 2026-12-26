// SPDX-License-Identifier: Apache-2.0
import Diagrams
import Foundation

/// Text that an adapter inserted into a diagram source to carry the document
/// style, so that diagnostics can be mapped back to the source as written.
struct StyleInjection: Hashable, Sendable {
    /// The UTF-16 offset in the original source where the text was inserted.
    let utf16Offset: Int
    /// The inserted text.
    let text: String
    /// The 1-based line and column (UTF-16) of the insertion point.
    let line: Int
    let column: Int

    /// The source with the text inserted.
    func apply(to source: String) -> String {
        let utf16 = source.utf16
        let index = utf16.index(utf16.startIndex, offsetBy: utf16Offset)
        return String(source[..<index]) + text + String(source[index...])
    }

    /// A diagnostic of the styled source as a diagnostic of the original one.
    /// Positions inside the inserted text map to the insertion point.
    func restore(_ diagnostic: DiagramDiagnostic) -> DiagramDiagnostic {
        let length = text.utf16.count
        let insertedLines = text.reduce(0) { $1 == "\n" ? $0 + 1 : $0 }
        let lastLineLength = text.split(separator: "\n", omittingEmptySubsequences: false).last.map { $0.utf16.count }
            ?? length
        var result = diagnostic
        if let offset = diagnostic.utf16Offset, offset >= utf16Offset {
            result.utf16Offset = max(utf16Offset, offset - length)
        }
        guard let line = diagnostic.line, line >= self.line else { return result }
        let lastInsertedLine = self.line + insertedLines
        if line > lastInsertedLine {
            result.line = line - insertedLines
        } else if line == lastInsertedLine, let column = diagnostic.column {
            // On the line where the original text resumes.
            let resume = insertedLines == 0 ? self.column + length : lastLineLength + 1
            result.line = self.line
            result.column = column >= resume ? column - resume + self.column : self.column
        } else {
            result.line = self.line
            result.column = self.column
        }
        return result
    }

    /// The 1-based line and UTF-16 column of a UTF-16 offset in `source`.
    static func position(of offset: Int, in source: String) -> (line: Int, column: Int) {
        var line = 1, column = 1
        for unit in source.utf16.prefix(offset) {
            if unit == 0x0A { line += 1; column = 1 } else { column += 1 }
        }
        return (line, column)
    }
}

extension DiagramStyle {
    // MARK: Graphviz

    /// Graph, node and edge defaults for a DOT graph, inserted right after the
    /// graph's opening brace on the same line, so line numbers stay. Later
    /// attribute statements and the graph's own attributes win, as in DOT.
    /// Nil when the style sets nothing Graphviz uses or the source has no
    /// graph body.
    func graphvizInjection(for source: String) -> StyleInjection? {
        var text: [String: String] = [:]
        if let fontFamily { text["fontname"] = "\"\(fontFamily)\"" }
        if let fontSize { text["fontsize"] = Self.number(fontSize) }
        if let ink { text["fontcolor"] = "\"\(ink.hex)\"" }
        var graph = text, node = text, edge = text
        graph["bgcolor"] = "\"\(background?.hex ?? "transparent")\""
        if let color = accent ?? lineColor { node["color"] = "\"\(color.hex)\"" }
        if let lineColor { edge["color"] = "\"\(lineColor.hex)\"" }
        if !parts.isEmpty { addGraphvizParts(graph: &graph, node: &node, edge: &edge, source: source) }
        guard !text.isEmpty || !parts.isEmpty || accent != nil || lineColor != nil || background != nil,
              let brace = Self.graphBodyStart(in: source) else { return nil }
        func list(_ attributes: [String: String]) -> String {
            attributes.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: ", ")
        }
        var statements = "graph [\(list(graph))]; "
        if !node.isEmpty { statements += "node [\(list(node))]; " }
        if !edge.isEmpty { statements += "edge [\(list(edge))]; " }
        let position = StyleInjection.position(of: brace, in: source)
        return StyleInjection(utf16Offset: brace, text: " " + statements, line: position.line, column: position.column)
    }

    /// The UTF-16 offset just after the `{` that opens the top-level graph,
    /// skipping comments, `#` lines, quoted and HTML strings.
    static func graphBodyStart(in source: String) -> Int? {
        let units = Array(source.utf16)
        var index = 0, lineStart = true
        func at(_ i: Int) -> UInt16? { i < units.count ? units[i] : nil }
        while index < units.count {
            let unit = units[index]
            switch unit {
            case 0x0A: lineStart = true; index += 1; continue
            case 0x20, 0x09, 0x0D: index += 1; continue
            case 0x23 where lineStart:  // # line
                while index < units.count && units[index] != 0x0A { index += 1 }
                continue
            case 0x2F where at(index + 1) == 0x2F:  // //
                while index < units.count && units[index] != 0x0A { index += 1 }
                continue
            case 0x2F where at(index + 1) == 0x2A:  // /* */
                index += 2
                while index < units.count && !(units[index] == 0x2A && at(index + 1) == 0x2F) { index += 1 }
                index += 2
            case 0x22:  // "..."
                index += 1
                while index < units.count && units[index] != 0x22 {
                    index += units[index] == 0x5C ? 2 : 1
                }
                index += 1
            case 0x3C:  // <...>, nested
                var depth = 0
                repeat {
                    if units[index] == 0x3C { depth += 1 } else if units[index] == 0x3E { depth -= 1 }
                    index += 1
                } while index < units.count && depth > 0
            case 0x7B:
                return index + 1
            default:
                index += 1
            }
            lineStart = false
        }
        return nil
    }

    // MARK: PlantUML

    /// `skinparam` lines inserted right after the `@start…` line, followed by a
    /// `<style>` block for the parts. Later `skinparam` lines and styles of the
    /// source win. Nil when the style sets nothing PlantUML uses or the source
    /// has no `@start` line.
    func plantUMLInjection(for source: String) -> StyleInjection? {
        var lines: [String] = []
        if let fontFamily { lines.append("skinparam defaultFontName \(fontFamily)") }
        // PlantUML's integer skinparam drops the decimal separator (10.5 becomes 105).
        if let pixels = cssFontSize {
            lines.append("skinparam defaultFontSize \(Self.number(max(1, pixels.rounded())))")
        }
        if let ink { lines.append("skinparam defaultFontColor \(ink.opaqueHex)") }
        if let background { lines.append("skinparam BackgroundColor \(background.opaqueHex)") }
        if let lineColor {
            lines.append("skinparam ArrowColor \(lineColor.opaqueHex)")
            lines.append("skinparam SequenceLifeLineBorderColor \(lineColor.opaqueHex)")
        }
        if let accent {
            for element in ["Participant", "Actor", "Class", "Component", "Usecase", "State", "Activity", "Note",
                            "Package", "Node", "Rectangle", "Object", "Database", "Interface"] {
                lines.append("skinparam \(element)BorderColor \(accent.opaqueHex)")
            }
        }
        guard !lines.isEmpty || !parts.isEmpty else { return nil }
        // The end of the first line that starts with @start.
        var offset = 0
        for line in source.split(separator: "\n", omittingEmptySubsequences: false) {
            let length = line.utf16.count
            let start = line.trimmingCharacters(in: .whitespaces)
            if start.hasPrefix("@start") {
                lines += plantUMLPartLines(start: start, source: source)
                guard !lines.isEmpty else { return nil }
                let position = StyleInjection.position(of: offset + length, in: source)
                // Insert before the line break, so the new lines follow it.
                return StyleInjection(utf16Offset: offset + length, text: "\n" + lines.joined(separator: "\n"),
                                      line: position.line, column: position.column)
            }
            offset += length + 1
        }
        return nil
    }

    // MARK: AntV G2

    /// The G2 specification with the style as theme defaults: the accent as
    /// default color, the palette as categories, the background as view fill,
    /// and ink and line colors for axes and legends. Theme settings of the
    /// specification win. Nil when the source isn't a JSON object or the
    /// style sets nothing G2 uses; G2 themes have no font setting.
    func g2Source(for source: String) -> String? {
        var theme: [String: Any] = [:]
        if let color = accent ?? palette.first { theme["color"] = color.hex }
        if !palette.isEmpty {
            theme["category10"] = palette.map(\.hex)
            theme["category20"] = palette.map(\.hex)
        }
        if let background { theme["view"] = ["viewFill": background.hex] }
        var axis: [String: Any] = [:], legend: [String: Any] = [:]
        if let ink {
            axis["labelFill"] = ink.hex
            axis["titleFill"] = ink.hex
            legend["itemLabelFill"] = ink.hex
            legend["titleFill"] = ink.hex
        }
        if let lineColor {
            axis["lineStroke"] = lineColor.hex
            axis["tickStroke"] = lineColor.hex
            axis["gridStroke"] = lineColor.hex
        }
        if !axis.isEmpty { theme["axis"] = axis }
        if !legend.isEmpty { theme["legendCategory"] = legend }
        guard !theme.isEmpty,
              var spec = (try? JSONSerialization.jsonObject(with: Data(source.utf8))) as? [String: Any]
        else { return nil }
        spec["theme"] = Self.merge(theme, under: spec["theme"] as? [String: Any] ?? [:])
        guard let data = try? JSONSerialization.data(withJSONObject: spec, options: [.sortedKeys]) else { return nil }
        return String(decoding: data, as: UTF8.self)
    }

    // MARK: Observable Plot

    /// The Plot specification with the style's page, text and palette, where it sets neither `style` nor colors
    /// of its own. Nil when nothing changes.
    func plotSource(for source: String) -> String? {
        guard var edit = JSONTextEdit(source) else { return nil }
        var look: [String: Any] = [:]
        if let background { look["background"] = background.hex }
        if let ink { look["color"] = ink.hex }
        if let cssFontFamily { look["fontFamily"] = cssFontFamily }
        if let cssFontSize { look["fontSize"] = Self.number(cssFontSize) + "px" }
        if !look.isEmpty { edit.add("style", look, to: edit.root) }
        if !palette.isEmpty {
            let colors = palette.map(\.hex)
            if let scale = edit.root["color"] {
                if ["scheme", "interpolate"].allSatisfy({ scale[$0] == nil }) { edit.add("range", colors, to: scale) }
            } else {
                edit.add("color", ["range": colors], to: edit.root)
            }
        }
        return edit.result
    }

    // MARK: Values

    /// `defaults` with `own` on top, nested objects merged the same way.
    static func merge(_ defaults: [String: Any], under own: [String: Any]) -> [String: Any] {
        var result = defaults
        for (key, value) in own {
            if let nested = value as? [String: Any], let base = defaults[key] as? [String: Any] {
                result[key] = merge(base, under: nested)
            } else {
                result[key] = value
            }
        }
        return result
    }

    static func number(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(value)
    }
}

extension DiagramError {
    /// The error with parse positions mapped back to the source as written.
    func restored(by injection: StyleInjection?) -> DiagramError {
        guard let injection, case .parse(let diagnostic) = self else { return self }
        return .parse(injection.restore(diagnostic))
    }

    /// The error without parse positions when they refer to a rewritten source.
    func unpositioned(_ rewritten: Bool) -> DiagramError {
        guard rewritten, case .parse(let diagnostic) = self else { return self }
        return .parse(DiagramDiagnostic(message: diagnostic.message))
    }
}
