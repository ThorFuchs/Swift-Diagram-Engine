// SPDX-License-Identifier: Apache-2.0
internal import DiagramProfiles
import Foundation

/// The engine-independent diagram catalogue: taxonomy, engine scope,
/// and specimens with their JSON Schemas. Style comes from Swift-Styles.
public struct Catalog: Sendable {
    public var taxonomy: Taxonomy
    public var engineScope: EngineScope
    public var specimens: [Specimen] {
        didSet { index = SpecimenIndex(specimens) }
    }
    /// Which engine draws which type today, and how.
    public var realizations: [Realization]
    /// The type of every example in the Diagram Gallery.
    public var examples: [CatalogExample]
    /// The types that had another key in an earlier version, with their key of
    /// today. Every lookup of this type takes both.
    public var forwards: [ProfileSelector: ProfileSelector]
    /// What someone may want to show, in the order to offer it. A model says
    /// what the data is, a question what the diagram is for.
    public var questions: [ReaderQuestion]
    /// The questions that each type answers, its main one first.
    public var questionsByType: [ProfileSelector: [ReaderQuestion.ID]]
    /// What people call a type besides its own name, such as "pie chart".
    public var commonNames: [ProfileSelector: [String]]
    /// Judging a selection asks for every type, so a lookup must not go through all specimens.
    private var index: SpecimenIndex

    public init(taxonomy: Taxonomy, engineScope: EngineScope, specimens: [Specimen],
                realizations: [Realization] = [], examples: [CatalogExample] = [],
                forwards: [ProfileSelector: ProfileSelector] = [:], questions: [ReaderQuestion] = [],
                questionsByType: [ProfileSelector: [ReaderQuestion.ID]] = [:],
                commonNames: [ProfileSelector: [String]] = [:]) {
        self.taxonomy = taxonomy
        self.engineScope = engineScope
        self.specimens = specimens
        self.realizations = realizations
        self.examples = examples
        self.forwards = forwards
        self.questions = questions
        self.questionsByType = questionsByType
        self.commonNames = commonNames
        index = SpecimenIndex(specimens)
    }

    /// Loads the catalogue: what this package says about each type, with the
    /// types' names, purposes and contracts from Swift-Diagram-Catalog. Keep the result: it reads
    /// several hundred small files.
    public static func bundled() throws -> Catalog {
        let realized = try decode(RealizationFile.self, resource: "realizations")
        let catalogue = try DiagramCatalogue.bundled()
        return try Catalog(
            taxonomy: .joined(decode(JSONValue.self, resource: "taxonomy"), names: catalogue.models),
            engineScope: decode(EngineScope.self, resource: "engines"),
            specimens: specimens(contracts: catalogue.contracts),
            realizations: realized.realizations, examples: realized.examples,
            forwards: Dictionary(uniqueKeysWithValues: catalogue.forwards.map { (ProfileSelector($0), ProfileSelector($1.to)) }),
            questions: catalogue.questions.map { ReaderQuestion(id: $0.id, name: $0.name, asks: $0.asks) },
            questionsByType: Dictionary(uniqueKeysWithValues: catalogue.questionsByType.map { (ProfileSelector($0), $1) }),
            commonNames: Dictionary(uniqueKeysWithValues: catalogue.commonNames.map { (ProfileSelector($0), $1) })
        )
    }

    // MARK: Taxonomy

    public var models: [SemanticModel] { taxonomy.models }

    /// Only the semantic models, without accounting lanes.
    public var semanticModels: [SemanticModel] {
        taxonomy.models.filter { $0.classification == .semanticModel }
    }

    public var engines: [Engine] { engineScope.engines }

    public func model(_ id: String) -> SemanticModel? {
        taxonomy.models.first { $0.id == id }
    }

    public func family(model: String, family: String) -> Family? {
        self.model(model)?.families.first { $0.id == family }
    }

    /// The key that a type has today: that of its successor if the type was
    /// renamed, moved or merged into another one, or else the same.
    public func current(_ selector: ProfileSelector) -> ProfileSelector {
        forwards[selector] ?? selector
    }

    public func profile(_ selector: ProfileSelector) -> Profile? {
        let selector = current(selector)
        return family(model: selector.model, family: selector.family)?.profiles.first { $0.id == selector.profile }
    }

