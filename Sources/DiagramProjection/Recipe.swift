// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Diagrams
import Foundation
import Liquid

/// A Liquid template that projects one catalogue specimen onto one engine's
/// native source.
///
/// The template sees:
///
/// - `data`: the payload, validated against the specimen's data schema.
/// - `context`: the declared context (units, orders, …).
/// - `parameters`: the parameters with the schema's defaults filled in.
/// - `annotations`, `valueBreak` and `dataTable`: only where the document asks for them. The projector gives them to no
///   recipe of an engine that can't draw them.
/// - `others`: only where a member stands for several small ones, its `role`, `label` and `entries`. It comes last, and
///   `style.palette` then has its grey at its place, if the type colours that role.
/// - `style`: the resolved style roles (see ``StyleRoles``), and made from them
///   `gridColor`, a faint line colour, and `fontStack`, the family with generic
///   fallbacks as a CSS list.
/// - `diagrams`: the requests of the diagrams in the data by the IDs `diagram-1`, `diagram-2` and so on, after the
///   place of their row; empty for every type but a message figure.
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
    /// Whether the recipe belongs to this package, which records what its recipes leave out.
    var isBundled = false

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
    /// The same recipes for lookups, in the same order.
    private var bySpecimen: [String: [Recipe]]

    public init(_ recipes: [Recipe] = []) {
        self.recipes = recipes
        bySpecimen = Dictionary(grouping: recipes, by: \.specimen)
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
            var recipe = try Recipe(specimen: String(name[..<dot]), engine: String(name[name.index(after: dot)...]),
                                    source: String(decoding: Data(contentsOf: url), as: UTF8.self))
            recipe.isBundled = true
            return recipe
        })
    }

    /// A number that changes with any bundled recipe, for versions that belong to a cache key.
    package static let bundledRevision: UInt64 = {
        guard let folder = Bundle.module.url(forResource: "Recipes", withExtension: nil, subdirectory: "Resources")
            ?? Bundle.module.url(forResource: "Recipes", withExtension: nil),
              let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else { return 0 }
        var hash = StableHash()
        for file in files.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            hash.add(Data(file.lastPathComponent.utf8))
            if let data = try? Data(contentsOf: file) { hash.add(data) }
        }
        return hash.value
    }()

    public mutating func add(_ recipe: Recipe) {
        if self.recipe(specimen: recipe.specimen, engine: recipe.engine) != nil {
            recipes.removeAll { $0.specimen == recipe.specimen && $0.engine == recipe.engine }
            bySpecimen[recipe.specimen]?.removeAll { $0.engine == recipe.engine }
        }
        recipes.append(recipe)
        bySpecimen[recipe.specimen, default: []].append(recipe)
    }

    public func recipe(specimen: String, engine: String) -> Recipe? {
        bySpecimen[specimen]?.first { $0.engine == engine }
    }

    /// Catalogue engine ids that have a recipe for `specimen`.
    public func engines(for specimen: String) -> [String] {
        bySpecimen[specimen, default: []].map(\.engine).sorted()
    }
}

extension Recipe {
    /// The recipe for an engine that reads the catalogue's contracts itself:
    /// the payload under its selector, unchanged.
    init(payloadOf specimen: Specimen, engine: String) throws {
        try self.init(specimen: specimen.id, engine: engine, source: """
            {"selector": "\(specimen.selector)", "data": {{ data | to_json }}, "context": {{ context | to_json }}, \
            "parameters": {{ parameters | to_json }}{% if annotations %}, "annotations": {{ annotations | to_json }}{% endif %}\
            {% if valueBreak %}, "valueBreak": {{ valueBreak | to_json }}{% endif %}\
            {% if dataTable %}, "dataTable": {{ dataTable | to_json }}{% endif %}\
            {% if others %}, "others": {{ others | to_json }}{% endif %}}
            """)
        isBundled = true
    }
}

extension RecipeBook {
    /// Adds the routes to Swift-Chart-Graphics and Swift-Graph-Graphics that
    /// need no recipe file, because the engine takes the contract as it is
    /// (`catalog/realizations/adapters.tsv`).
    mutating func addPayloadRecipes(from catalog: Catalog) throws {
        for entry in catalog.realizations where entry.route == .recipe && ["chart-graphics", "graph-graphics"].contains(entry.engine) {
            for specimen in catalog.specimens(for: entry.type) where recipe(specimen: specimen.id, engine: entry.engine) == nil {
                add(try Recipe(payloadOf: specimen, engine: entry.engine))
            }
        }
    }
}
