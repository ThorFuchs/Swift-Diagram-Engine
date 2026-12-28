// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import JSON

/// One diagram as a portable, versioned JSON document that names no engine.
///
/// Each part answers one question, and none repeats another:
///
/// - ``source``: what the data is. Columns, dimensions, measures, units, rows.
/// - ``prepare``: what is computed from it first. Counts, sums, bins, shares.
/// - ``projection``: what is shown. The diagram type, which column fills which
///   role, and the options that change what is computed or selected.
/// - ``annotations``: what is pointed out. Arrows with the change from one
///   data point to another, and lines at a mean or a target.
/// - ``presentation``: how the drawing is laid out. Size, legend, grid.
/// - ``style``: how it looks. The theme.
///
/// ```json
/// {
///   "version": 1,
///   "source": {
///     "columns": {
///       "region": { "kind": "dimension", "order": ["Nord", "Süd"] },
///       "channel": { "kind": "dimension", "order": ["Direkt", "Partner"] },
///       "sales": { "kind": "measure", "unit": "Stück" }
///     },
///     "rows": [
///       { "region": "Nord", "channel": "Direkt", "sales": 125 }
///     ]
///   },
///   "projection": {
///     "type": "keyed-measures/bar/grouped-column",
///     "roles": { "category": "region", "segment": "channel", "value": "sales" }
///   },
///   "presentation": { "width": 640, "height": 360, "legend": true },
///   "style": { "theme": "editorial" }
/// }
/// ```
///
/// Reading is strict: an unknown member is an error, never ignored. Numbers
/// keep their spelling until the projection.
public struct DiagramDocument: Hashable, Sendable {
    /// The version this package reads and writes.
    public static let version = 1

    public var source: Source
    /// What is computed from the source before it is shown: a pipeline of
    /// Swift-Pivot, `{"version": 1, "steps": [{"pivot": {…}}]}`. `nil`: the
    /// rows are drawn as they are.
    ///
    /// This module carries the pipeline and doesn't read it;
    /// `Projector.prepare(_:)` of the module `DiagramPreparation` computes
    /// it. The roles then name the computed columns.
    public var prepare: JSON?
    public var projection: View
    /// What is pointed out in the drawing: arrows and lines.
    ///
    /// Arrows between two marks, each as `{"kind": "change", "from", "to",
    /// "show", "form", "position"}`. `from` and `to` name a data point by the
    /// values of its columns, so an arrow stays with its data in every order.
    /// The number is never written here; it is calculated from the data.
    ///
    /// - `show`: `percent` (default), `absolute`, `both` or `annualGrowth`.
    /// - `form`: `angled` (default) or `straight`.
    /// - `position`: `above` the marks (default), or from `middle` to middle.
    ///
    /// Lines across the plot, each as `{"kind": "valueLine", "at", "label",
    /// "of"}`. `at` is `mean`, `median` or a number such as a target, `label`
    /// its name, and `of` names one group or series for a mean, by its column.
    public var annotations: [JSON]
    /// Layout settings by their document name, such as `legend`; the diagram
    /// type's catalogue entry lists them (`Specimen.Parameters.presentation`).
    /// `valueBreak` leaves out a stretch of the value axis for an outlier,
    /// `{"from": 1000, "to": 47800}` or `"auto"`, where the type takes one
    /// (`Specimen.Parameters.accepts`). Without it an axis is never cut.
    /// `dataTable` shows the numbers as a table at the marks, `true` or `{"total": true, "columns": ["stores"]}`
    /// with further columns of the source. `othersNote` writes the entries behind ``View/others`` below the drawing,
    /// `true` or `{"more": "and {count} more"}` with the words for those without room.
    public var presentation: [String: JSON]
    /// The theme and any other modifier of Swift-Styles, such as
    /// `["theme": "midnight"]`.
    public var style: [String: String]

    public init(source: Source, prepare: JSON? = nil, projection: View, annotations: [JSON] = [], presentation: [String: JSON] = [:],
                style: [String: String] = [:]) {
        self.source = source
        self.prepare = prepare
        self.projection = projection
        self.annotations = annotations
        self.presentation = presentation
        self.style = style
    }

