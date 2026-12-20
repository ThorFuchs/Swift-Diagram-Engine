// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Diagrams
import Foundation
import Liquid

/// What a caller asks for: a specimen, its payload and a theme.
public struct ProjectionInput: Sendable {
    public var selector: ProfileSelector
    public var data: JSONValue
    public var context: JSONValue?
    public var parameters: JSONValue?
    /// DTCG modifier contexts, for example `["theme": "midnight"]`.
    public var theme: [String: String]

    public init(selector: ProfileSelector, data: JSONValue, context: JSONValue? = nil,
                parameters: JSONValue? = nil, theme: [String: String] = [:]) {
        self.selector = selector
        self.data = data
        self.context = context
        self.parameters = parameters
        self.theme = theme
    }
}

/// The result of a projection: the request to hand to a ``DiagramRegistry``,
/// and what went into it.
public struct Projection: Sendable {
    public var request: DiagramRequest
    public var specimen: String
    public var engine: String
    public var style: StyleRoles
    /// The parameters after the schema's defaults were filled in.
    public var parameters: JSONValue
}

public enum ProjectionError: Error, Equatable, Sendable {
    case unknownSelector(String)
    case invalidPayload([SchemaViolation])
    case noRecipe(specimen: String, engine: String)
    case engineHasNoLanguage(String)
    case missingStyleRole(String)
    case missingResource(String)
    case template(String)
}

/// Projects a catalogue specimen onto an engine's native source with a
/// Liquid recipe, so that ``DiagramRegistry`` can render it.
///
/// ```swift
/// let projector = try Projector.bundled()
/// let input = ProjectionInput(selector: ProfileSelector("keyed-measures/bar/grouped-column")!,
///                             data: data, context: context, theme: ["theme": "midnight"])
/// let projection = try await projector.project(input, engine: "vega-lite")
/// let artwork = try await registry.render(projection.request)
/// ```
///
/// The steps are fixed: validate the payload against the specimen's schemas,
/// fill in parameter defaults, resolve the theme, render the recipe. Nothing
/// is projected from an invalid payload. A backend the theme does not reach
/// (``ThemeReach/none``) gets a request without style or themed appearance.
public struct Projector: Sendable {
    public var catalog: Catalog
    public var recipes: RecipeBook
    public var resolver: DTCGResolver
    public var bindings: StyleBindings

    public init(catalog: Catalog, recipes: RecipeBook, resolver: DTCGResolver, bindings: StyleBindings) {
        self.catalog = catalog
        self.recipes = recipes
        self.resolver = resolver
        self.bindings = bindings
    }

    /// The bundled catalogue and recipes with the candidate themes of
    /// Swift-DesignTokens.
    public static func bundled() throws -> Projector {
        try Projector(catalog: .bundled(), recipes: .bundled(), resolver: .candidate(), bindings: .candidate())
    }

    /// Catalogue engines with a recipe for the selected specimen.
    public func engines(for selector: ProfileSelector) -> [String] {
        catalog.specimens(for: selector).flatMap { recipes.engines(for: $0.id) }
    }

    public func project(_ input: ProjectionInput, engine engineID: String) async throws -> Projection {
        guard let specimen = catalog.specimens(for: input.selector).first else {
            throw ProjectionError.unknownSelector(input.selector.description)
        }
        guard let recipe = recipes.recipe(specimen: specimen.id, engine: engineID) else {
            throw ProjectionError.noRecipe(specimen: specimen.id, engine: engineID)
        }
        guard let language = catalog.engines.first(where: { $0.id == engineID })?.language else {
            throw ProjectionError.engineHasNoLanguage(engineID)
        }
        let violations = catalog.validate(data: input.data, context: input.context,
                                          parameters: input.parameters, for: specimen)
        guard violations.isEmpty else { throw ProjectionError.invalidPayload(violations) }

        let parameters = Self.withDefaults(input.parameters, schema: specimen.parameters.schema)
        let style = try StyleRoles(theme: resolver.resolve(context: input.theme), bindings: bindings)
        let context: LiquidObject = [
            "data": try Self.liquid(input.data),
            "context": try Self.liquid(input.context ?? .object([:])),
            "parameters": try Self.liquid(parameters),
            "style": try Self.liquid(JSONValue(data: JSONEncoder().encode(style))),
        ]
        let source: String
        do {
            let liquid = try LiquidEngine(filters: [JSONFilter.filter], strictFilters: true)
            source = try await liquid.render(recipe.template, context: context)
        } catch {
            throw ProjectionError.template(String(describing: error))
        }
        let size = parameters["width"]?.numberValue.flatMap { width in
            parameters["height"]?.numberValue.map { DiagramSize(width: width, height: $0) }
        }
        let request: DiagramRequest
        if ThemedSource.reach(of: language) == .none {
            // The theme does not reach this backend (typography specimens): the
            // request carries no document style, which the adapter would reject,
            // and keeps the default appearance, as a raw request does.
            request = DiagramRequest(language: language, source: source, chartSize: size)
        } else {
            request = DiagramRequest(language: language, source: source,
                                     appearance: style.isDark ? .dark : .light, chartSize: size,
                                     style: DiagramStyle(roles: style))
        }
        return Projection(request: request, specimen: specimen.id, engine: engineID, style: style, parameters: parameters)
    }

    /// Fills in each top-level `default` of an object schema that the caller left out.
    static func withDefaults(_ parameters: JSONValue?, schema: JSONValue) -> JSONValue {
        var members = parameters?.objectValue ?? [:]
        for (name, property) in schema["properties"]?.objectValue ?? [:] where members[name] == nil {
            if let value = property["default"] { members[name] = value }
        }
        return .object(members)
    }

    static func liquid(_ value: JSONValue) throws -> LiquidValue {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try LiquidValue(json: String(decoding: encoder.encode(value), as: UTF8.self))
    }
}
