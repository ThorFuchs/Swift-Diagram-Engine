// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import DiagramEngines
import DiagramProjection
import Diagrams
import Foundation
#if canImport(GraphGraphicsCore)
import GraphGraphicsCore
#endif

/// Finds out what a drawing does with each optional member of a contract: a member that changes nothing, whatever its
/// value, is left out.
struct OptionProbe: Sendable {
    enum Outcome: String, Sendable {
        /// Some value changes the drawing.
        case drawn
        /// Values were accepted and none changed anything.
        case undrawn
        /// The engine that reads the projected source refuses each value.
        case refused
        /// No value made up here fits the contract with its rules.
        case unprobed
    }

    struct Finding: Sendable {
        var type: String, engine: String, path: String, outcome: Outcome, note: String
    }

    let projector: Projector

    /// The optional members of a contract by path, such as `data/*/icon`, with their schema.
    static func options(_ specimen: Specimen) -> [(path: [String], schema: JSONValue)] {
        var found: [(path: [String], schema: JSONValue)] = []
        func walk(_ schema: JSONValue, _ path: [String], _ depth: Int) {
            guard depth < 9 else { return }
            let required = Set(schema["required"]?.arrayValue?.compactMap(\.stringValue) ?? [])
            for (name, member) in (schema["properties"]?.objectValue ?? [:]).sorted(by: { $0.key < $1.key }) {
                let here = path + [name]
                if !required.contains(name), !found.contains(where: { $0.path == here }) { found.append((here, member)) }
                walk(member, here, depth + 1)
            }
            if let items = schema["items"] { walk(items, path + ["*"], depth + 1) }
            for key in ["prefixItems"] { schema[key]?.arrayValue?.forEach { walk($0, path + ["*"], depth + 1) } }
            for key in ["oneOf", "anyOf", "allOf"] { schema[key]?.arrayValue?.forEach { walk($0, path, depth + 1) } }
        }
        walk(specimen.input.dataSchema, ["data"], 0)
        if let context = specimen.input.contextSchema { walk(context, ["context"], 0) }
        walk(specimen.parameters.schema, ["parameters"], 0)
        return found
    }

    /// Values that may fit `schema`, the likeliest first.
    static func candidates(_ schema: JSONValue, names: [String], present: [JSONValue], depth: Int = 0) -> [JSONValue] {
        if let constant = schema["const"] { return [constant] }
        if let values = schema["enum"]?.arrayValue { return values.filter { $0 != .null } }
        for key in ["oneOf", "anyOf"] {
            if let branches = schema[key]?.arrayValue, schema["properties"] == nil {
                return branches.flatMap { candidates($0, names: names, present: present, depth: depth) }
            }
        }
        let types = schema["type"]?.arrayValue?.compactMap(\.stringValue) ?? [schema["type"]?.stringValue].compactMap { $0 }
        var values: [JSONValue] = present
        for type in types {
            switch type {
            case "boolean": values += [.bool(true), .bool(false)]
            case "number", "integer":
                let low = schema["minimum"]?.numberValue ?? schema["exclusiveMinimum"]?.numberValue
                let high = schema["maximum"]?.numberValue ?? schema["exclusiveMaximum"]?.numberValue
                let near = present.compactMap(\.numberValue).flatMap { [$0 + 1, $0 - 1, $0 * 1.25, $0 * 0.8, $0 / 2] }
                values += (near + [1, 2, 3, 0.5, 0.25, 5, 10, 50, 300, 2026] + [low, high].compactMap { $0 }).map { type == "integer" ? .number($0.rounded()) : .number($0) }
            case "string":
                values += names.map { .string($0) } + ["Zq9 probe", "2026-12-25", "2026-12-25T10:00:00Z", "10:30", "#336699", "en", "zq9-probe", "Zq"].map { .string($0) }
                values += present.compactMap(\.stringValue).map { .string($0 + " Zq9") }
            case "array":
                let item = schema["items"] ?? schema["prefixItems"]?.arrayValue?.first ?? .object(["type": .string("string")])
                for list in present.compactMap(\.arrayValue) where list.count > 1 { values += [.array(list.reversed()), .array(Array(list.dropLast()))] }
                if depth < 3 {
                    let items = candidates(item, names: names, present: [], depth: depth + 1)
                    values += items.prefix(8).map { .array([$0]) }
                    for count in 2...4 where items.count >= count { values.append(.array(Array(items.prefix(count)))) }
                    if item["type"]?.stringValue == "string" { values.append(.array(names.map { .string($0) })) }
                }
            case "object":
                let required = schema["required"]?.arrayValue?.compactMap(\.stringValue) ?? []
                let members = schema["properties"]?.objectValue ?? [:]
                let filled = required.map { name in (name, members[name].map { candidates($0, names: names, present: [], depth: depth + 1) } ?? []) }
                guard depth < 4, filled.allSatisfy({ !$0.1.isEmpty }) else { break }
                for round in 0..<4 { values.append(.object(Dictionary(uniqueKeysWithValues: filled.map { ($0.0, $0.1[round % $0.1.count]) }))) }
                if required.isEmpty {
                    for (name, member) in members.sorted(by: { $0.key < $1.key }) {
                        values += candidates(member, names: names, present: [], depth: depth + 1).prefix(3).map { .object([name: $0]) }
                    }
                }
            default: break
            }
        }
        return values
    }

