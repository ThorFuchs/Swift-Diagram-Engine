// SPDX-License-Identifier: Apache-2.0
import Foundation

/// Changes a JSON text in place: adds members, replaces values and leaves every other character alone,
/// so numbers keep their digits and diagnostics keep their line numbers.
struct JSONTextEdit {
    struct Node {
        enum Kind {
            case object([Member])
            case array([Node])
            case string(String)
            case other
        }

        /// Where the value stands, in UTF-8 bytes.
        let range: Range<Int>
        let kind: Kind

        subscript(_ key: String) -> Node? { members.last { $0.key == key }?.value }

        var members: [Member] {
            if case .object(let members) = kind { members } else { [] }
        }
        var elements: [Node]? {
            if case .array(let elements) = kind { elements } else { nil }
        }
        var string: String? {
            if case .string(let text) = kind { text } else { nil }
        }
        var isObject: Bool {
            if case .object = kind { true } else { false }
        }
    }

    struct Member {
        let key: String
        let keyRange: Range<Int>
        let value: Node
    }

    private let bytes: [UInt8]
    let root: Node
    private var additions: [Int: (members: [String], isEmpty: Bool)] = [:]
    private var replacements: [(range: Range<Int>, text: String)] = []

    /// Nil unless `source` is a JSON object.
    init?(_ source: String) {
        guard (try? JSONSerialization.jsonObject(with: Data(source.utf8))) is [String: Any] else { return nil }
        bytes = Array(source.utf8)
        var reader = Reader(bytes: bytes)
        root = reader.value()
        guard root.isObject else { return nil }
    }

    func text(_ range: Range<Int>) -> String { String(decoding: bytes[range], as: UTF8.self) }

    /// The value as `JSONSerialization` reads it.
    func number(_ node: Node?) -> Double? {
        guard let node, case .other = node.kind else { return nil }
        return Double(text(node.range))
    }

    /// Adds `key` to `object` unless it is there.
    mutating func add(_ key: String, _ value: Any, to object: Node) {
        guard object.isObject, object[key] == nil, let member = ThemedSource.fragment([(key, value)]) else { return }
        additions[object.range.lowerBound, default: ([], object.members.isEmpty)].members.append(member)
    }

    /// Adds the members of `defaults` that `object` lacks, also in nested objects. What the text says wins.
    mutating func merge(_ defaults: [String: Any], into object: Node) {
        for key in defaults.keys.sorted() {
            if let own = object[key] {
                if let nested = defaults[key] as? [String: Any], own.isObject { merge(nested, into: own) }
            } else {
                add(key, defaults[key]!, to: object)
            }
        }
    }

    mutating func replace(_ range: Range<Int>, with text: String) { replacements.append((range, text)) }

    mutating func replace(_ node: Node, with value: Any) {
        guard let data = try? JSONSerialization.data(withJSONObject: value, options: [.fragmentsAllowed, .sortedKeys, .withoutEscapingSlashes])
        else { return }
        replace(node.range, with: String(decoding: data, as: UTF8.self))
    }

    /// The changed text, or nil when nothing changes.
    var result: String? {
        guard !additions.isEmpty || !replacements.isEmpty else { return nil }
        var edits = replacements
        for (open, new) in additions {
            edits.append((open + 1..<open + 1, new.members.joined(separator: ", ") + (new.isEmpty ? "" : ", ")))
        }
        // From the front, so that a replacement that covers another edit drops it.
        edits.sort { ($0.range.lowerBound, $1.range.upperBound) < ($1.range.lowerBound, $0.range.upperBound) }
        var output: [UInt8] = [], position = 0
        for edit in edits where edit.range.lowerBound >= position {
            output += bytes[position..<edit.range.lowerBound]
            output += Array(edit.text.utf8)
            position = edit.range.upperBound
        }
        output += bytes[position...]
        return String(decoding: output, as: UTF8.self)
    }

    /// Reads a text that is known to be valid JSON.
    private struct Reader {
        let bytes: [UInt8]
        var index = 0

        mutating func skipSpace() {
            while index < bytes.count, [0x20, 0x0A, 0x0D, 0x09].contains(bytes[index]) { index += 1 }
        }

        mutating func value() -> Node {
            skipSpace()
            let start = index
            switch index < bytes.count ? bytes[index] : 0 {
            case UInt8(ascii: "{"):
                var members: [Member] = []
                index += 1
                while next(UInt8(ascii: "}")) {
                    let (key, range) = text()
                    skipSpace()
                    index += 1  // The colon.
                    members.append(Member(key: key, keyRange: range, value: value()))
                }
                return Node(range: start..<index, kind: .object(members))
            case UInt8(ascii: "["):
                var elements: [Node] = []
                index += 1
                while next(UInt8(ascii: "]")) { elements.append(value()) }
                return Node(range: start..<index, kind: .array(elements))
            case UInt8(ascii: "\""):
                let (string, range) = text()
                return Node(range: range, kind: .string(string))
            default:
                while index < bytes.count, !",]} \n\r\t".utf8.contains(bytes[index]) { index += 1 }
                return Node(range: start..<index, kind: .other)
            }
        }

        /// Moves to the next entry of an object or array. False, and past the bracket, at its end.
        private mutating func next(_ close: UInt8) -> Bool {
            skipSpace()
            if index < bytes.count, bytes[index] == UInt8(ascii: ",") { index += 1; skipSpace() }
            guard index < bytes.count, bytes[index] != close else { index += 1; return false }
            return true
        }

        private mutating func text() -> (String, Range<Int>) {
            let start = index
            index += 1
            while index < bytes.count, bytes[index] != UInt8(ascii: "\"") { index += bytes[index] == UInt8(ascii: "\\") ? 2 : 1 }
            index = min(index + 1, bytes.count)
            let raw = bytes[start..<index]
            let string = raw.contains(UInt8(ascii: "\\"))
                ? (try? JSONSerialization.jsonObject(with: Data(raw), options: .fragmentsAllowed)) as? String ?? ""
                : String(decoding: raw.dropFirst().dropLast(), as: UTF8.self)
            return (string, start..<index)
        }
    }
}
