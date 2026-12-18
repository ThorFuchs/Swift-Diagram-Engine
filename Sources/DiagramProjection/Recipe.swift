// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Diagrams
import Foundation
import Liquid

/// A Liquid template that projects one catalogue specimen onto one engine's
/// native source.
///
/// The template sees four objects:
///
/// - `data`: the payload, validated against the specimen's data schema.
/// - `context`: the declared context (units, orders, …).
/// - `parameters`: the parameters with the schema's defaults filled in.
/// - `style`: the resolved style roles (see ``StyleRoles``).
///
/// Use the `to_json` filter for every value that ends up in a JSON source,
/// so that strings are quoted and escaped by the projector, not by hand.
/// Unknown filters are errors, not silently ignored.
public struct Recipe: Sendable {
    /// The specimen id, for example `grouped-column`.
    public var specimen: String
    /// The catalogue engine id, for example `vega-lite`.
    public var engine: String
    /// The Liquid source.
    public var source: String
    let template: LiquidTemplate

    public init(specimen: String, engine: String, source: String) throws {
        self.specimen = specimen
        self.engine = engine
        self.source = source
        template = try LiquidTemplate(source)
    }
}

/// The recipes known to a ``Projector``, by specimen and engine.
public struct RecipeBook: Sendable {
    public private(set) var recipes: [Recipe]

    public init(_ recipes: [Recipe] = []) {
        self.recipes = recipes
    }

    /// The recipes bundled with this module. A recipe file is named
    /// `<specimen>.<engine>.liquid`.
    public static func bundled() throws -> RecipeBook {
        let names = [
            "grouped-column.vega-lite",
            "grouped-column.echarts",
            "grouped-column.plot",
        ]
        return try RecipeBook(names.map { name in
            guard let url = Bundle.module.url(forResource: name, withExtension: "liquid", subdirectory: "Resources/Recipes")
                ?? Bundle.module.url(forResource: name, withExtension: "liquid") else {
                throw ProjectionError.missingResource("\(name).liquid")
            }
            let parts = name.split(separator: ".", maxSplits: 1).map(String.init)
            return try Recipe(specimen: parts[0], engine: parts[1], source: String(decoding: Data(contentsOf: url), as: UTF8.self))
        })
    }

    public mutating func add(_ recipe: Recipe) {
        recipes.removeAll { $0.specimen == recipe.specimen && $0.engine == recipe.engine }
        recipes.append(recipe)
    }

    public func recipe(specimen: String, engine: String) -> Recipe? {
        recipes.first { $0.specimen == specimen && $0.engine == engine }
    }

    /// Catalogue engine ids that have a recipe for `specimen`.
    public func engines(for specimen: String) -> [String] {
        recipes.filter { $0.specimen == specimen }.map(\.engine).sorted()
    }
}
