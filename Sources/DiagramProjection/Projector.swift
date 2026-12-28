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
    /// DTCG modifier contexts, for example `["theme": "midnight"]`, and with `profile` the look itself:
    /// `["profile": "diagram-v1"]` is the classic one. See ``Projector/profileKey``. `["look": "notebook"]` draws
    /// as in a notebook, see ``Projector/lookKey``.
    public var theme: [String: String]
    /// Facts about the data that its values can't show, such as additivity.
    public var qualifications: DataQualifications
    /// Arrows between two marks and lines at a value, by the fields of the contract.
    public var annotations: [JSONValue]
    /// The stretch of the value axis to leave out, as `{"from", "to"}` or `"auto"`.
    public var valueBreak: JSONValue?
    public var dataTable: DiagramDataTable<JSONValue>?
    /// The member that stands for several small ones.
    public var others: DiagramOthers<JSONValue>?
    /// The style of the text around the diagram. What it sets takes the place of the theme's font, colours and shapes,
    /// in the recipe as well as in the request; ``theme`` fills in the rest.
    public var documentStyle: DiagramStyle?

    public init(selector: ProfileSelector, data: JSONValue, context: JSONValue? = nil,
                parameters: JSONValue? = nil, theme: [String: String] = [:],
                qualifications: DataQualifications = DataQualifications(),
                annotations: [JSONValue] = [], valueBreak: JSONValue? = nil,
                dataTable: DiagramDataTable<JSONValue>? = nil,
                others: DiagramOthers<JSONValue>? = nil) {
        self.selector = selector
        self.data = data
        self.context = context
        self.parameters = parameters
        self.theme = theme
        self.qualifications = qualifications
        self.annotations = annotations
        self.valueBreak = valueBreak
        self.dataTable = dataTable
        self.others = others
    }
}

/// The result of a projection: the request to hand to a `DiagramRegistry`,
/// and what went into it.
public struct Projection: Sendable {
    public var request: DiagramRequest
    public var specimen: String
    public var engine: String
    public var style: StyleRoles
    /// The parameters after the schema's defaults were filled in.
    public var parameters: JSONValue
    /// The parameter names taken from the schema's defaults, not from the caller.
    public var defaultedParameters: [String]
    /// How much of the specimen's input contract was checked.
    public var coverage: RuleCoverage
    /// Facts the semantic rules still miss, such as unconfirmed additivity, and icon names
    /// that the renderer doesn't know.
    /// The projection went ahead; a client should ask for them.
    public var openQuestions: [SemanticDiagnostic]
    /// Members of the payload that change only the look and that this engine doesn't draw. The drawing is right
    /// without them; a client can name them.
    public var leftOut: [OptionFinding]
    /// The entries behind a gathered member, where the input asks for a note and this engine doesn't draw it.
    /// A client writes it next to the drawing.
    public var othersNote: String?
}

public enum ProjectionError: Error, Equatable, Sendable {
    case unknownSelector(String)
    case invalidPayload([SchemaViolation])
    /// The payload fits the schemas but contradicts the profile, such as a
    /// duplicate or missing key pair.
    case semanticViolations([SemanticDiagnostic])
    case noRecipe(specimen: String, engine: String)
    case engineHasNoLanguage(String)
    /// The diagram type takes no such addition: `change` for arrows, `valueLine`, `valueBreak`,
    /// `dataTable`, `dataTableTotal`, or `others` for this role.
    case additionNotAccepted(String, specimen: String)
    /// The type takes it, but this engine can't draw it. It is never left out silently; `engines` can.
    case additionNotDrawn(String, engine: String, engines: [String])
    case missingStyleRole(String)
    /// The theme names a `DiagramProfile` that does not exist.
    case unknownProfile(String)
    /// The theme names a look other than `normal` and `notebook`.
    case unknownLook(String)
    case missingResource(String)
    case template(String)
    /// The payload has members that this engine can't draw, so the drawing would say less than the data.
    /// ``OptionFinding/engines`` names the engines that can.
    case optionsNotDrawn([OptionFinding])
}