    /// `value` with the member at `path` set by `change` in the objects that hold it. Nil without such an object.
    static func edit(_ value: JSONValue, _ path: ArraySlice<String>, only: Int? = nil, _ change: (JSONValue?) -> JSONValue?) -> JSONValue? {
        guard let step = path.first else { return change(value) }
        let rest = path.dropFirst()
        if step == "*" {
            guard case .array(var items) = value, !items.isEmpty else { return nil }
            var any = false
            for index in items.indices where only == nil || index == only! % items.count {
                if let next = edit(items[index], rest, change) { (items[index], any) = (next, true) }
            }
            return any ? .array(items) : nil
        }
        guard case .object(var members) = value else { return nil }
        if rest.isEmpty { members[step] = change(members[step]) } else {
            guard let next = members[step].flatMap({ edit($0, rest, only: only, change) }) else { return nil }
            members[step] = next
        }
        return .object(members)
    }

    static func values(_ value: JSONValue, _ path: ArraySlice<String>) -> [JSONValue] {
        guard let step = path.first else { return [value] }
        if step == "*" { return value.arrayValue?.flatMap { values($0, path.dropFirst()) } ?? [] }
        return value[step].map { values($0, path.dropFirst()) } ?? []
    }

    static func texts(_ value: JSONValue) -> [String] {
        switch value {
        case .string(let text): [text]
        case .array(let items): items.flatMap(texts)
        case .object(let members): members.sorted { $0.key < $1.key }.flatMap { texts($0.value) }
        default: []
        }
    }

    /// What the engine makes of a projected source, as far as this platform can tell.
    static func drawing(_ request: DiagramRequest) throws -> AnyHashable {
        #if canImport(ChartGraphicsCore) && canImport(ChartGraphicsStyles)
        if request.language == .swiftCharts { return AnyHashable([AnyHashable(try ChartGraphicsSource(request).plan), AnyHashable(request.chartSize)]) }
        #endif
        #if canImport(GraphGraphicsCore)
        if request.language == .graph {
            let source = try GraphGraphicsSource(request)
            let scene = try source.scene { id, text in
                try MeasuredNode(id: id, label: text, width: Double(text.count) * 7 + 24, height: 30)
            }
            return AnyHashable(SVGExporter(style: source.style(for: request)).svg(scene))
        }
        #endif
        return AnyHashable([AnyHashable(request.source), AnyHashable(request.chartSize)])
    }

    func findings(_ specimen: Specimen, engine: String) async -> [Finding] {
        var result: [Finding] = []
        for (path, schema) in Self.options(specimen) { result += await probe(specimen, engine, path, schema) }
        return result
    }

    /// Values for members whose schema says too little to make one up.
    static let literals: [String: [JSONValue]] = [
        "hours": [.array([.string("06:00"), .string("23:00")]), .array([.string("00:00"), .string("24:00")])],
        "scalars": [.array([.string("U+0041"), .string("U+0042")]), .array([.string("U+0061")])],
        "samplePositions": [.array([.number(0), .number(0.3), .number(1)])],
        "window": [.object(["west": .number(-10), "south": .number(35), "east": .number(30), "north": .number(60)])],
        "end": ["2026-Q2", "2026-08", "2026-12-31", "2028-02-29", "2027-06-30", "2026-12-20", "24:00"].map { .string($0) },
    ]