    /// The data and what its owner knows about it, independent of any view.
    public struct Source: Hashable, Sendable {
        /// Where the data comes from, for people; nothing is loaded from it.
        public var name: String?
        /// What is known about each column. A column without an entry can
        /// still fill a role.
        public var columns: [String: Column]
        public var content: Content
        /// Declared facts that belong to no single column, such as a
        /// coordinate system or an estimator, by the diagram type's context
        /// member. Units and orders belong to the columns.
        public var context: [String: JSON]

        public init(name: String? = nil, columns: [String: Column] = [:], content: Content, context: [String: JSON] = [:]) {
            self.name = name
            self.columns = columns
            self.content = content
            self.context = context
        }
    }

    public enum Content: Hashable, Sendable {
        /// One object per row, `rows` in JSON.
        case rows([JSON])
        /// Data that isn't a table, such as a font reference, `value` in JSON.
        case value(JSON)

        var rows: [JSON]? {
            if case .rows(let rows) = self { rows } else { nil }
        }
    }

    public struct Column: Hashable, Sendable {
        public enum Kind: String, Hashable, Sendable, CaseIterable {
            /// Identifies, groups or positions the rows.
            case dimension
            /// A measured quantity.
            case measure
        }

        public var kind: Kind?
        public var unit: String?
        /// The column's values in the order they should appear.
        public var order: [JSON]?

        public init(kind: Kind? = nil, unit: String? = nil, order: [JSON]? = nil) {
            self.kind = kind
            self.unit = unit
            self.order = order
        }
    }

    /// What is shown: the diagram type and how the columns fill it.
    public struct View: Hashable, Sendable {
        /// `model/family/profile` of the catalogue.
        public var type: ProfileSelector
        /// The column for each role. A role left out reads the column with
        /// its own name.
        public var roles: [String: String]
        /// Parameters that change what is computed or selected, such as
        /// `binWidth` (`Specimen.Parameters.options`).
        public var options: [String: JSON]
        /// Whether the measure can be added up in this grouping; `nil` while
        /// nobody has confirmed it.
        public var additive: Bool?
        /// Gathers the smallest members of a role into one. `nil`: every member is shown.
        public var others: Others?

        public init(type: ProfileSelector, roles: [String: String] = [:], options: [String: JSON] = [:], additive: Bool? = nil,
                    others: Others? = nil) {
            self.type = type
            self.roles = roles
            self.options = options
            self.additive = additive
            self.others = others
        }
    }

    /// Gathers the smallest members of a role into one, such as “Other”: `"auto"`, or
    /// `{"max": 6, "label": "Other", "role": "segment"}` with any of these members.
    ///
    /// The values are added up, so the view has to declare them additive. The largest members stay in their
    /// order, and the gathered one comes last. In a stack the sum over all columns decides, so
    /// each column gathers the same segments. `Projector.prepare(_:)` of the module `DiagramPreparation` computes it.
    public struct Others: Hashable, Sendable {
        /// How many members are shown at most, the gathered one included. With no more members than that nothing
        /// is gathered. `nil`: as many as the diagram type recommends (`Specimen.Parameters.others`).
        public var max: Int?
        /// The name of the gathered member; `nil` is “Other”. A member that has this name already is gathered too.
        public var label: String?
        /// The role whose members are gathered. `nil`: the first that the diagram type names.
        public var role: String?
        /// What was gathered, the largest first, once it is computed. The rows then have the sum under ``label``.
        public var entries: [Entry]?

        public init(max: Int? = nil, label: String? = nil, role: String? = nil, entries: [Entry]? = nil) {
            self.max = max
            self.label = label
            self.role = role
            self.entries = entries
        }

        public struct Entry: Hashable, Sendable {
            public var name: String
            public var value: JSON

            public init(name: String, value: JSON) {
                self.name = name
                self.value = value
            }
        }
    }
}

/// Why a document can't be read or projected: every finding, each with its
/// location in the document and a correction.
public struct DiagramDocumentError: Error, Hashable, Sendable, CustomStringConvertible {
    public var findings: [SelectionFinding]

    public init(findings: [SelectionFinding]) {
        self.findings = findings
    }

    public var description: String {
        findings.map { "\($0.path): \($0.message) \($0.suggestion)" }.joined(separator: "\n")
    }
}

// MARK: - JSON

extension DiagramDocument {
    /// Reads a document from JSON text.
    public init(parsing text: String) throws {
        try self.init(json: JSON.parse(text))
    }

