// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Foundation
import JSON

/// A document read against the catalogue: the input the projector takes, and
/// what the document says that this diagram type doesn't use.
public struct ResolvedDocument: Sendable {
    public var input: ExactProjectionInput
    /// Columns, units and orders that this diagram type doesn't read. They
    /// stay in the document; another view may use them.
    public var unused: [SelectionFinding]
}

extension Projector {
    /// Turns a document into the input of its diagram type's contract:
    /// columns become roles, their units and orders the context, options and
    /// presentation the parameters.
    ///
    /// Everything that can't be carried over is reported at once in a
    /// ``DiagramDocumentError``. The values themselves are checked when the
    /// document is projected.
    public func resolve(_ document: DiagramDocument) throws -> ResolvedDocument {
        guard let specimen = catalog.specimens(for: document.projection.type).first else {
            throw ProjectionError.unknownSelector(document.projection.type.description)
        }
        var resolver = DocumentResolver(document: document, specimen: specimen)
        return try resolver.resolve()
    }

    /// Projects a document with an engine's recipe. The document names no
    /// engine, so the same one can be drawn by each.
    public func project(_ document: DiagramDocument, engine: String) async throws -> Projection {
        try await project(resolve(document).input, engine: engine)
    }
}

extension DiagramDocument {
    /// The document for an input in the form of its diagram type's contract:
    /// the inverse of ``Projector/resolve(_:)``.
    ///
    /// Each field becomes a column that keeps its name, and gets its kind,
    /// unit and order. Use it to move a stored view, or a catalogue example,
    /// into the document format.
    public init(_ input: ExactProjectionInput, for specimen: Specimen) throws {
        var context: [String: JSON] = [:]
        input.context?.objectValue?.forEach { context[$0.key.string] = $0.value }
        var columns: [String: Column] = [:]
        var moved: Set<String> = []
        let isTable = input.data.arrayValue != nil
        for role in specimen.input.roles where isTable {
            var column = Column()
            switch role.kind {
            case .dimension: column.kind = .dimension
            case .measure: column.kind = .measure
            case .geometry, .layout, .asset, .color: break
            }
            if let unit = role.unit, let text = context[unit]?.stringValue {
                column.unit = text
                moved.insert(unit)
            }
            if let order = role.order, let values = context[order]?.arrayValue {
                column.order = values
                moved.insert(order)
            }
            columns[role.name] = column
        }
        for name in moved { context[name] = nil }

        var options: [String: JSON] = [:]
        var presentation: [String: JSON] = [:]
        let names = Dictionary(specimen.parameters.presentation.map { ($0.value, $0.key) }, uniquingKeysWith: { a, _ in a })
        input.parameters?.objectValue?.forEach { member in
            let name = member.key.string
            if let short = names[name] { presentation[short] = member.value } else { options[name] = member.value }
        }
        if let valueBreak = input.valueBreak { presentation["valueBreak"] = valueBreak }
        var data = input.data
        if let table = input.dataTable {
            var members = [JSONMember("total", value: .boolean(table.total))]
            if !table.columns.isEmpty { members.append(JSONMember("columns", value: .array(table.columns.map { .string($0.name) }))) }
            presentation["dataTable"] = .object(try JSONObject(members: members))
            // A further column goes back to the rows it came from.
            if let rows = data.arrayValue {
                data = .array(try rows.enumerated().map { index, row in
                    guard let object = row.objectValue else { return row }
                    let further = table.columns.compactMap { $0.values.indices.contains(index) ? JSONMember($0.name, value: $0.values[index]) : nil }
                    return .object(try JSONObject(members: object.map { $0 } + further))
                })
            }
        }
        let others = input.others.map { others in
            Others(label: others.label, role: others.role, entries: others.entries.map { .init(name: $0.name, value: $0.value) })
        }
        if let others = input.others, others.note {
            presentation["othersNote"] = try others.more.map { .object(try JSONObject(members: [JSONMember("more", value: .string($0))])) } ?? .boolean(true)
        }
        self.init(
            source: Source(columns: columns, content: data.arrayValue.map(Content.rows) ?? .value(data), context: context),
            projection: View(type: input.selector, options: options, additive: input.qualifications.additive, others: others),
            annotations: input.annotations, presentation: presentation, style: input.theme)
    }

