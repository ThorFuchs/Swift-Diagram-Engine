// SPDX-License-Identifier: Apache-2.0
internal import DiagramProfiles
import Foundation
internal import JSON

/// What this package itself says about a specimen: where it came from and what
/// draws it. Everything that defines the input is in the type's contract, which
/// `DiagramProfiles` of Swift-Diagram-Catalog holds.
struct SpecimenRecord: Decodable {
    struct Input: Decodable {
        var sourceShape: String
        var judgements: [String]?
        var qualification: String?
    }
    struct Parameters: Decodable {
        var semantics: String?
    }
    struct Binding: Decodable {
        var primaryModel: String
        var domainPolicy: String
        var normalizedWire: String
        /// Absent: every column that the contract requires.
        var requiredRoles: [String]?
        var reason: String
        var status: String
    }
    struct Example: Decodable {
        var plotCode: String?
        var codeLanguage: String?
        var executionStatus: String?
        var notes: [String]?
    }

    var schemaVersion: String
    var id: String
    var name: String
    var selector: ProfileSelector
    var group: String
    var family: String
    var input: Input
    var parameters: Parameters
    var binding: Binding
    var implementation: Specimen.Implementation
    var example: Example
    var sourcePath: String
}

extension Specimen {
    init(_ record: SpecimenRecord, contract: DiagramContract) throws {
        let roles = contract.roles.map(DataRole.init)
        let semantics = contract.semantics
        self.init(
            schemaVersion: record.schemaVersion, id: record.id, name: record.name, status: contract.status,
            selector: record.selector, group: record.group, family: record.family,
            semantics: Semantics(purpose: semantics.purpose, relations: semantics.relations,
                                 recommendWhen: semantics.recommendWhen, avoidWhen: semantics.avoidWhen),
            input: Input(sourceShape: record.input.sourceShape, dataSchema: try JSONValue(contract.dataSchema),
                         contextSchema: try contract.contextSchema.map { try JSONValue($0) }, constraints: contract.constraints,
                         judgements: record.input.judgements, qualification: record.input.qualification, derivationBoundary: contract.derivationBoundary, roles: roles),
            parameters: Parameters(schema: try JSONValue(contract.parameterSchema), semantics: record.parameters.semantics,
                                   options: contract.options, presentation: contract.presentation,
                                   accepts: (contract.accepts ?? []).map(\.rawValue),
                                   others: (contract.others ?? []).map { .init(role: $0.role, limit: $0.limit) }),
            binding: Binding(primaryModel: record.binding.primaryModel, domainPolicy: record.binding.domainPolicy,
                             normalizedWire: record.binding.normalizedWire,
                             requiredRoles: record.binding.requiredRoles ?? roles.filter(\.required).map(\.name).sorted(),
                             reason: record.binding.reason, status: record.binding.status),
            implementation: record.implementation,
            example: Example(data: try JSONValue(contract.example.data), context: try contract.example.context.map { try JSONValue($0) },
                             parameters: try contract.example.parameters.map { try JSONValue($0) }, plotCode: record.example.plotCode,
                             codeLanguage: record.example.codeLanguage, executionStatus: record.example.executionStatus,
                             notes: record.example.notes),
            sourcePath: record.sourcePath
        )
    }
}

extension Taxonomy {
    /// This package's own facts about each model, family and type, with the names,
    /// purposes and relations that Swift-Diagram-Catalog defines. The
    /// accounting lanes aren't part of the catalogue and keep their own.
    static func joined(_ facts: JSONValue, names models: [DiagramModel]) throws -> Taxonomy {
        func join(_ part: JSONValue, _ key: String, _ transform: (JSONValue) throws -> JSONValue) rethrows -> JSONValue {
            guard case .object(var fields) = part, case .array(let items)? = fields[key] else { return part }
            fields[key] = .array(try items.map(transform))
            return .object(fields)
        }
        func add(_ part: JSONValue, _ name: String, _ purpose: String, _ more: [String: String?] = [:]) -> JSONValue {
            guard case .object(var fields) = part else { return part }
            fields["name"] = .string(name)
            fields["purpose"] = .string(purpose)
            for (key, text) in more { fields[key] = text.map { .string($0) } }
            return .object(fields)
        }
        func find<Part>(_ parts: [Part], _ id: (Part) -> String, _ fact: JSONValue, in path: String = "") throws -> Part {
            let name = fact["id"]?.stringValue ?? ""
            guard let part = parts.first(where: { id($0) == name }) else {
                throw CatalogError.missingResource("Swift-Diagram-Catalog: taxonomy.json has no \(path)\(name)")
            }
            return part
        }
        let joined = try join(facts, "models") { model in
            guard model["classification"]?.stringValue == SemanticModel.Classification.semanticModel.rawValue else { return model }
            let named = try find(models, \.id, model)
            let families = try join(model, "families") { family in
                let known = try find(named.families, \.id, family, in: "\(named.id)/")
                let profiles = try join(family, "profiles") { profile in
                    let type = try find(known.profiles, \.id, profile, in: "\(named.id)/\(known.id)/")
                    return add(profile, type.name, type.purpose)
                }
                return add(profiles, known.name, known.purpose)
            }
            return add(families, named.name, named.purpose, ["relations": named.relations, "selectionBoundary": named.selectionBoundary])
        }
        return try JSONDecoder().decode(Taxonomy.self, from: JSONEncoder().encode(joined))
    }
}

extension DataRole {
    init(_ role: DiagramProfiles.DataRole) {
        let kind: Kind = switch role.kind {
        case .dimension: .dimension
        case .measure: .measure
        case .geometry: .geometry
        case .layout: .layout
        case .asset: .asset
        case .color: .color
        }
        let scale: Scale? = switch role.scale {
        case .nominal: .nominal
        case .ordinal: .ordinal
        case .quantitative: .quantitative
        case .temporal: .temporal
        case nil: nil
        }
        self.init(name: role.name, kind: kind, scale: scale, required: role.required, unit: role.unit, order: role.order)
    }
}

extension JSONValue {
    /// Numbers become the nearest `Double`, as `JSONDecoder` reads them.
    init(_ json: JSON) throws {
        self = switch json {
        case .null: .null
        case .boolean(let flag): .bool(flag)
        case .string(let text): .string(text)
        case .number(let number): .number(try number.doubleValue(policy: .rounded))
        case .array(let items): .array(try items.map { try JSONValue($0) })
        case .object(let object):
            .object(try Dictionary(object.map { ($0.key.string, try JSONValue($0.value)) }) { _, last in last })
        }
    }
}