/// Projects a catalogue specimen onto an engine's native source with a
/// Liquid recipe, so that `DiagramRegistry` can render it.
///
/// ```swift
/// let projector = try Projector.bundled()
/// let input = ProjectionInput(selector: ProfileSelector("keyed-measures/bar/grouped-column")!,
///                             data: data, context: context, theme: ["theme": "midnight"])
/// let projection = try await projector.project(input, engine: "vega-lite")
/// let artwork = try await registry.render(projection.request)
/// ```
///
/// The steps are fixed: validate the payload against the specimen's schemas
/// and semantic rules, fill in parameter defaults, resolve the theme, render
/// the recipe. Nothing is projected from an invalid payload. A missing fact,
/// such as unconfirmed additivity, doesn't stop the projection; it is
/// returned in ``Projection/openQuestions``. A member that the engine can't
/// draw stops it, unless it changes only the look; see ``OptionFinding``.
/// A backend the theme does not reach (``ThemeReach/none``) gets a request
/// without style or themed appearance.
public struct Projector: Sendable {
    public var catalog: Catalog
    public var recipes: RecipeBook
    public var resolver: DTCGResolver
    public var bindings: StyleBindings
    /// The profile that ``resolver`` and ``bindings`` belong to; nil for tokens of your own.
    public private(set) var profile: DiagramProfile?

    /// The engines that draw diagrams inside another one, such as the chart of a message figure. The first with a
    /// recipe for the diagram's type draws it. A host without some of them, or with a choice of its own, sets the list.
    public var nestedEngines = ["composition-graphics", "graph-graphics", "chart-graphics", "temporal-graphics", "color-graphics", "typography-graphics",
                                "cartography", "plot", "vega-lite", "echarts", "graphviz", "antv-g2", "mermaid", "plantuml"]

    /// The member of a theme that names a `DiagramProfile` for one request, next to `theme`.
    public static let profileKey = "profile"

    /// The member of a theme that names a `DiagramLook`: `normal` or `notebook`. A notebook has wavering lines,
    /// hatched areas and handwriting. ``ThemedSource/drawsNotebook(_:)`` tells which engines draw it.
    public static let lookKey = "look"

    public init(catalog: Catalog, recipes: RecipeBook, resolver: DTCGResolver, bindings: StyleBindings) {
        self.catalog = catalog
        self.recipes = recipes
        self.resolver = resolver
        self.bindings = bindings
    }

    /// The bundled catalogue and recipes with a profile of Swift-Styles.
    ///
    /// - Parameter profile: the look of requests that name none. `.rounded` has rounded marks, small gaps and
    ///   light gradients in the system colours that Apple publishes, with Inter; `.v1` is the classic look.
    public static func bundled(profile: DiagramProfile = .rounded) throws -> Projector {
        let catalog = try Catalog.bundled()
        var recipes = try RecipeBook.bundled()
        try recipes.addPayloadRecipes(from: catalog)
        var projector = try Projector(catalog: catalog, recipes: recipes, resolver: profile.resolver(), bindings: profile.styleBindings())
        projector.profile = profile
        return projector
    }

    /// The style roles of a theme, from the profile that it names or else from the projector's own tokens.
    ///
    /// - Throws: ``ProjectionError/unknownProfile(_:)``, ``ProjectionError/unknownLook(_:)``, or ``ProjectionError/missingStyleRole(_:)`` when the
    ///   theme does not define a role.
    public func roles(theme: [String: String] = [:]) throws -> StyleRoles {
        var context = theme
        guard let name = context.removeValue(forKey: Self.lookKey) else { return try profiledRoles(theme: context) }
        guard let look = DiagramLook(rawValue: name) else { throw ProjectionError.unknownLook(name) }
        var roles = try profiledRoles(theme: context)
        if look != .normal { roles.look = look }
        return roles
    }

