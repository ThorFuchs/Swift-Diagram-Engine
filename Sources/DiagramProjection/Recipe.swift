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
/// - `style`: the resolved style roles (see ``StyleRoles``), and made from them
///   `gridColor`, a faint line colour, and `fontStack`, the family with generic
///   fallbacks as a CSS list.
///
/// Use the `to_json` filter for every value that ends up in a JSON source,
/// so that strings are quoted and escaped by the projector, not by hand.
/// The `srgb` filter turns `#RRGGBB` into a colour value with components.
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

    /// The recipes bundled with this module: every `<specimen>.<engine>.liquid`
    /// file in its `Recipes` folder. The engine is the part after the last dot.
    public static func bundled() throws -> RecipeBook {
        guard let folder = Bundle.module.url(forResource: "Recipes", withExtension: nil, subdirectory: "Resources")
            ?? Bundle.module.url(forResource: "Recipes", withExtension: nil) else {
            throw ProjectionError.missingResource("Recipes")
        }
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "liquid" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        return try RecipeBook(files.map { url in
            // Engine ids have no dots; specimen ids may (`typography.repertoire.glyph-grid`).
            let name = url.deletingPathExtension().lastPathComponent
            guard let dot = name.lastIndex(of: "."), dot != name.startIndex, name.index(after: dot) != name.endIndex else {
                throw ProjectionError.missingResource(url.lastPathComponent)
            }
            return try Recipe(specimen: String(name[..<dot]), engine: String(name[name.index(after: dot)...]),
                              source: String(decoding: Data(contentsOf: url), as: UTF8.self))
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

#if NATIVE_GRAPHICS
extension Recipe {
    /// The recipe for an engine that reads the catalogue's contracts itself:
    /// the payload under its selector, unchanged.
    init(payloadOf specimen: Specimen, engine: String) throws {
        try self.init(specimen: specimen.id, engine: engine, source: """
            {"selector": "\(specimen.selector)", "data": {{ data | to_json }}, "context": {{ context | to_json }}, \
            "parameters": {{ parameters | to_json }}}
            """)
    }
}

extension RecipeBook {
    /// Charts that can't read the catalogue's payload as it is: the adapter takes
    /// no images, and the package has other fields for these events and traces.
    static let withoutPayloadRecipe: Set<String> = ["image-scatter", "ordered-event-timeline", "state-timing-traces"]

    /// Adds the routes to Swift-Chart-Graphics and Swift-Graph-Graphics for
    /// every type that the catalogue lists for them and has a contract for.
    mutating func addPayloadRecipes(from catalog: Catalog) throws {
        for entry in catalog.realizations {
            switch entry.engine {
            case "chart-graphics": break
            // Networks need a layout engine that this package does not link for them.
            case "graph-graphics" where entry.type.model == "trees": break
            default: continue
            }
            for specimen in catalog.specimens(for: entry.type) where !Self.withoutPayloadRecipe.contains(specimen.id) {
                add(try Recipe(payloadOf: specimen, engine: entry.engine))
            }
        }
    }
}
#endif