    /// Reads a document and reports everything that doesn't belong in it.
    public init(json: JSON) throws {
        var reader = DocumentReader()
        let document = reader.document(json)
        guard reader.findings.isEmpty, let document else { throw DiagramDocumentError(findings: reader.findings) }
        self = document
    }

    /// The document as JSON. Empty parts are left out, except the columns.
    public var json: JSON {
        get throws {
            var columns: [String: JSON] = [:]
            for (name, column) in source.columns {
                var members: [String: JSON] = [:]
                members["kind"] = column.kind.map { .string($0.rawValue) }
                members["unit"] = column.unit.map(JSON.string)
                members["order"] = column.order.map(JSON.array)
                columns[name] = try Self.object(members)
            }
            var source: [String: JSON] = ["columns": try Self.object(columns)]
            source["name"] = self.source.name.map(JSON.string)
            switch self.source.content {
            case .rows(let rows): source["rows"] = .array(rows)
            case .value(let value): source["value"] = value
            }
            if !self.source.context.isEmpty { source["context"] = try Self.object(self.source.context) }

            var projection: [String: JSON] = ["type": .string(self.projection.type.description)]
            if !self.projection.roles.isEmpty {
                projection["roles"] = try Self.object(self.projection.roles.mapValues(JSON.string))
            }
            if !self.projection.options.isEmpty { projection["options"] = try Self.object(self.projection.options) }
            projection["additive"] = self.projection.additive.map(JSON.boolean)
            projection["others"] = try self.projection.others.map { others in
                guard others != Others() else { return .string("auto") }
                var members: [String: JSON] = [:]
                members["max"] = try others.max.map { try JSON.parse(String($0)) }
                members["label"] = others.label.map(JSON.string)
                members["role"] = others.role.map(JSON.string)
                members["entries"] = try others.entries.map { .array(try $0.map { try Self.object(["name": .string($0.name), "value": $0.value]) }) }
                return try Self.object(members, first: ["role", "max", "label"])
            }

            var members: [JSONMember] = [
                JSONMember("version", value: try JSON.parse(String(Self.version))),
                JSONMember("source", value: try Self.object(source, first: ["name", "columns", "context"])),
            ]
            if let prepare { members.append(JSONMember("prepare", value: prepare)) }
            members.append(JSONMember("projection", value: try Self.object(projection, first: ["type", "roles"])))
            if !annotations.isEmpty { members.append(JSONMember("annotations", value: .array(annotations))) }
            if !presentation.isEmpty { members.append(JSONMember("presentation", value: try Self.object(presentation))) }
            if !style.isEmpty { members.append(JSONMember("style", value: try Self.object(style.mapValues(JSON.string)))) }
            return .object(try JSONObject(members: members))
        }
    }

    /// The document as readable JSON text; the same document gives the same text.
    public func text(indentation: Int? = 2) throws -> String {
        try JSONWriter(options: JSONWritingOptions(indentation: indentation, numberStyle: .preserved)).writeString(json)
    }

    private static func object(_ members: [String: JSON], first: [String] = []) throws -> JSON {
        let names = first.filter { members[$0] != nil } + members.keys.filter { !first.contains($0) }.sorted()
        return .object(try JSONObject(members: names.map { JSONMember($0, value: members[$0]!) }))
    }
}

/// Reads the document's structure and collects every finding instead of
/// stopping at the first.
private struct DocumentReader {
    var findings: [SelectionFinding] = []

    mutating func report(_ path: String, _ message: String, _ suggestion: String) {
        findings.append(SelectionFinding(rule: "document", path: path, message: message, suggestion: suggestion))
    }

    /// The members of an object, after reporting the ones it can't have.
    mutating func members(_ value: JSON?, at path: String, allowed: [String]? = nil) -> [String: JSON]? {
        guard let value else { return [:] }
        guard let object = value.objectValue else {
            report(path, "This has to be an object.", "Write it as { … }.")
            return nil
        }
        var members: [String: JSON] = [:]
        for member in object {
            let name = member.key.string
            if let allowed, !allowed.contains(name) {
                report(path.isEmpty ? name : "\(path).\(name)", "\(name) is not part of \(path.isEmpty ? "a diagram document" : path).",
                       "Use \(allowed.joined(separator: ", ")).")
            }
            members[name] = member.value
        }
        return members
    }