    /// Payloads to start from: the example, one with the required members of each row only, and one with each kind of card.
    static func bases(_ specimen: Specimen, _ path: [String]) -> [JSONValue] {
        let example = specimen.example
        guard let star = path.lastIndex(of: "*"), star == path.count - 2 else { return [example.data] }
        if specimen.id == "composition.freeform", path.last == "columns", let grid = try? JSONValue(json: """
            [{"node": "page", "kind": "grid", "length": 8, "columns": 2}, {"node": "a", "parent": "page", "kind": "text", "text": "A"},
             {"node": "b", "parent": "page", "kind": "text", "text": "B"}, {"node": "c", "parent": "page", "kind": "text", "text": "C"}]
            """) { return [grid] }
        guard path[0] == "data", let rows = example.data.arrayValue, let required = specimen.input.dataSchema["items"]?["required"]?.arrayValue?.compactMap(\.stringValue) else { return [example.data] }
        let bare = rows.map { row in JSONValue.object((row.objectValue ?? [:]).filter { required.contains($0.key) }) }
        var bases = [example.data, .array(bare), .array(Array(bare.prefix(1)))]
        if rows.isEmpty, required == ["date"] { bases = ["2028-02-29", "2026-12-24"].map { .array([.object(["date": .string($0)])]) } }
        return bases
    }

    /// The members that each kind of card has.
    static let cards: [[String: JSONValue]] = [
        ["card": .string("metric"), "value": .number(4)],
        ["card": .string("status"), "status": .string("success"), "text": .string("Open")],
        ["card": .string("note"), "text": .string("Tuesday")],
        ["card": .string("trend"), "points": .array([.object(["label": .string("Mon"), "value": .number(1)]), .object(["label": .string("Tue"), "value": .number(3)])])],
    ]

    private func probe(_ specimen: Specimen, _ engine: String, _ path: [String], _ schema: JSONValue) async -> [Finding] {
        var best: [Finding] = []
        for data in Self.bases(specimen, path) {
            let found = await probe(specimen, data: data, card: nil, engine, path, schema)
            if found.first?.outcome == .drawn { return found }
            if best.isEmpty || best.first?.outcome == .unprobed { best = found }
        }
        if ["value", "status", "text", "points", "numberFormat"].contains(path.last!), specimen.selector.model == "composition" {
            for card in Self.cards {
                let found = await probe(specimen, data: specimen.example.data, card: card, engine, path, schema)
                if found.first?.outcome == .drawn { return found }
            }
        }
        return best
    }