    /// The catalogue's own example of a diagram type as a document.
    public init(example specimen: Specimen, style: [String: String] = [:]) throws {
        try self.init(ExactProjectionInput(
            selector: specimen.selector, data: ExactPayload.raise(specimen.example.data),
            context: specimen.example.context.map(ExactPayload.raise),
            parameters: specimen.example.parameters.map(ExactPayload.raise), theme: style), for: specimen)
    }
}

private struct DocumentResolver {
    let document: DiagramDocument
    let specimen: Specimen
    var findings: [SelectionFinding] = []
    var unused: [SelectionFinding] = []

    init(document: DiagramDocument, specimen: Specimen) {
        self.document = document
        self.specimen = specimen
    }

    mutating func report(_ rule: String, _ path: String, _ message: String, _ suggestion: String, related: [String] = []) {
        findings.append(SelectionFinding(rule: rule, path: path, related: related, message: message, suggestion: suggestion))
    }

    mutating func resolve() throws -> ResolvedDocument {
        guard document.prepare == nil else {
            // The roles name computed columns, so nothing else can be checked yet.
            report("prepare", "prepare", "The document's preparation hasn't been computed.",
                   "Call prepare(_:) of DiagramPreparation first and project the document it returns.")
            throw DiagramDocumentError(findings: findings)
        }
        if let others = document.projection.others, others.entries == nil {
            report("others", "projection.others", "The smallest members haven't been gathered yet.",
                   "Call prepare(_:) of DiagramPreparation first and project the document it returns.")
            throw DiagramDocumentError(findings: findings)
        }
        let bound = bindRoles()
        let context = context(bound)
        let parameters = parameters()
        let annotations = annotations(bound)
        let valueBreak = valueBreak()
        let dataTable = dataTable(bound)
        let others = others()
        noteUnusedColumns(bound, table: dataTable)
        guard findings.isEmpty else { throw DiagramDocumentError(findings: findings) }
        let input = ExactProjectionInput(
            selector: specimen.selector, data: try data(bound), context: try context.map(Self.object),
            parameters: try Self.object(parameters), theme: document.style, precision: .everyDigit,
            qualifications: DataQualifications(additive: document.projection.additive),
            annotations: annotations, valueBreak: valueBreak, dataTable: dataTable, others: others)
        return ResolvedDocument(input: input, unused: unused)
    }

    private static func object(_ members: [String: JSON]) throws -> JSON {
        .object(try JSONObject(members: members.sorted { $0.key < $1.key }.map { JSONMember($0.key, value: $0.value) }))
    }

    // MARK: Columns to roles

    /// The column of each role that has one.
    private mutating func bindRoles() -> [String: String] {
        let given = document.projection.roles
        guard case .rows(let rows) = document.source.content else {
            for role in given.keys.sorted() {
                report("roles", "projection.roles.\(role)", "This source has no columns.", "Leave the roles out.")
            }
            return [:]
        }
        var present = Set(document.source.columns.keys)
        for row in rows { row.objectValue?.forEach { present.insert($0.key.string) } }

        let names = specimen.input.roles.map(\.name)
        for role in given.keys.sorted() where !names.contains(role) {
            report("roles", "projection.roles.\(role)", "\(specimen.name) has no role \(role).", "Its roles are \(names.joined(separator: ", ")).")
        }
        var bound: [String: String] = [:]
        for role in specimen.input.roles {
            let path = "projection.roles.\(role.name)"
            let column = given[role.name] ?? role.name
            guard present.contains(column) else {
                if given[role.name] != nil {
                    report("roles", path, "The source has no column \(column).", "Choose one of \(present.sorted().joined(separator: ", ")).")
                } else if role.required, !rows.isEmpty {
                    report("roles", path, "No column fills \(role.name).", "Name the column to read as \(role.name).")
                }
                continue
            }
            if role.kind == .measure, document.source.columns[column]?.kind == .dimension {
                report("roles", path, "\(column) is a dimension, but \(role.name) needs a measure.",
                       "Choose a measure, or declare \(column) as one if it is a measured quantity.",
                       related: ["source.columns.\(column).kind"])
            }
            bound[role.name] = column
        }
        return bound
    }