    mutating func string(_ value: JSON?, at path: String) -> String? {
        guard let value else { return nil }
        guard let text = value.stringValue, !text.isEmpty else {
            report(path, "This has to be a text.", "Write a text in quotes, or leave the member out.")
            return nil
        }
        return text
    }

    mutating func strings(_ value: JSON?, at path: String) -> [String: String] {
        var result: [String: String] = [:]
        for (name, value) in members(value, at: path) ?? [:] {
            result[name] = string(value, at: "\(path).\(name)")
        }
        return result
    }

    mutating func document(_ json: JSON) -> DiagramDocument? {
        guard let root = members(json, at: "", allowed: ["version", "source", "prepare", "projection", "annotations", "presentation", "style"]) else { return nil }
        guard root["version"]?.intValue == DiagramDocument.version else {
            // Another version may mean something else by the same members.
            findings = []
            report("version", root["version"] == nil ? "The document has no version." : "This version can't be read.",
                   "This package reads version \(DiagramDocument.version).")
            return nil
        }
        let source = source(root["source"])
        let prepare = root["prepare"]
        if let prepare, prepare.objectValue == nil {
            report("prepare", "The preparation has to be an object.", "Write { \"version\": 1, \"steps\": [ … ] }.")
        }
        let view = view(root["projection"])
        let annotations = annotations(root["annotations"])
        let presentation = members(root["presentation"], at: "presentation")
        let style = strings(root["style"], at: "style")
        guard let source, let view, let presentation else { return nil }
        return DiagramDocument(source: source, prepare: prepare, projection: view, annotations: annotations, presentation: presentation, style: style)
    }

    private mutating func annotations(_ json: JSON?) -> [JSON] {
        guard let json else { return [] }
        guard let list = json.arrayValue else {
            report("annotations", "This has to be a list.", "Write it as [ … ].")
            return []
        }
        for (index, annotation) in list.enumerated() {
            let path = "annotations[\(index)]"
            let isLine = annotation.objectValue?.first { $0.key.string == "kind" }?.value.stringValue == "valueLine"
            guard let members = members(annotation, at: path, allowed: isLine ? ["kind", "at", "of", "label"] : ["kind", "from", "to", "show", "form", "position"]) else { continue }
            func choice(_ name: String, _ choices: [String], required: Bool = false) {
                guard let value = members[name] else {
                    if required { report("\(path).\(name)", "\(name) is missing.", "Use \(choices.joined(separator: ", ")).") }
                    return
                }
                guard let text = value.stringValue, choices.contains(text) else {
                    report("\(path).\(name)", "This is not a \(name) of an annotation.", "Use \(choices.joined(separator: ", ")).")
                    return
                }
            }
            if isLine {
                if members["at"]?.numberValue == nil { choice("at", ["mean", "median"], required: true) }
                if let label = members["label"], label.stringValue?.isEmpty ?? true { report("\(path).label", "The name of the line has to be text.", "Write it as \"Target\", or leave it out.") }
                if let of = members["of"], of.objectValue?.count != 1 { report("\(path).of", "This names no group of values.", "Name one by its column, such as { \"region\": \"North\" }.") }
                continue
            }
            choice("kind", ["change", "valueLine"], required: true)
            choice("show", ["percent", "absolute", "both", "annualGrowth"])
            choice("form", ["angled", "straight"])
            choice("position", ["above", "middle"])
            for end in ["from", "to"] where (members[end]?.objectValue?.isEmpty ?? true) {
                report("\(path).\(end)", "No data point is named.", "Name it by its columns, such as { \"year\": \"2021\" }.")
            }
        }
        return list
    }