    private func profiledRoles(theme: [String: String]) throws -> StyleRoles {
        var context = theme
        guard let name = context.removeValue(forKey: Self.profileKey), name != profile?.rawValue else {
            var roles = try StyleRoles(theme: resolver.resolve(context: context), bindings: bindings)
            roles.profile = profile?.rawValue
            return roles
        }
        guard let other = DiagramProfile(rawValue: name) else { throw ProjectionError.unknownProfile(name) }
        var roles = try StyleRoles(theme: other.resolver().resolve(context: context), bindings: other.styleBindings())
        roles.profile = name
        return roles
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
        let semantics = catalog.checkSemantics(data: input.data, context: input.context, parameters: parameters,
                                               qualifications: input.qualifications, for: specimen)
        guard semantics.violations.isEmpty else { throw ProjectionError.semanticViolations(semantics.violations) }
        var undrawn = try undrawnOptions(input, specimen: specimen, recipe: recipe)
        let refused = undrawn.filter { $0.effect == .refused }
        guard refused.isEmpty else { throw ProjectionError.optionsNotDrawn(refused) }

        try checkAdditions(input, specimen: specimen, engine: engineID)

        let defaulted = Self.defaultedNames(input.parameters, schema: specimen.parameters.schema)
        var themed = try roles(theme: input.theme)
        if let own = input.documentStyle { themed = themed.taking(own) }
        let style = themed.drawn(in: language)
        if themed.look != style.look {
            let others = engines(for: input.selector).filter { id in
                catalog.engines.first { $0.id == id }?.language.map(ThemedSource.drawsNotebook) ?? false
            }
            undrawn.append(OptionFinding(path: "style.look", option: "style/look=notebook", engine: engineID, engines: others, effect: .noted,
                                         message: "\(engineID) has no notebook look, so the drawing has exact lines."))
        }
        let nested = try await nestedProjections(of: input, specimen: specimen, parameters: parameters)
        var recipeStyle = style
        if let others = input.others, others.role == specimen.parameters.others.first?.role {
            let order = specimen.input.roles.first { $0.name == others.role }?.order ?? "\(others.role)Order"
            recipeStyle.palette = others.palette(style, data: input.data, context: input.context, order: order)
        }
        var entries: [LiquidObject.Entry] = [
            .init("data", try Self.liquid(input.data)),
            .init("context", try Self.liquid(input.context ?? .object([:]))),
            .init("parameters", try Self.liquid(parameters)),
            .init("style", try Self.liquid(recipeStyle.recipeValue())),
            .init("diagrams", try Self.liquid(.object(nested.requests))),
        ]
        if !input.annotations.isEmpty { entries.append(.init("annotations", try Self.liquid(.array(input.annotations)))) }
        if let valueBreak = input.valueBreak { entries.append(.init("valueBreak", try Self.liquid(valueBreak))) }
        if let dataTable = input.dataTable { entries.append(.init("dataTable", try Self.liquid(dataTable.payload))) }
        if let others = input.others { entries.append(.init("others", try Self.liquid(others.payload))) }
        let context = LiquidObject(entries)
        var source = try await Self.render(recipe.template, context: context)
        // Calendars and native charts draw their own themes; they take the document's by name.
        source = ThemedSource.namedThemeSource(source, language: language, roles: style, themeName: input.theme["theme"]) ?? source
        // The engine gives marks the shape of a document style, together with its gradients and patterns.
        if input.documentStyle == nil { source = MarkShaping.source(source, language: language, roles: style) ?? source }
        var size = parameters["width"]?.numberValue.flatMap { width in
            parameters["height"]?.numberValue.map { DiagramSize(width: width, height: $0) }
        }
        // Nobody chose a size, so the engine takes one that has room for the table.
        if input.dataTable != nil, Set(defaulted).isSuperset(of: ["width", "height"]) { size = nil }
        let request: DiagramRequest
        if ThemedSource.reach(of: language) == .none {
            // The theme does not reach this backend: the request carries no document
            // style and keeps the default appearance, as a raw request does.
            request = DiagramRequest(language: language, source: source, chartSize: size)
        } else {
            var own = language == ThemedSource.graph ? DiagramStyle(roles: style).borderlessNodes(style) : DiagramStyle(roles: style)
            if let given = input.documentStyle { own = given.completed(by: own, roles: style) }
            request = DiagramRequest(language: language, source: source,
                                     appearance: style.isDark ? .dark : .light, chartSize: size, style: own)
        }
        let unknownIcons = engineID == IconNames.engine ? try IconNames.bundled().unknown(in: input.data) : []
        return Projection(request: request, specimen: specimen.id, engine: engineID, style: style, parameters: parameters,
                          defaultedParameters: defaulted, coverage: semantics.coverage,
                          openQuestions: semantics.missingInformation + unknownIcons + nested.openQuestions, leftOut: undrawn + nested.leftOut,
                          othersNote: engineID == "chart-graphics" ? nil : input.others?.text)
    }