    /// Each row with its roles' values only. Without renamed or extra
    /// columns the rows pass through untouched.
    private func data(_ bound: [String: String]) throws -> JSON {
        guard case .rows(let rows) = document.source.content else {
            if case .value(let value) = document.source.content { return value }
            return .null
        }
        let roles = bound.sorted { $0.key < $1.key }
        return .array(try rows.map { row in
            guard let object = row.objectValue else { return row }
            if object.allSatisfy({ bound[$0.key.string] == $0.key.string }),
               roles.allSatisfy({ $0.key == $0.value || object[$0.value] == nil }) { return row }
            return .object(try JSONObject(members: roles.compactMap { role, column in
                object[column].map { JSONMember(role, value: $0) }
            }))
        })
    }

    // MARK: Additions

    /// The annotations with the roles of the diagram type instead of the columns of the source.
    private mutating func annotations(_ bound: [String: String]) -> [JSON] {
        guard !document.annotations.isEmpty else { return [] }
        let words = ["change": "arrows between marks", "valueLine": "lines at a value"]
        for kind in Set(document.annotations.compactMap(\.annotationKind)).sorted() where !specimen.parameters.accepts.contains(kind) {
            report("annotations", "annotations", "\(specimen.name) takes no \(words[kind] ?? kind).", "Remove them, or choose columns, bars, a waterfall or lines.")
            return []
        }
        let roles = Dictionary(bound.map { ($1, $0) }, uniquingKeysWith: min)
        return document.annotations.enumerated().map { index, annotation in
            guard let object = annotation.objectValue else { return annotation }
            let members = object.map { member -> JSONMember in
                let end = member.key.string
                guard ["from", "to", "of"].contains(end), let place = member.value.objectValue else { return member }
                let named = place.map { fact -> JSONMember in
                    let column = fact.key.string
                    guard let role = roles[column] else {
                        report("annotations", "annotations[\(index)].\(end).\(column)", "\(specimen.name) shows no column \(column).",
                               "Name the data point by \(roles.keys.sorted().joined(separator: ", ")).")
                        return fact
                    }
                    return JSONMember(role, value: fact.value)
                }
                return JSONMember(end, value: (try? JSONObject(members: named)).map(JSON.object) ?? member.value)
            }
            return (try? JSONObject(members: members)).map(JSON.object) ?? annotation
        }
    }

    private mutating func valueBreak() -> JSON? {
        guard let value = document.presentation["valueBreak"] else { return nil }
        guard specimen.parameters.accepts.contains("valueBreak") else {
            report("presentation", "presentation.valueBreak", "\(specimen.name) takes no break in its value axis.",
                   "Remove it. Only columns, bars and waterfalls take one, because a cut would change the shape of a line or a share.")
            return nil
        }
        return value
    }

