// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Foundation

/// An optional member of a payload that the chosen engine doesn't draw.
///
/// The catalogue says what a diagram type can carry. Not every engine draws all of it, and a newer catalogue can carry
/// more than this package knows. Neither is left out silently: what changes the statement of a drawing is refused with
/// ``ProjectionError/optionsNotDrawn(_:)``, and what changes only its look is listed in ``Projection/leftOut``.
public struct OptionFinding: Hashable, Sendable, CustomStringConvertible {
    public enum Effect: String, Hashable, Sendable, Codable {
        /// The drawing would say less than the data. Nothing is projected.
        case refused
        /// The drawing is right without it. The projection goes ahead.
        case noted
    }

    /// Where the payload has it first, such as `data[2].icon`.
    public var path: String
    /// The member in the contract, such as `data/*/icon`, or one of its listed values, such as
    /// `parameters/arrangement=stairs`.
    public var option: String
    /// The catalogue engine that was asked for.
    public var engine: String
    /// The engines with a recipe that draws it.
    public var engines: [String]
    public var effect: Effect
    public var message: String

    public var suggestion: String {
        engines.isEmpty ? "Remove it, or draw it with a version that knows it." : "Draw it with \(engines.joined(separator: " or ")), or remove it."
    }

    public var description: String { "\(path): \(message) \(suggestion)" }
}

/// What the bundled recipes were written for, and what they leave out of it (Docs/Options.md).
struct OptionIndex: Sendable {
    /// A row of `left-out-options.json`.
    struct LeftOut: Decodable, Sendable {
        /// The selector of a type, or a model with `/*`.
        var type: String
        var engine: String
        var option: String
        var effect: OptionFinding.Effect
        var reason: String
        /// Whether the drawing shows something of it. The reason says what is missing.
        var isPartial: Bool?

        func covers(_ selector: String) -> Bool {
            type.hasSuffix("/*") ? selector.hasPrefix(type.dropLast()) : selector == type
        }
    }

    /// The contracts at the time of the recipes: each member of a type, with its listed values.
    struct Known: Decodable, Sendable {
        var catalogue: String
        var types: [String: [String: [String]]]
    }

    var known: Known
    var leftOut: [LeftOut]

    static func bundled() throws -> OptionIndex { try shared.get() }

    private static let shared = Result {
        func read<Value: Decodable>(_ name: String) throws -> Value {
            guard let url = Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Resources")
                ?? Bundle.module.url(forResource: name, withExtension: "json") else {
                throw ProjectionError.missingResource("\(name).json")
            }
            return try JSONDecoder().decode(Value.self, from: Data(contentsOf: url))
        }
        return try OptionIndex(known: read("known-options"), leftOut: read("left-out-options"))
    }

    /// The members of a contract, each with its listed values. `tools/record_options.py` does the same walk.
    static func members(_ specimen: Specimen) -> [String: Set<String>] {
        var found: [String: Set<String>] = [:]
        func walk(_ schema: JSONValue, _ path: String) {
            let values = schema["enum"]?.arrayValue?.compactMap(\.stringValue) ?? []
            if !values.isEmpty { found[path, default: []].formUnion(values) }
            for (name, member) in schema["properties"]?.objectValue ?? [:] {
                found["\(path)/\(name)", default: []].formUnion([])
                walk(member, "\(path)/\(name)")
            }
            if let items = schema["items"] { walk(items, "\(path)/*") }
            for item in schema["prefixItems"]?.arrayValue ?? [] { walk(item, "\(path)/*") }
            for key in ["oneOf", "anyOf", "allOf"] { schema[key]?.arrayValue?.forEach { walk($0, path) } }
        }
        walk(specimen.input.dataSchema, "data")
        if let context = specimen.input.contextSchema { walk(context, "context") }
        walk(specimen.parameters.schema, "parameters")
        return found
    }