    private func probe(_ specimen: Specimen, data: JSONValue, card: [String: JSONValue]?, _ engine: String, _ path: [String], _ schema: JSONValue) async -> [Finding] {
        var root: JSONValue = .object(["data": data])
        if case .object(var members) = root {
            if let context = specimen.example.context { members["context"] = context } else if path[0] == "context" { members["context"] = .object([:]) }
            members["parameters"] = specimen.example.parameters ?? .object([:])
            root = .object(members)
        }
        if let card {
            for parent in [["data", "0"], ["context", "cards", "0"], ["context", "figure"]] {
                // The first card becomes one of the wanted kind.
                let list = parent.last == "0", holder = list ? Array(parent.dropLast()) : parent
                if let next = Self.edit(root, holder[...], { value in
                    func made(_ value: JSONValue) -> JSONValue {
                        guard var members = value.objectValue, members["card"] != nil else { return value }
                        for name in ["value", "unit", "points", "status", "text"] { members[name] = nil }
                        return .object(members.merging(card) { $1 })
                    }
                    if list, case .array(var items)? = value, !items.isEmpty { items[0] = made(items[0]); return .array(items) }
                    return value.map(made)
                }) { root = next }
            }
        }
        if path == ["context", "portraitText"], let next = Self.edit(root, ["context", "portrait"][...], { _ in .string("portrait") }) { root = next }
        if path == ["context", "portrait"], let next = Self.edit(root, ["context", "portraitText"][...], { _ in .string("Portrait") }) { root = next }
        // Only a scale of lines may leave out zero, and that shows only far from it.
        if specimen.id == "combined-period-series", ["leftAxis", "rightAxis"].contains(path.last!) {
            root = Self.edit(root, ["context", "series", "*", "mark"]) { _ in .string("line") } ?? root
            root = Self.edit(root, ["data", "*", "value"]) { $0?.numberValue.map { .number($0 + 100) } } ?? root
        }
        // A size needs both sides.
        if let side = ["width": "height", "height": "width"][path.last!], path.count == 2, path[0] == "parameters", specimen.parameters.schema["properties"]?[side] != nil,
           let next = Self.edit(root, ["parameters", side][...], { $0 ?? .number(500) }) { root = next }
        var names: [String] = []
        for text in Self.texts(specimen.example.data) + Self.texts(specimen.example.context ?? .null) where !names.contains(text) && names.count < 14 { names.append(text) }
        // Parents that the example leaves out.
        let schemas = Dictionary(Self.options(specimen).map { ($0.path, $0.schema) }, uniquingKeysWith: { a, _ in a })
        for count in stride(from: 2, to: path.count, by: 1) {
            let parent = Array(path.prefix(count))
            guard let schema = schemas[parent], Self.values(root, parent[...]).isEmpty else { continue }
            let made = Self.candidates(schema, names: names, present: [])
            guard let value = made.first(where: { $0.arrayValue.map { !$0.isEmpty } ?? true }) else { continue }
            if let next = Self.edit(root, parent[...], { _ in value }) { root = next }
        }
        @Sendable func draw(_ root: JSONValue?) async -> (key: AnyHashable?, refusal: String?) {
            guard let root, let data = root["data"] else { return (nil, nil) }
            let input = ProjectionInput(selector: specimen.selector, data: data, context: root["context"], parameters: root["parameters"], theme: ["theme": "editorial"],
                                        qualifications: DataQualifications(additive: true))
            let request: DiagramRequest
            do { request = try await projector.project(input, engine: engine).request } catch let error as ProjectionError {
                switch error {
                case .invalidPayload, .semanticViolations: return (nil, nil)
                default: return (nil, "\(error)")
                }
            } catch { return (nil, "\(error)") }
            do { return (try Self.drawing(request), nil) } catch { return (nil, "\(error)") }
        }
        let absent = await draw(Self.edit(root, path[...]) { _ in nil })
        let present = Self.values(root, path[...])
        var seen: [(value: JSONValue, key: AnyHashable, only: Int?)] = [], refusal: String?, refusedValues: [String] = []
        let isEnum = schema["enum"] != nil
        var candidates = (Self.literals[path.last!] ?? []) + Self.candidates(schema, names: names, present: Array(present.prefix(2)))
        if path.last == "outlines" { candidates = [projector.catalog.specimen("proportional-symbol-map")?.example.context?["outlines"]].compactMap { $0 } }
        if schema["type"]?.stringValue == "array", schema["items"]?["type"]?.stringValue == "string" {
            // An order lists each value of a field once.
            let fields = Set((root["data"]?.arrayValue ?? []).flatMap { $0.objectValue.map { Array($0.keys) } ?? [] })
            for field in fields.sorted() {
                var values: [JSONValue] = []
                for value in Self.values(root, ["data", "*", field][...]) where value.stringValue != nil && !values.contains(value) { values.append(value) }
                if values.count > 1 { candidates.insert(.array(values.reversed()), at: 0) }
            }
        }
        for value in candidates {
            for only in path.contains("*") ? [nil, 0, 1, 2, 3, 4, 5] : [nil] as [Int?] {
                let drawn = await draw(Self.edit(root, path[...], only: only) { _ in value })
                if let key = drawn.key { seen.append((value, key, only)) } else if let text = drawn.refusal { refusal = refusal ?? "\(value): \(text)"; if isEnum { refusedValues.append("\(value.stringValue ?? "?"): \(text)") } }
                if drawn.key != nil && isEnum { break }
            }
            if !isEnum || seen.count > 40, Set(seen.map(\.key) + [absent.key].compactMap { $0 }).count > 1 { break }
        }
        func finding(_ path: [String], _ outcome: Outcome, _ note: String = "") -> Finding {
            Finding(type: specimen.selector.description, engine: engine, path: path.joined(separator: "/"), outcome: outcome, note: note)
        }
        guard !seen.isEmpty else { return [finding(path, refusal == nil ? .unprobed : .refused, refusal ?? "")] }
        let keys = Set(seen.map(\.key) + [absent.key].compactMap { $0 })
        if keys.count == 1 {
            // Without a drawing that lacks the member, or with a clear refusal of the other values, nothing is lost.
            if !refusedValues.isEmpty { return refusedValues.map { finding(path, .refused, $0) } }
            return [finding(path, absent.key == nil ? .unprobed : .undrawn, "\(seen.count) values, one drawing")]
        }
        var result = [finding(path, .drawn)]
        if isEnum {
            // Two values that draw the same, although each means something of its own.
            for only in Set(seen.map(\.only)) {
                for (key, group) in Dictionary(grouping: seen.filter { $0.only == only }, by: \.key) where Set(group.map { "\($0.value)" }).count > 1 {
                    result.append(finding(path, .undrawn, "same drawing: " + group.compactMap { $0.value.stringValue ?? "\($0.value)" }.joined(separator: ", ") + (key == absent.key ? " (default)" : "")))
                }
            }
            let accepted = Set(seen.compactMap(\.value.stringValue))
            for text in refusedValues where !accepted.contains(String(text.prefix { $0 != ":" })) { result.append(finding(path, .refused, text)) }
        }
        return result
    }
}
