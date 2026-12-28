// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import DiagramRuntime
import Diagrams
import Foundation
import JSON

/// A dataset as its owner gave it, read exactly: the values, their declared
/// context and the facts only the owner knows.
///
/// One dataset feeds any number of views. A view adds a profile, parameters,
/// a theme and an engine (``Projector/project(_:as:engine:parameters:theme:)``);
/// it never copies or changes the data.
public struct Dataset: Sendable {
    public var data: JSON
    public var context: JSON?
    public var qualifications: DataQualifications
    /// The data's field for each role, where the field isn't named after the
    /// role: `["segment": "channel"]` reads `channel` as the segment.
    public var roles: [String: String]
    public var precision: PrecisionPolicy

    public init(data: JSON, context: JSON? = nil, qualifications: DataQualifications = DataQualifications(),
                roles: [String: String] = [:], precision: PrecisionPolicy = .exact) {
        self.data = data
        self.context = context
        self.qualifications = qualifications
        self.roles = roles
        self.precision = precision
    }

    /// Reads data and context from JSON text, exactly.
    public init(data: String, context: String? = nil, qualifications: DataQualifications = DataQualifications(),
                roles: [String: String] = [:], precision: PrecisionPolicy = .exact) throws {
        try self.init(data: JSON.parse(data), context: context.map { try JSON.parse($0) },
                      qualifications: qualifications, roles: roles, precision: precision)
    }
}

/// What this device can do with a native source of one language.
public enum LocalRendering: Hashable, Sendable {
    /// A linked backend draws it, with these outputs.
    case renderable(engineVersion: String, outputs: [DiagramOutput])
    /// The source can be projected and shown, but nothing here draws it.
    case sourceOnly(reason: String)

    public var isRenderable: Bool {
        if case .renderable = self { return true }
        return false
    }
}

/// A snapshot of what a runtime can draw, taken once and passed to
/// ``Projector/select(_:among:support:)``, so that selection never starts a
/// renderer.
public struct RenderSupport: Hashable, Sendable {
    public var languages: [DiagramLanguage: LocalRendering]

    public init(_ languages: [DiagramLanguage: LocalRendering]) {
        self.languages = languages
    }

    /// No runtime: every route is source-only.
    public static let none = RenderSupport([:])

    /// What `runtime` can draw here: its registry, with each backend's
    /// declared outputs, and why the backends it knows but lacks are missing.
    @MainActor public init(runtime: DiagramRuntime) {
        var languages: [DiagramLanguage: LocalRendering] = [:]
        for capability in runtime.capabilities {
            if case .unavailable(let reason) = runtime.availability(of: capability.language) {
                languages[capability.language] = .sourceOnly(reason: reason.description)
            }
        }
        for descriptor in runtime.registry.descriptors {
            let outputs = runtime.capabilities.first { $0.language == descriptor.language }?.outputs ?? [.pdf]
            languages[descriptor.language] = .renderable(engineVersion: descriptor.engineVersion, outputs: outputs)
        }
        self.init(languages)
    }

    public func rendering(of language: DiagramLanguage) -> LocalRendering {
        languages[language] ?? .sourceOnly(reason: "no backend for \(language) is linked in this runtime")
    }
}

/// One finding about a dataset for one candidate, with its location and a
/// correction.
public struct SelectionFinding: Hashable, Sendable, CustomStringConvertible {
    /// What found it: `schema`, `precision`, or a semantic rule such as
    /// `duplicatePair` (`SemanticDiagnostic.Kind`).
    public var rule: String
    public var path: String
    public var related: [String]
    public var message: String
    public var suggestion: String

    public init(rule: String, path: String, related: [String] = [], message: String, suggestion: String) {
        self.rule = rule
        self.path = path
        self.related = related
        self.message = message
        self.suggestion = suggestion
    }

    init(_ diagnostic: SemanticDiagnostic) {
        self.init(rule: diagnostic.kind.rawValue, path: diagnostic.path, related: diagnostic.related,
                  message: diagnostic.message, suggestion: diagnostic.suggestion)
    }

    public var description: String { "\(path): \(message)" }
}

/// A way to draw a candidate: a bundled recipe for a catalogue engine, and
/// what this device can do with its source.
public struct SelectionRoute: Hashable, Sendable {
    /// The catalogue engine id, such as `vega-lite` or `plot`.
    public var engine: String
    /// The language the source is in, if the engine has one.
    public var language: DiagramLanguage?
    public var rendering: LocalRendering

    /// Whether this device draws the route with `output`.
    public func delivers(_ output: DiagramOutput) -> Bool {
        if case .renderable(_, let outputs) = rendering { return outputs.contains(output) }
        return false
    }
}

