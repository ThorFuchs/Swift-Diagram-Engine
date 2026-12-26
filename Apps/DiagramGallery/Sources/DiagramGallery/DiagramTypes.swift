import Foundation
import DiagramCatalog
import DiagramProjection
import JSON

/// The gallery's second entrance: the engine's three-level classification,
/// with everything the gallery has to show for each diagram type.
///
/// The app adds no knowledge of its own. Which engine draws a type, and how,
/// comes from `Catalog.realizations`; which type an example shows, from
/// `Catalog.examples`.
struct DiagramTypes: Sendable {
    /// A kind of relation, such as values by key, with its families.
    struct Model: Identifiable, Sendable {
        let id: String
        let name: String
        let purpose: String
        let families: [Family]

        var types: [Kind] { families.flatMap(\.types) }

        /// An SF Symbol for the sidebar.
        var symbol: String {
            switch id {
            case "keyed-measures": "chart.bar"
            case "sample-populations": "chart.bar.xaxis"
            case "multivariate-observations": "chart.dots.scatter"
            case "indexed-series": "chart.xyaxis.line"
            case "indexed-grids": "square.grid.3x3"
            case "role-structured": "list.bullet.rectangle"
            case "trees": "list.bullet.indent"
            case "graphs": "point.3.connected.trianglepath.dotted"
            case "geography": "map"
            case "fields": "function"
            case "civil-temporal-structure": "calendar"
            case "color-design": "paintpalette"
            case "type-design": "textformat"
            case "composition": "rectangle.3.group"
            default: "square.stack.3d.up"
            }
        }
    }

    /// Something people want to show, such as a share, whatever the data is.
    struct Question: Identifiable, Sendable {
        let id: String
        let name: String
        /// The question in full, such as "What is the whole made of?"
        let asks: String
        /// The families with a type that answers it, each with only those types.
        let families: [Family]

        var types: [Kind] { families.flatMap(\.types) }

        /// An SF Symbol for the sidebar.
        var symbol: String {
            switch id {
            case "deviation": "plusminus"
            case "relationship": "chart.dots.scatter"
            case "ranking": "list.number"
            case "distribution": "chart.bar.xaxis"
            case "change": "chart.line.uptrend.xyaxis"
            case "amount": "chart.bar"
            case "share": "chart.pie"
            case "place": "map"
            case "flow": "arrow.left.arrow.right"
            case "structure": "point.3.connected.trianglepath.dotted"
            case "process": "arrow.right.circle"
            default: "questionmark.circle"
            }
        }
    }

    /// One way to show the relation, such as bars.
    struct Family: Identifiable, Sendable {
        /// `model/family`; the family's own name isn't unique.
        let id: String
        let name: String
        let purpose: String
        let types: [Kind]
    }

    /// One diagram type.
    struct Kind: Identifiable, Sendable {
        var id: String { selector.description }
        let selector: ProfileSelector
        let name: String
        let purpose: String
        /// What people call the type besides its own name, such as "pie chart".
        let commonNames: [String]
        /// The type's contract, if the catalogue has one.
        let specimen: Specimen?
        /// What draws the type today, in the catalogue's engine order.
        let realizations: [Realization]
        /// The gallery's engines among them that this build links.
        let galleryEngines: Set<GalleryEngine>
        /// The gallery's examples of the type, from every engine it shows.
        let examples: [GalleryExample]

        /// The common name that a search finds the type by, if its own name
        /// doesn't contain the text.
        func commonName(matching text: String) -> String? {
            guard !text.isEmpty, !name.localizedCaseInsensitiveContains(text) else { return nil }
            return commonNames.first { $0.localizedCaseInsensitiveCompare(text) == .orderedSame }
                ?? commonNames.first { $0.localizedCaseInsensitiveContains(text) }
        }

        /// Whether the text is the type's name or one of its common names, not just a part.
        func isCalled(_ text: String) -> Bool {
            ([name] + commonNames).contains { $0.localizedCaseInsensitiveCompare(text) == .orderedSame }
        }