    private mutating func source(_ json: JSON?) -> DiagramDocument.Source? {
        guard let json else {
            report("source", "The document has no source.", "Add the columns and rows.")
            return nil
        }
        guard let members = members(json, at: "source", allowed: ["name", "columns", "rows", "value", "context"]) else { return nil }
        var columns: [String: DiagramDocument.Column] = [:]
        for (name, value) in self.members(members["columns"], at: "source.columns") ?? [:] {
            columns[name] = column(value, at: "source.columns.\(name)")
        }
        let name = string(members["name"], at: "source.name")
        let context = self.members(members["context"], at: "source.context") ?? [:]
        let content: DiagramDocument.Content
        switch (members["rows"], members["value"]) {
        case (let rows?, nil):
            guard let rows = rows.arrayValue else {
                report("source.rows", "The rows have to be a list.", "Write one object per row, or use value for data that isn't a table.")
                return nil
            }
            for (index, row) in rows.enumerated() where row.objectValue == nil {
                report("source.rows[\(index)]", "A row has to be an object.", "Write each value under its column's name.")
            }
            content = .rows(rows)
        case (nil, let value?):
            content = .value(value)
        case (nil, nil):
            report("source.rows", "The source has no data.", "Add rows.")
            return nil
        case (_?, _?):
            report("source.value", "The source has both rows and a value.", "Keep one of them.")
            return nil
        }
        return DiagramDocument.Source(name: name, columns: columns, content: content, context: context)
    }

    private mutating func column(_ json: JSON, at path: String) -> DiagramDocument.Column? {
        guard let members = members(json, at: path, allowed: ["kind", "unit", "order"]) else { return nil }
        var kind: DiagramDocument.Column.Kind?
        if let text = string(members["kind"], at: "\(path).kind") {
            kind = DiagramDocument.Column.Kind(rawValue: text)
            if kind == nil { report("\(path).kind", "\(text) is not a kind of column.", "Use dimension or measure.") }
        }
        var order: [JSON]?
        if let value = members["order"] {
            order = value.arrayValue
            if order == nil { report("\(path).order", "The order has to be a list.", "List the column's values in order.") }
        }
        return DiagramDocument.Column(kind: kind, unit: string(members["unit"], at: "\(path).unit"), order: order)
    }

    private mutating func view(_ json: JSON?) -> DiagramDocument.View? {
        guard let json else {
            report("projection", "The document has no projection.", "Add the diagram type and its roles.")
            return nil
        }
        guard let members = members(json, at: "projection", allowed: ["type", "roles", "options", "additive", "others"]) else { return nil }
        let roles = strings(members["roles"], at: "projection.roles")
        let options = self.members(members["options"], at: "projection.options") ?? [:]
        var additive: Bool?
        if let value = members["additive"] {
            additive = value.booleanValue
            if additive == nil {
                report("projection.additive", "This has to be true or false.", "Leave it out while it isn't confirmed.")
            }
        }
        let others = others(members["others"], at: "projection.others")
        guard let type = string(members["type"], at: "projection.type").flatMap({ ProfileSelector($0) }) else {
            report("projection.type", "The projection names no diagram type.", "Use model/family/profile, such as keyed-measures/bar/grouped-column.")
            return nil
        }
        return DiagramDocument.View(type: type, roles: roles, options: options, additive: additive, others: others)
    }

    private mutating func others(_ json: JSON?, at path: String) -> DiagramDocument.Others? {
        guard let json else { return nil }
        if json.stringValue == "auto" { return DiagramDocument.Others() }
        guard json.objectValue != nil else {
            report(path, "This has to be \"auto\" or an object.", "Write \"auto\", or { \"max\": 6 }.")
            return nil
        }
        let members = members(json, at: path, allowed: ["max", "label", "role", "entries"]) ?? [:]
        var others = DiagramDocument.Others(label: string(members["label"], at: "\(path).label"), role: string(members["role"], at: "\(path).role"))
        if let value = members["max"] {
            others.max = value.intValue
            if (others.max ?? 0) < 2 {
                report("\(path).max", "This has to be a whole number from 2 on.", "The number counts the gathered member, so 6 shows the five largest and that one.")
            }
        }
        if let value = members["entries"] {
            let entries = value.arrayValue?.compactMap { entry -> DiagramDocument.Others.Entry? in
                guard let object = entry.objectValue, object.count == 2, let name = object["name"]?.stringValue, let number = object["value"], number.numberValue != nil else { return nil }
                return .init(name: name, value: number)
            }
            if let entries, entries.count == value.arrayValue?.count, others.label != nil, others.role != nil {
                others.entries = entries
            } else {
                report("\(path).entries", "These are the gathered members of a computed document, each with its name and number, together with label and role.",
                       "Leave them out; prepare(_:) computes them.")
            }
        }
        return others
    }
}