/// How a profile fits a dataset, with every reason, kept apart: suitability,
/// missing facts, recipe availability and local rendering.
public struct SelectionCandidate: Hashable, Sendable, Identifiable {
    public enum Suitability: String, Hashable, Sendable {
        /// Nothing contradicts the profile and nothing is missing.
        case suitable
        /// Nothing contradicts the profile, but facts are missing; ask for them.
        case needsInformation
        /// The data contradicts the profile.
        case unsuitable
    }

    public var selector: ProfileSelector
    public var specimen: String
    public var name: String
    /// The question the profile answers, from the catalogue.
    public var purpose: String
    public var recommendWhen: [String]
    public var avoidWhen: [String]
    public var suitability: Suitability
    /// Whether every constraint was checked or only the schemas.
    public var coverage: RuleCoverage
    public var violations: [SelectionFinding]
    public var missing: [SelectionFinding]
    /// Bundled recipes and what this device does with them. Empty: a
    /// semantic candidate without a recipe.
    public var routes: [SelectionRoute]

    public var id: String { selector.description + "#" + specimen }
    public var hasRecipe: Bool { !routes.isEmpty }
    /// The routes this device draws, optionally with a given output.
    public func renderableRoutes(delivering output: DiagramOutput? = nil) -> [SelectionRoute] {
        routes.filter { output.map($0.delivers) ?? $0.rendering.isRenderable }
    }
}

/// The answer to "which views fit this dataset, what is missing, and what
/// can this device draw?" for one dataset revision.
public struct Selection: Hashable, Sendable {
    public var candidates: [SelectionCandidate]
    /// Findings about the dataset itself, such as numbers that would round;
    /// they make every candidate unsuitable.
    public var inputFindings: [SelectionFinding]

    /// The keys that types had in earlier versions, from the catalogue.
    var forwards: [ProfileSelector: ProfileSelector] = [:]

    public func candidate(_ selector: ProfileSelector) -> SelectionCandidate? {
        let selector = forwards[selector] ?? selector
        return candidates.first { $0.selector == selector }
    }
}

extension Projector {
    /// Evaluates `dataset` against catalogue profiles, without starting a
    /// renderer.
    ///
    /// The schemas and the same semantic rules that ``project(_:as:engine:parameters:theme:)``
    /// enforces decide suitability, so a candidate marked suitable projects.
    /// Missing context members and unconfirmed facts become
    /// ``SelectionCandidate/missing`` instead of violations. Nothing is filled
    /// in from the specimen's example.
    ///
    /// - Parameters:
    ///   - dataset: the rows, their context and what is known about them.
    ///   - selectors: the profiles to consider; nil considers every specimen
    ///     of the catalogue.
    ///   - support: what the runtime can draw (``RenderSupport/init(runtime:)``).
    public func select(_ dataset: Dataset, among selectors: [ProfileSelector]? = nil,
                       support: RenderSupport = .none) -> Selection {
        let (data, context, inputFindings) = lower(dataset)
        let specimens = selectors.map { $0.flatMap(catalog.specimens(for:)) } ?? catalog.specimens
        let candidates = specimens.map { specimen in
            candidate(specimen, data: data, context: context, dataset: dataset,
                      inputFindings: inputFindings, support: support)
        }
        let rank: [SelectionCandidate.Suitability: Int] = [.suitable: 0, .needsInformation: 1, .unsuitable: 2]
        let ordered = candidates.enumerated().sorted {
            (rank[$0.element.suitability]!, $0.offset) < (rank[$1.element.suitability]!, $1.offset)
        }.map(\.element)
        return Selection(candidates: ordered, inputFindings: inputFindings, forwards: catalog.forwards)
    }

    /// Projects one view of `dataset`: the profile, the engine's recipe, the
    /// view's parameters and theme. The same rules as ``select(_:among:support:)``
    /// apply; a violation throws ``ProjectionError/semanticViolations(_:)``,
    /// a number that would round ``ExactPayloadError``.
    public func project(_ dataset: Dataset, as selector: ProfileSelector, engine: String,
                        parameters: JSON? = nil, theme: [String: String] = [:]) async throws -> Projection {
        let input = ExactProjectionInput(selector: selector, data: try Self.bind(dataset.data, roles: dataset.roles),
                                         context: dataset.context, parameters: parameters, theme: theme,
                                         precision: dataset.precision, qualifications: dataset.qualifications)
        return try await project(input, engine: engine)
    }

    // MARK: - Steps