        /// The catalogue engines with a recipe for the type, our own renderers first. A tile shows the first one that draws here.
        var recipeEngines: [String] {
            let engines = realizations.filter { $0.route == .recipe }.map(\.engine)
            func isNative(_ engine: String) -> Bool { engine.hasSuffix("-graphics") || engine == "cartography" }
            return engines.filter(isNative) + engines.filter { !isNative($0) }
        }

        /// One example of each engine that has no recipe for the type: the
        /// simplest one, because the drawings stand side by side.
        var representatives: [GalleryExample] {
            let projected = Set(realizations.filter { $0.route == .recipe }.map(\.engine))
            var order: [GalleryEngine] = []
            var best: [GalleryEngine: GalleryExample] = [:]
            for example in examples {
                if let id = example.catalogueEngine, projected.contains(id) { continue }
                guard let current = best[example.engine] else {
                    order.append(example.engine)
                    best[example.engine] = example
                    continue
                }
                if Self.rank(example) < Self.rank(current) { best[example.engine] = example }
            }
            return order.compactMap { best[$0] }
        }

        private static func rank(_ example: GalleryExample) -> Int {
            example.tier.flatMap(ExampleTier.allCases.firstIndex(of:)) ?? ExampleTier.allCases.count
        }

        var status: Status {
            if !recipeEngines.isEmpty { return .document }
            if realizations.contains(where: { $0.route == .native || $0.route == .example }) { return .source }
            return realizations.isEmpty ? .nothing : .unreleased
        }
    }

    /// How far a type has come.
    enum Status: Hashable, Sendable, CaseIterable {
        /// Rows become the drawing.
        case document
        /// An engine draws it from its own source.
        case source
        /// Only a package without a release draws it.
        case unreleased
        case nothing

        var title: String {
            switch self {
            case .document: "Draws from your data"
            case .source: "Drawn from an engine's own source"
            case .unreleased: "Waits for a release"
            case .nothing: "Not drawn yet"
            }
        }

        var symbol: String {
            switch self {
            case .document: "checkmark.circle.fill"
            case .source: "circle.lefthalf.filled"
            case .unreleased: "clock"
            case .nothing: "circle.dashed"
            }
        }
    }

    let models: [Model]
    /// What someone may want to show, each with the types that answer it.
    let questions: [Question]
    /// The type of each example, by the example's id.
    let typeOfExample: [String: String]
    /// The catalogue's name of each engine, such as `Apache ECharts`.
    let engineNames: [String: String]
    private let types: [String: Kind]

