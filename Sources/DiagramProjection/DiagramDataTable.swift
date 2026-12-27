// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog

/// The numbers of a diagram as a table that shares the places of its marks.
///
/// The diagram type decides whether it stands below or beside the marks. Only
/// our own renderer draws it, because it has to know where each mark stands.
public struct DiagramDataTable<Value: Hashable & Sendable>: Hashable, Sendable {
    /// A further column of the source, with one value for each row of the data.
    public struct Column: Hashable, Sendable {
        public var name: String
        /// Numbers, texts and nulls.
        public var values: [Value]

        public init(name: String, values: [Value]) {
            self.name = name
            self.values = values
        }
    }

    /// Whether the table has the sum of the values. They have to be declared additive.
    public var total: Bool
    public var columns: [Column]

    public init(total: Bool = false, columns: [Column] = []) {
        self.total = total
        self.columns = columns
    }

    func map<Other>(_ change: (Value, String) throws -> Other) rethrows -> DiagramDataTable<Other> {
        DiagramDataTable<Other>(total: total, columns: try columns.map { column in
            .init(name: column.name, values: try column.values.enumerated().map { try change($1, "data[\($0)].\(column.name)") })
        })
    }
}

extension DiagramDataTable<JSONValue> {
    /// What the renderer reads.
    var payload: JSONValue {
        .object(["total": .bool(total), "columns": .array(columns.map { .object(["name": .string($0.name), "values": .array($0.values)]) })])
    }
}