    /// An engine that would ignore an addition doesn't get it. A chart without its break
    /// would say something else than the document.
    private func checkAdditions(_ input: ProjectionInput, specimen: Specimen, engine: String) throws {
        var wanted: [(name: String, engines: [String])] = []
        for kind in Set(input.annotations.map { $0["kind"]?.stringValue ?? "change" }).sorted() { wanted.append((kind, ["chart-graphics"])) }
        if input.valueBreak != nil { wanted.append(("valueBreak", ["chart-graphics"])) }
        // The JavaScript engines don't say where they put a mark, so none of them gets a table.
        if let table = input.dataTable { wanted += (["dataTable"] + (table.total ? ["dataTableTotal"] : [])).map { ($0, ["chart-graphics"]) } }
        for (name, _) in wanted where !specimen.parameters.accepts.contains(name) {
            throw ProjectionError.additionNotAccepted(name, specimen: specimen.id)
        }
        if input.dataTable?.total == true, input.qualifications.additive != true {
            let isKnown = input.qualifications.additive == false
            throw ProjectionError.semanticViolations([SemanticDiagnostic(
                kind: isKnown ? .notAdditive : .additivityUnconfirmed, severity: .violation, path: "qualifications.additive",
                message: isKnown ? "The values are declared not to be additive, so their total means nothing." : "Nobody has confirmed that the values can be added up, so the table can't show a total.",
                suggestion: isKnown ? "Leave the total out." : "Set additive to true if they can be added up, or leave the total out.")])
        }
        if let others = input.others, !specimen.parameters.others.contains(where: { $0.role == others.role }) {
            throw ProjectionError.additionNotAccepted("others", specimen: specimen.id)
        }
        for (name, engines) in wanted where !engines.contains(engine) {
            throw ProjectionError.additionNotDrawn(name, engine: engine, engines: engines.filter { recipes.recipe(specimen: specimen.id, engine: $0) != nil })
        }
    }

    /// The names of the top-level defaults ``withDefaults(_:schema:)`` fills in.
    static func defaultedNames(_ parameters: JSONValue?, schema: JSONValue) -> [String] {
        let given = parameters?.objectValue ?? [:]
        return (schema["properties"]?.objectValue ?? [:])
            .filter { given[$0.key] == nil && $0.value["default"] != nil }.map(\.key).sorted()
    }

    /// Fills in each top-level `default` of an object schema that the caller left out.
    static func withDefaults(_ parameters: JSONValue?, schema: JSONValue) -> JSONValue {
        var members = parameters?.objectValue ?? [:]
        for (name, property) in schema["properties"]?.objectValue ?? [:] where members[name] == nil {
            if let value = property["default"] { members[name] = value }
        }
        return .object(members)
    }

    /// Renders a recipe with the projection filters. A cancelled render stays a
    /// `CancellationError`, so a caller can tell it from a broken recipe; every
    /// other failure becomes ``ProjectionError/template(_:)``.
    static func render(_ template: LiquidTemplate, context: LiquidObject) async throws -> String {
        let source: String
        do {
            let liquid = try LiquidEngine(filters: [JSONFilter.filter, ColorFilter.filter] + GraphFilters.all + MapFilters.all + SampleFilters.all + LayoutFilters.all + TimelineFilters.all, strictFilters: true)
            source = try await liquid.render(template, context: context)
        } catch let cancellation as CancellationError {
            throw cancellation
        } catch let error as ProjectionError {
            throw error
        } catch {
            try Task.checkCancellation()
            throw ProjectionError.template(String(describing: error))
        }
        try Task.checkCancellation()
        return source
    }

    static func liquid(_ value: JSONValue) throws -> LiquidValue {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try LiquidValue(parsing: encoder.encode(value))
    }
}