    /// The table with the values of its further columns, which no role of the diagram type reads.
    private mutating func dataTable(_ bound: [String: String]) -> DiagramDataTable<JSON>? {
        let path = "presentation.dataTable"
        guard let value = document.presentation["dataTable"], value.booleanValue != false else { return nil }
        guard specimen.parameters.accepts.contains("dataTable") else {
            report("presentation", path, "\(specimen.name) takes no data table.",
                   "Remove it. A table needs marks that stand in one row, such as columns, bars or the points of a line.")
            return nil
        }
        var table = DiagramDataTable<JSON>()
        if value.booleanValue == true { return table }
        guard let members = value.objectValue else {
            report("presentation", path, "This has to be true, false or an object.", "Write true, or { \"total\": true }.")
            return nil
        }
        for member in members where !["total", "columns"].contains(member.key.string) {
            report("presentation", "\(path).\(member.key.string)", "A data table has no \(member.key.string).", "It has total and columns.")
        }
        if let total = members["total"] {
            if let flag = total.booleanValue { table.total = flag } else { report("presentation", "\(path).total", "This has to be true or false.", "Write true for a table with a total.") }
        }
        if table.total, !specimen.parameters.accepts.contains("dataTableTotal") {
            report("presentation", "\(path).total", "The values of \(specimen.name) have no total.", "Leave the total out.")
        } else if table.total, document.projection.additive != true {
            report("presentation", "\(path).total",
                   document.projection.additive == false ? "The values are declared not to be additive, so their total means nothing." : "Nobody has confirmed that the values can be added up.",
                   document.projection.additive == false ? "Leave the total out." : "Set projection.additive to true if they can be added up, or leave the total out.",
                   related: ["projection.additive"])
        }
        guard let columns = members["columns"] else { return table }
        guard let names = columns.arrayValue, let rows = document.source.content.rows else {
            report("presentation", "\(path).columns", "This has to be a list of columns of the source.", "Write [\"stores\"], and give the source rows.")
            return table
        }
        let present = Set(rows.flatMap { $0.objectValue?.map(\.key.string) ?? [] })
        for (index, name) in names.enumerated() {
            let path = "\(path).columns[\(index)]"
            guard let name = name.stringValue, present.contains(name) else {
                report("presentation", path, "The source has no such column.", "Choose one of \(present.subtracting(bound.values).sorted().joined(separator: ", ")).")
                continue
            }
            guard !bound.values.contains(name), !table.columns.contains(where: { $0.name == name }) else {
                report("presentation", path, "\(name) is already in the table.", "Remove it here.")
                continue
            }
            let values = rows.map { $0.objectValue?[name] ?? .null }
            for (row, value) in values.enumerated() {
                switch value {
                case .number, .string, .null: continue
                case .boolean, .array, .object:
                    report("presentation", "source.rows[\(row)].\(name)", "A table shows numbers and texts only.", "Write a number or a text, or leave \(name) out of the table.", related: [path])
                }
            }
            table.columns.append(.init(name: name, values: values))
        }
        return table
    }

    /// The gathered member of a computed document, and whether its entries are written below the drawing.
    private mutating func others() -> DiagramOthers<JSON>? {
        let known = specimen.parameters.others.map(\.role)
        var note = false, more: String?
        // A type without gathered members doesn't know the setting; `parameters()` reports it.
        if let value = document.presentation["othersNote"], !known.isEmpty {
            if let flag = value.booleanValue {
                note = flag
            } else if let words = value.objectValue, words.count == 1, let text = words["more"]?.stringValue, text.contains("{count}") {
                (note, more) = (true, text)
            } else {
                report("presentation", "presentation.othersNote", "This has to be true, false or the words for entries without room.", "Write true, or { \"more\": \"and {count} more\" }.")
            }
        }
        guard let others = document.projection.others, let entries = others.entries, let label = others.label, let role = others.role else { return nil }
        guard known.contains(role) else {
            report("others", "projection.others.role", "\(specimen.name) can't gather members of \(role).",
                   known.isEmpty ? "Remove others." : "Use \(known.joined(separator: ", ")).")
            return nil
        }
        return DiagramOthers(role: role, label: label, entries: entries.map { .init(name: $0.name, value: $0.value) }, note: note, more: more)
    }

