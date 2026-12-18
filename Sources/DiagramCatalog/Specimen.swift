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
        public var qualification: String?
        public var derivationBoundary: String?
    }

    public struct Parameters: Codable, Sendable {
        /// JSON Schema for diagram-specific parameters.
        public var schema: JSONValue
        public var semantics: String?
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