    /// Every profile placement as its canonical selector.
    public var selectors: [ProfileSelector] {
        taxonomy.models.flatMap { model in
            model.families.flatMap { family in
                family.profiles.map { ProfileSelector(model: model.id, family: family.id, profile: $0.id) }
            }
        }
    }

    /// All placements of a bare profile ID. More than one result means the
    /// caller must choose the model context explicitly.
    public func selectors(forProfileID id: String) -> [ProfileSelector] {
        selectors.filter { $0.profile == id }
    }

    /// Profiles an engine may realize, by historical evidence or proposal.
    public func selectors(realizableBy engine: String) -> [ProfileSelector] {
        selectors.filter { profile($0)?.engines.contains(engine) == true }
    }

    // MARK: Questions and common names

    /// The types of this catalogue that answer a question: first those whose
    /// main question it is, then the others, each in the catalogue's order.
    public func selectors(answering question: ReaderQuestion.ID) -> [ProfileSelector] {
        let found = selectors.filter { questionsByType[$0]?.contains(question) == true }
        return found.filter { questionsByType[$0]?.first == question } + found.filter { questionsByType[$0]?.first != question }
    }

    // MARK: Specimens

    public func specimen(_ id: String) -> Specimen? {
        if let specimen = index.byID[id].map({ specimens[$0] }) { return specimen }
        // The id was that of a type which has another one today.
        let successors = Set(forwards.filter { $0.key.profile == id }.values)
        return successors.count == 1 ? successors.first.flatMap { specimens(for: $0).first } : nil
    }

    public func specimens(for selector: ProfileSelector) -> [Specimen] {
        let selector = current(selector)
        return index.bySelector[selector, default: []].map { specimens[$0] }
    }

    /// Validates a request payload against a specimen's data, context and
    /// parameter schemas, and the diagrams in it against those of their own types.
    /// An empty result means the payload conforms.
    public func validate(
        data: JSONValue,
        context: JSONValue? = nil,
        parameters: JSONValue? = nil,
        for specimen: Specimen
    ) -> [SchemaViolation] {
        var violations = SchemaValidator.validate(data, against: specimen.input.dataSchema, at: "data")
        if let schema = specimen.input.contextSchema {
            violations += SchemaValidator.validate(context ?? .object([:]), against: schema, at: "context")
        }
        violations += SchemaValidator.validate(parameters ?? .object([:]), against: specimen.parameters.schema, at: "parameters")
        return violations + nestedViolations(in: data, for: specimen)
    }

    // MARK: Resources

    private struct SpecimenFile: Decodable {
        var specimens: [SpecimenRecord]
    }

    static func specimens(contracts: [DiagramType: DiagramContract]) throws -> [Specimen] {
        try decode(SpecimenFile.self, resource: "specimens").specimens.map { record in
            let selector = record.selector
            let type = DiagramType(model: selector.model, family: selector.family, profile: selector.profile)
            guard let contract = contracts[type] else {
                throw CatalogError.missingResource("Swift-Diagram-Catalog: contracts/\(type).json")
            }
            return try Specimen(record, contract: contract)
        }
    }

    static func resourceData(_ name: String, subdirectory: String? = nil) throws -> Data {
        let directory = ["Resources", subdirectory].compactMap { $0 }.joined(separator: "/")
        guard let url = Bundle.module.url(forResource: name, withExtension: "json", subdirectory: directory) else {
            throw CatalogError.missingResource("\(directory)/\(name).json")
        }
        return try Data(contentsOf: url)
    }

    static func decode<T: Decodable>(_ type: T.Type, resource: String, subdirectory: String? = nil) throws -> T {
        try JSONDecoder().decode(T.self, from: resourceData(resource, subdirectory: subdirectory))
    }
}

/// Where a specimen stands in ``Catalog/specimens``.
private struct SpecimenIndex: Sendable {
    var byID: [String: Int] = [:]
    var bySelector: [ProfileSelector: [Int]] = [:]

    init(_ specimens: [Specimen]) {
        for (position, specimen) in specimens.enumerated() {
            if byID[specimen.id] == nil { byID[specimen.id] = position }
            bySelector[specimen.selector, default: []].append(position)
        }
    }
}

private extension ProfileSelector {
    init(_ type: DiagramType) {
        self.init(model: type.model, family: type.family, profile: type.profile)
    }
}

public enum CatalogError: Error, Equatable {
    case missingResource(String)
}