    private mutating func noteUnusedColumns(_ bound: [String: String], table: DiagramDataTable<JSON>?) {
        guard case .rows(let rows) = document.source.content else { return }
        let read = Set(bound.values).union(table?.columns.map(\.name) ?? [])
        // A column needs no declaration, so the rows can have more.
        var names = Set(document.source.columns.keys)
        for row in rows { row.objectValue?.forEach { names.insert($0.key.string) } }
        for name in names.sorted() where !read.contains(name) {
            unused.append(SelectionFinding(rule: "unusedColumn", path: "source.columns.\(name)",
                                           message: "\(specimen.name) doesn't read \(name).",
                                           suggestion: "Bind it to a role if it should be shown."))
        }
    }

    // MARK: Units and orders to context

    private mutating func context(_ bound: [String: String]) -> [String: JSON]? {
        var context = document.source.context
        /// Which column gave a member its value.
        var origin: [String: String] = Dictionary(uniqueKeysWithValues: context.keys.map { ($0, "source.context.\($0)") })
        for role in specimen.input.roles {
            guard let name = bound[role.name], let column = document.source.columns[name] else { continue }
            let path = "source.columns.\(name)"
            var facts: [(member: String?, value: JSON, path: String, what: String)] = []
            if let unit = column.unit { facts.append((role.unit, .string(unit), "\(path).unit", "unit")) }
            if let order = column.order { facts.append((role.order, .array(order), "\(path).order", "order")) }
            for fact in facts {
                guard let member = fact.member else {
                    unused.append(SelectionFinding(rule: "unusedFact", path: fact.path,
                                                   message: "\(specimen.name) doesn't read the \(fact.what) of \(role.name).",
                                                   suggestion: "Nothing needs to change; other diagram types may use it."))
                    continue
                }
                if let other = context[member], other != fact.value {
                    report("context", fact.path, "The \(fact.what) differs from \(origin[member] ?? member), and this diagram type has one for both.",
                           "Give both the same \(fact.what), or convert one of the columns first.", related: [origin[member] ?? member])
                    continue
                }
                context[member] = fact.value
                if origin[member] == nil { origin[member] = fact.path }
            }
        }
        if specimen.input.contextSchema == nil {
            for name in context.keys.sorted() {
                report("context", "source.context.\(name)", "\(specimen.name) reads no context.", "Remove \(name).")
            }
            return nil
        }
        return context
    }

    // MARK: Options and presentation to parameters

    private mutating func parameters() -> [String: JSON] {
        let options = specimen.parameters.options
        let presentation = specimen.parameters.presentation
        func list(_ names: [String]) -> String {
            names.isEmpty ? "Remove it; \(specimen.name) has none." : "\(specimen.name) has \(names.sorted().joined(separator: ", "))."
        }
        var parameters: [String: JSON] = [:]
        for (name, value) in document.projection.options.sorted(by: { $0.key < $1.key }) {
            if options.contains(name) {
                parameters[name] = value
            } else if presentation[name] != nil {
                report("options", "projection.options.\(name)", "\(name) changes only the drawing.", "Move it to presentation.")
            } else {
                report("options", "projection.options.\(name)", "\(name) is not an option of this diagram type.", list(options))
            }
        }
        for (name, value) in document.presentation.sorted(by: { $0.key < $1.key }) where !["valueBreak", "dataTable"].contains(name) && (name != "othersNote" || specimen.parameters.others.isEmpty) {
            if let parameter = presentation[name] {
                parameters[parameter] = value
            } else if options.contains(name) {
                report("presentation", "presentation.\(name)", "\(name) changes what the diagram says.", "Move it to projection.options.")
            } else {
                report("presentation", "presentation.\(name)", "\(name) is not a setting of this diagram type.", list(Array(presentation.keys)))
            }
        }
        return parameters
    }
}

extension ExactPayload {
    /// The JSON value for one of the catalogue's. Every Double has a finite
    /// decimal spelling, so this never loses anything.
    static func raise(_ value: JSONValue) throws -> JSON {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try JSON.parse(encoder.encode(value))
    }
}

extension JSON {
    /// What an annotation is: `change` or `valueLine`.
    fileprivate var annotationKind: String? { objectValue?.first { $0.key.string == "kind" }?.value.stringValue }
}