    /// What `engine` can't draw of `specimen`, with the reason. A member of a newer catalogue is refused, because no
    /// recipe of this package has seen it. Without a record of the type there is nothing to compare with.
    func missing(_ specimen: Specimen, engine: String) -> [LeftOut] {
        let selector = specimen.selector.description
        var result = leftOut.filter { $0.engine == engine && $0.covers(selector) }
        guard let recorded = known.types[selector] else { return result }
        func unknown(_ option: String) {
            result.append(LeftOut(type: selector, engine: engine, option: option, effect: .refused,
                                  reason: "This version draws the contracts of Swift-Diagram-Catalog \(known.catalogue), which don't have it."))
        }
        for (path, values) in Self.members(specimen).sorted(by: { $0.key < $1.key }) {
            if let before = recorded[path] {
                // A member that had no list before took any text.
                if !before.isEmpty { values.subtracting(before).sorted().forEach { unknown("\(path)=\($0)") } }
            } else if !path.hasSuffix("/*") {
                // Below another unknown member, that one says it already.
                var parent = path.split(separator: "/").dropLast()
                while parent.last == "*" { parent.removeLast() }
                if parent.count == 1 || recorded[parent.joined(separator: "/")] != nil { unknown(path) }
            }
        }
        return result
    }

    /// Where `payload` has `option` first, in the catalogue's notation. An empty list and null say nothing.
    static func first(_ option: String, in payload: JSONValue?) -> String? {
        let parts = option.split(separator: "=", maxSplits: 1).map(String.init)
        func find(_ value: JSONValue, _ steps: ArraySlice<Substring>, _ path: String) -> String? {
            guard let step = steps.first else {
                if parts.count == 2 { return value.stringValue == parts[1] ? path : nil }
                return value == .null || value.arrayValue?.isEmpty == true ? nil : path
            }
            if step == "*" {
                for (index, item) in (value.arrayValue ?? []).enumerated() {
                    if let found = find(item, steps.dropFirst(), "\(path)[\(index)]") { return found }
                }
                return nil
            }
            return value[String(step)].flatMap { find($0, steps.dropFirst(), "\(path).\(step)") }
        }
        let steps = parts[0].split(separator: "/")
        return payload.flatMap { find($0, steps.dropFirst(), String(steps[0])) }
    }
}

extension Projector {
    /// The members of `input` that `engine` doesn't draw, before anything is drawn. Projecting throws those whose
    /// effect is ``OptionFinding/Effect/refused`` and lists the others in ``Projection/leftOut``.
    ///
    /// Recipes of your own aren't checked, because only you know what they draw.
    public func undrawnOptions(_ input: ProjectionInput, engine: String) throws -> [OptionFinding] {
        guard let specimen = catalog.specimens(for: input.selector).first else {
            throw ProjectionError.unknownSelector(input.selector.description)
        }
        guard let recipe = recipes.recipe(specimen: specimen.id, engine: engine) else {
            throw ProjectionError.noRecipe(specimen: specimen.id, engine: engine)
        }
        return try undrawnOptions(input, specimen: specimen, recipe: recipe)
    }

    func undrawnOptions(_ input: ProjectionInput, specimen: Specimen, recipe: Recipe) throws -> [OptionFinding] {
        guard recipe.isBundled else { return [] }
        let index = try OptionIndex.bundled()
        func payload(_ option: String) -> JSONValue? {
            option.hasPrefix("data") ? input.data : option.hasPrefix("context") ? input.context : input.parameters
        }
        var found: [OptionFinding] = []
        for missing in index.missing(specimen, engine: recipe.engine) {
            guard let path = OptionIndex.first(missing.option, in: payload(missing.option)) else { continue }
            let others = recipes.engines(for: specimen.id).filter { other in
                // Whether a recipe of the caller draws it is unknown.
                other != recipe.engine && recipes.recipe(specimen: specimen.id, engine: other)?.isBundled == true
                    && !index.missing(specimen, engine: other).contains { $0.option == missing.option }
            }
            found.append(OptionFinding(path: path, option: missing.option, engine: recipe.engine, engines: others, effect: missing.effect,
                                       message: "\(recipe.engine) \(missing.isPartial == true ? "draws only part of this" : "doesn't draw this"). \(missing.reason)"))
        }
        // A size needs both sides. With one, the drawing takes the size that suits it.
        let sides = ["width", "height"].filter { specimen.parameters.schema["properties"]?[$0] != nil }
        let given = sides.filter { (input.parameters?[$0] ?? specimen.parameters.schema["properties"]?[$0]?["default"]) != nil }
        if sides.count == 2, given.count == 1 {
            found.append(OptionFinding(path: "parameters.\(given[0])", option: "parameters/\(given[0])", engine: recipe.engine, engines: [], effect: .noted,
                                       message: "A size needs width and height. With one of them, the drawing has its own size."))
        }
        return found
    }
}
