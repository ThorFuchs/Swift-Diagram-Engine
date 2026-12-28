// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog

/// The member that stands for several small ones, such as “Other”. The data has their sum under its label, after all others.
///
/// Every engine draws it last and in grey. A note with the entries is drawn by our own renderer only; for another engine
/// it is in ``Projection/othersNote``.
public struct DiagramOthers<Value: Hashable & Sendable>: Hashable, Sendable {
    public struct Entry: Hashable, Sendable {
        public var name: String
        /// A number.
        public var value: Value

        public init(name: String, value: Value) {
            self.name = name
            self.value = value
        }
    }

    public var role: String
    public var label: String
    /// The largest first. Empty if the data had this member from the beginning.
    public var entries: [Entry]
    /// Whether the entries are written below the drawing.
    public var note: Bool
    /// The words for entries that have no room in the note, with `{count}` for their number. `nil`: “and {count} more”.
    public var more: String?

    public init(role: String, label: String, entries: [Entry] = [], note: Bool = false, more: String? = nil) {
        self.role = role
        self.label = label
        self.entries = entries
        self.note = note
        self.more = more
    }

    func map<Other>(_ change: (Value, String) throws -> Other) rethrows -> DiagramOthers<Other> {
        DiagramOthers<Other>(role: role, label: label, entries: try entries.enumerated().map { index, entry in
            .init(name: entry.name, value: try change(entry.value, "projection.others.entries[\(index)].value"))
        }, note: note, more: more)
    }
}

extension DiagramOthers<JSONValue> {
    /// What the renderer reads.
    var payload: JSONValue {
        .object(["role": .string(role), "label": .string(label), "note": note ? more.map { .object(["more": .string($0)]) } ?? .bool(true) : .bool(false),
                 "entries": .array(entries.map { .object(["name": .string($0.name), "value": $0.value]) })])
    }

    /// The whole note: every entry with its number.
    var text: String? {
        guard note, !entries.isEmpty else { return nil }
        return "\(label): " + entries.map { entry in
            let number = entry.value.numberValue ?? 0
            return "\(entry.name) \(Int(exactly: number).map(String.init) ?? "\(number)")"
        }.joined(separator: ", ")
    }

    /// The colours for the members of the role in their order: those of the palette, and grey for this one.
    func palette(_ style: StyleRoles, data: JSONValue, context: JSONValue?, order: String) -> [String] {
        var names = context?[order]?.arrayValue?.compactMap(\.stringValue) ?? []
        if names.isEmpty {
            var seen: Set<String> = []
            names = (data.arrayValue ?? []).compactMap { $0[role]?.stringValue }.filter { seen.insert($0).inserted }
        }
        guard !style.palette.isEmpty else { return [] }
        var used = 0
        return names.map { name in
            if name == label { return style.gathered }
            defer { used += 1 }
            return style.color(at: used)
        }
    }
}
