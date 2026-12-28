// SPDX-License-Identifier: Apache-2.0
/// A specimen instantiates one profile with JSON Schemas for data, context
/// and parameters plus an original synthetic example.
public struct Specimen: Codable, Sendable, Identifiable {
    public var schemaVersion: String
    public var id: String
    public var name: String
    public var status: String
    /// Canonical `model/family/profile` this specimen instantiates.
    public var selector: ProfileSelector
    /// Legacy R0–R2 data-shape group and family (Swift-Plot catalogue).
    public var group: String
    public var family: String
    public var semantics: Semantics
    public var input: Input
    public var parameters: Parameters
    public var binding: Binding
    public var implementation: Implementation
    public var example: Example
    /// Path of the YAML source within the repository.
    public var sourcePath: String

    public struct Semantics: Codable, Sendable {
        public var purpose: String
        public var relations: [String]
        public var recommendWhen: [String]
        public var avoidWhen: [String]
    }

    public struct Input: Codable, Sendable {
        public var sourceShape: String
        /// JSON Schema (2020-12 subset) for the data payload.
        public var dataSchema: JSONValue
        /// JSON Schema for explicit context such as units and sampling policy.
        public var contextSchema: JSONValue?
        public var constraints: [String]
        /// The part of the constraints that no program can check, as
        /// sentences for the person who has the data, such as "The series
        /// are disjoint parts of one total." Nil where the constraints
        /// haven't been sorted yet.
        public var judgements: [String]?
        public var qualification: String?
        public var derivationBoundary: String?
        /// What each data field means, sorted by name.
        public var roles: [DataRole]
    }

    public struct Parameters: Codable, Sendable {
        /// JSON Schema for diagram-specific parameters.
        public var schema: JSONValue
        public var semantics: String?
        /// The parameters that change what is computed, selected or stated
        /// about the data, such as a bin width or a ranking.
        public var options: [String]
        /// The parameters that change only the drawing: their name in a
        /// diagram document, such as `legend`, and the parameter it sets,
        /// such as `showLegend`.
        public var presentation: [String: String]
        /// What the drawing takes besides its parameters, the same for every
        /// type that takes it: `change`, `valueLine`, `valueBreak`, `dataTable` and
        /// `dataTableTotal`.
        public var accepts: [String]
        /// The roles whose smallest members can be gathered into one, such as “Other”. The first is meant where a
        /// document names none.
        public var others: [Others]
    }

    /// A role whose smallest members can be gathered into one.
    public struct Others: Codable, Hashable, Sendable {
        public var role: String
        /// The recommended largest number of members, the gathered one included.
        public var limit: Int
    }

    /// Structural binding to the primary semantic model (R3A.1).
    public struct Binding: Codable, Sendable {
        public var primaryModel: String
        public var domainPolicy: String
        public var normalizedWire: String
        public var requiredRoles: [String]
        public var reason: String
        public var status: String
    }

    /// Where the catalogue entry came from. Recipes are not authored yet.
    public struct Implementation: Codable, Sendable {
        public var engine: String
        public var apiVersion: String?
        public var recipeGroupCandidate: String?
        public var recipeStatus: String
        public var qualification: String
    }

    public struct Example: Codable, Sendable {
        public var data: JSONValue
        public var context: JSONValue?
        public var parameters: JSONValue?
        /// Illustrative engine invocation; not a Liquid recipe, not run.
        public var plotCode: String?
        public var codeLanguage: String?
        public var executionStatus: String?
        public var notes: [String]?
    }
}

/// What one data field of a specimen means: the part of the input contract
/// that a JSON Schema can't express.
public struct DataRole: Codable, Hashable, Sendable, Identifiable {
    public enum Kind: String, Codable, Hashable, Sendable, CaseIterable {
        /// Identifies, groups or positions the rows.
        case dimension
        /// A measured quantity.
        case measure
        /// A place or shape on a map.
        case geometry
        /// A position that whoever prepared the data computed.
        case layout
        /// A reference to a font or picture.
        case asset
        /// A colour that is drawn as itself, in every theme.
        case color
    }

    public enum Scale: String, Codable, Hashable, Sendable, CaseIterable {
        case nominal, ordinal, quantitative, temporal
    }

    /// The field name in the specimen's data schema, such as `value`.
    public var name: String
    public var kind: Kind
    /// `nil` for shapes, assets and colours.
    public var scale: Scale?
    /// Whether every row needs the field.
    public var required: Bool
    /// The context member that names the field's unit, such as `xUnit`.
    public var unit: String?
    /// The context member that lists the field's values in order, such as
    /// `categoryOrder`.
    public var order: String?

    public var id: String { name }
}

extension Specimen {
    public func role(_ name: String) -> DataRole? {
        input.roles.first { $0.name == name }
    }
}