    init(catalog: Catalog?, examples: [GalleryExample]) {
        let byID = Dictionary(examples.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var shown: [String: [GalleryExample]] = [:]
        var typeOfExample: [String: String] = [:]
        for entry in catalog?.examples ?? [] {
            guard let type = entry.type?.description, let example = byID[entry.path] else { continue }
            shown[type, default: []].append(example)
            typeOfExample[example.id] = type
        }
        let realizations = Dictionary(grouping: catalog?.realizations ?? [], by: { $0.type.description })
        let available = Dictionary(uniqueKeysWithValues: GalleryEngine.available.map { ($0.catalogueID, $0) })
        let specimens = Dictionary((catalog?.specimens ?? []).map { ($0.selector.description, $0) }, uniquingKeysWith: { first, _ in first })
        models = (catalog?.semanticModels ?? []).map { model in
            Model(id: model.id, name: model.name, purpose: model.purpose, families: model.families.map { family in
                Family(id: "\(model.id)/\(family.id)", name: family.name, purpose: family.purpose, types: family.profiles.map { profile in
                    let selector = ProfileSelector(model: model.id, family: family.id, profile: profile.id)
                    let realized = realizations[selector.description] ?? []
                    return Kind(selector: selector, name: profile.name, purpose: profile.purpose,
                                commonNames: catalog?.commonNames[selector] ?? [],
                                specimen: specimens[selector.description], realizations: realized,
                                galleryEngines: Set(realized.filter { $0.route != .unreleased }.compactMap { available[$0.engine] }),
                                examples: shown[selector.description] ?? [])
                })
            })
        }
        let families = models.flatMap(\.families)
        questions = (catalog?.questions ?? []).compactMap { question in
            let answering = Set((catalog?.selectors(answering: question.id) ?? []).map(\.description))
            let found = families.compactMap { family in
                let types = family.types.filter { answering.contains($0.id) }
                return types.isEmpty ? nil : Family(id: family.id, name: family.name, purpose: family.purpose, types: types)
            }
            return found.isEmpty ? nil : Question(id: question.id, name: question.name, asks: question.asks, families: found)
        }
        types = Dictionary(models.flatMap(\.types).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.typeOfExample = typeOfExample
        engineNames = Dictionary((catalog?.engines ?? []).map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
    }

    var all: [Kind] { models.flatMap(\.types) }

    func type(_ id: String) -> Kind? { types[id] }
    func model(_ id: String) -> Model? { models.first { $0.id == id } }
    func question(_ id: String) -> Question? { questions.first { $0.id == id } }
    func family(_ id: String) -> Family? { models.lazy.flatMap(\.families).first { $0.id == id } }

    /// Types whose name, common name, purpose, key or card contains the text: first
    /// those that are called exactly so, then those with it in a name, then the
    /// others. Among the others every word counts for itself, so the words of a
    /// question can stand in any order.
    func search(_ text: String, knowledge: CatalogueKnowledge? = nil) -> [Kind] {
        let called = all.filter { $0.name.localizedCaseInsensitiveContains(text) || $0.commonName(matching: text) != nil }
        let names = Set(called.map(\.id))
        let words = text.split { !$0.isLetter && !$0.isNumber && $0 != "-" }.map(String.init)
        return called.filter { $0.isCalled(text) } + called.filter { !$0.isCalled(text) } + all.filter { type in
            guard !names.contains(type.id) else { return false }
            if type.id.localizedCaseInsensitiveContains(text) { return true }
            let content = ([type.name, type.purpose, knowledge?.words(type) ?? ""] + type.commonNames).joined(separator: "\n")
            return !words.isEmpty && words.allSatisfy(content.localizedCaseInsensitiveContains)
        }
    }

    /// The types that pass the filter and the search, by model in the catalogue's
    /// order; models without one are left out.
    func models(matching filter: CatalogueFilter, search text: String = "", knowledge: CatalogueKnowledge? = nil) -> [Model] {
        let answering = filter.question.map { Set(question($0)?.types.map(\.id) ?? []) }
        let found = text.isEmpty ? nil : Set(search(text, knowledge: knowledge).map(\.id))
        return models.compactMap { model in
            guard filter.model == nil || filter.model == model.id else { return nil }
            let families = model.families.compactMap { family in
                let types = family.types.filter { type in
                    (answering?.contains(type.id) ?? true) && (found?.contains(type.id) ?? true)
                        && (filter.engine.map(type.galleryEngines.contains) ?? true)
                }
                return types.isEmpty ? nil : Family(id: family.id, name: family.name, purpose: family.purpose, types: types)
            }
            return families.isEmpty ? nil : Model(id: model.id, name: model.name, purpose: model.purpose, families: families)
        }
    }

    /// What a type still lacks, in plain words; empty when a document draws it.
    func gaps(of type: Kind) -> [String] {
        guard type.recipeEngines.isEmpty else { return [] }
        var gaps: [String] = []
        if type.specimen == nil {
            gaps.append("No data contract: the catalogue doesn't say yet which columns this type needs.")
        }
        gaps.append("No recipe: rows can't be turned into this diagram yet.")
        let waiting = type.realizations.filter { $0.route == .unreleased }.map { engineNames[$0.engine] ?? $0.engine }
        if !waiting.isEmpty {
            gaps.append("\(waiting.formatted(.list(type: .and))) can draw it, but has no release yet.")
        } else if type.realizations.isEmpty {
            gaps.append("No engine draws it yet.")
        }
        return gaps
    }
}

extension GalleryEngine {
    /// The catalogue's id of the engine, such as `antv-g2`.
    var catalogueID: String {
        switch self {
        case .vegalite: "vega-lite"
        case .antv: "antv-g2"
        case .composition: "composition-graphics"
        case .temporal: "temporal-graphics"
        case .color: "color-graphics"
        case .typography: "typography-graphics"
        case .map: "cartography"
        case .charts: "chart-graphics"
        case .trees: "graph-graphics"
        case .mermaid, .plantuml, .graphviz, .echarts, .plot: rawValue
        }
    }
}

extension GalleryExample {
    /// The catalogue's id of the example's engine.
    var catalogueEngine: String? { engine.catalogueID }
}

/// One option or layout setting as a control, from the contract's schema.
struct ParameterControl: Identifiable, Hashable, Sendable {
    enum Kind: Hashable, Sendable {
        case toggle
        case number(integer: Bool)
        case choice([String])
        /// Anything else is shown, not edited.
        case text
    }

    /// The name in the document.
    let name: String
    let kind: Kind
    /// What the drawing uses while the document says nothing.
    let standard: JSON?

    var id: String { name }

    /// The name as words: `binWidth` is “Bin width”.
    var title: String {
        var words = ""
        for character in name {
            if character.isUppercase { words += " " + character.lowercased() } else { words.append(character) }
        }
        return words.prefix(1).uppercased() + words.dropFirst()
    }

    /// The controls for a type's options.
    static func options(of specimen: Specimen) -> [ParameterControl] {
        specimen.parameters.options.sorted().map { control($0, parameter: $0, in: specimen.parameters.schema) }
    }

    /// The controls for its layout settings: the size first, then by name.
    static func presentation(of specimen: Specimen) -> [ParameterControl] {
        let size = ["width", "height"]
        let names = specimen.parameters.presentation.keys.sorted {
            (size.firstIndex(of: $0) ?? size.count, $0) < (size.firstIndex(of: $1) ?? size.count, $1)
        }
        return names.map { control($0, parameter: specimen.parameters.presentation[$0] ?? $0, in: specimen.parameters.schema) }
    }

    /// A number from a text field as the contract writes it.
    static func json(_ number: Double, integer: Bool) -> JSON? {
        guard number.isFinite, abs(number) < 1e15 else { return nil }
        if integer || number == number.rounded() { return .number(JSONNumber(integer: Int(number.rounded()))) }
        return try? JSON.parse(String(number))
    }

    private static func control(_ name: String, parameter: String, in schema: JSONValue) -> ParameterControl {
        // A schema with alternatives lists the parameter in one of them.
        let alternatives = [schema] + (schema["anyOf"]?.arrayValue ?? [])
        let property = alternatives.lazy.compactMap { $0["properties"]?[parameter] }.first
        let choices = property?["enum"]?.arrayValue?.compactMap(\.stringValue) ?? []
        let kind: Kind = switch property?["type"]?.stringValue {
        case "boolean": .toggle
        case "integer": .number(integer: true)
        case "number": .number(integer: false)
        case "string" where !choices.isEmpty: .choice(choices)
        default: .text
        }
        let standard = (property?["default"]).flatMap { try? JSONEncoder().encode($0) }.flatMap { try? JSON.parse($0) }
        return ParameterControl(name: name, kind: kind, standard: standard)
    }
}

extension DiagramDocument {
    /// The document with its `source` read from JSON text. Everything else
    /// stays.
    func replacingSource(with text: String) throws -> DiagramDocument {
        let source = try JSON.parse(text)
        let members = try json.objectValue?.map { $0.key.string == "source" ? JSONMember("source", value: source) : $0 } ?? []
        return try DiagramDocument(json: .object(JSONObject(members: members)))
    }

    /// The `source` part as readable JSON.
    var sourceText: String {
        guard let source = try? json.objectValue?["source"] else { return "" }
        let writer = JSONWriter(options: JSONWritingOptions(indentation: 2, numberStyle: .preserved))
        return (try? writer.writeString(source)) ?? ""
    }

    /// The names of the columns, declared or found in the rows.
    var columnNames: [String] {
        var names = Set(source.columns.keys)
        if case .rows(let rows) = source.content {
            for row in rows { row.objectValue?.forEach { names.insert($0.key.string) } }
        }
        return names.sorted()
    }
}