    private func lower(_ dataset: Dataset) -> (JSONValue, JSONValue?, [SelectionFinding]) {
        var findings: [SelectionFinding] = []
        let bound: JSON
        do {
            bound = try Self.bind(dataset.data, roles: dataset.roles)
        } catch {
            findings.append(SelectionFinding(rule: "roles", path: "data", message: String(describing: error),
                                             suggestion: "Bind each role to one field of the data."))
            bound = dataset.data
        }
        let (data, dataIssues) = ExactPayload.lower(bound, at: "data")
        let lowered = dataset.context.map { ExactPayload.lower($0, at: "context") }
        for issue in dataIssues + (lowered?.issues ?? []) where dataset.precision.blocks(issue) {
            findings.append(SelectionFinding(rule: "precision", path: issue.path, message: issue.description,
                                             suggestion: Self.correction(for: issue)))
        }
        return (data, lowered?.value, findings)
    }

    private func candidate(_ specimen: Specimen, data: JSONValue, context: JSONValue?, dataset: Dataset,
                           inputFindings: [SelectionFinding], support: RenderSupport) -> SelectionCandidate {
        var violations = inputFindings
        var missing: [SelectionFinding] = []
        let schema = catalog.validate(data: data, context: context, parameters: nil, for: specimen)
            .filter { !$0.path.hasPrefix("parameters") }
        for violation in schema {
            if violation.path == "context", violation.message.hasPrefix("missing required property ") {
                let name = String(violation.message.dropFirst("missing required property ".count))
                missing.append(SelectionFinding(rule: "schema", path: "context.\(name)", message: "\(name) is not declared.",
                                                suggestion: Self.question(forContext: name)))
            } else {
                violations.append(SelectionFinding(rule: "schema", path: violation.path, message: violation.message,
                                                   suggestion: Self.correction(for: violation)))
            }
        }
        let semantics = catalog.checkSemantics(data: data, context: context, qualifications: dataset.qualifications,
                                               for: specimen)
        violations += semantics.violations.map(SelectionFinding.init)
        missing += semantics.missingInformation.map(SelectionFinding.init)
        let routes = recipes.engines(for: specimen.id).map { route(to: $0, support: support) }
        let suitability: SelectionCandidate.Suitability =
            !violations.isEmpty ? .unsuitable : !missing.isEmpty ? .needsInformation : .suitable
        return SelectionCandidate(
            selector: specimen.selector, specimen: specimen.id, name: specimen.name,
            purpose: specimen.semantics.purpose, recommendWhen: specimen.semantics.recommendWhen,
            avoidWhen: specimen.semantics.avoidWhen, suitability: suitability, coverage: semantics.coverage,
            violations: violations, missing: missing, routes: routes)
    }

    package func route(to engine: String, support: RenderSupport) -> SelectionRoute {
        let language = catalog.engines.first { $0.id == engine }?.language
        return SelectionRoute(engine: engine, language: language,
                              rendering: language.map(support.rendering(of:))
                                  ?? .sourceOnly(reason: "the catalogue engine \(engine) has no language"))
    }

    /// Renames each bound field of every data row to its role. Fields that
    /// are already named after their role pass through.
    static func bind(_ data: JSON, roles: [String: String]) throws -> JSON {
        let renames = Dictionary(roles.filter { $0.key != $0.value }.map { ($0.value, $0.key) }, uniquingKeysWith: { a, _ in a })
        guard !renames.isEmpty, let rows = data.arrayValue else { return data }
        return .array(try rows.map { row in
            guard let object = row.objectValue else { return row }
            return .object(try JSONObject(members: object.map { member in
                renames[member.key.string].map { JSONMember($0, value: member.value) } ?? member
            }))
        })
    }

    static func question(forContext name: String) -> String {
        switch name {
        case "unit": "Give the unit the values are measured in, such as a count or a currency; it is not guessed."
        case "categoryOrder": "List the categories in the order they should appear."
        case "segmentOrder": "List the segments in the order they should appear."
        default: "Declare \(name) in the context."
        }
    }

    static func correction(for violation: SchemaViolation) -> String {
        let message = violation.message
        if message.hasPrefix("expected number, got null") {
            return "Enter the measured value; a missing value is not read as 0."
        }
        if message.hasPrefix("must be ≥ 0") {
            return "Use nonnegative values, or a profile that shows negative values."
        }
        if message.hasPrefix("missing required property ") {
            return "Add \(message.dropFirst("missing required property ".count)) to this row."
        }
        if message == "property not allowed" {
            return "Remove the field, or bind it to a role."
        }
        return "Correct the value to match the profile."
    }

    static func correction(for issue: PrecisionIssue) -> String {
        switch issue {
        case .roundedNumber: "Send identifiers as strings, or allow rounding for this measure explicitly."
        case .equivalentKeys: "Use one spelling for the key."
        case .outOfRange: "Use a value within the range of the measure."
        }
    }
}
