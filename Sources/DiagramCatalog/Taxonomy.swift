// SPDX-License-Identifier: Apache-2.0
/// Three-level semantic classification (X06): model → family → profile.
public struct Taxonomy: Codable, Sendable {
    public var schemaVersion: Int
    public var status: String
    public var policy: String
    public var models: [SemanticModel]
}

public struct SemanticModel: Codable, Sendable, Identifiable {
    public enum Classification: String, Codable, Sendable {
        /// A primary data relation.
        case semanticModel = "semantic-model"
        /// Bookkeeping lane for compositions, techniques and out-of-scope sources.
        case accountingLane = "accounting-lane"
    }

    public var id: String
    public var classification: Classification
    public var name: String
    public var purpose: String
    public var relations: String?
    public var qualification: String?
    public var carrierCandidates: [String]
    public var selectionBoundary: String?
    public var families: [Family]
}

public struct Family: Codable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var purpose: String
    public var qualification: String
    public var origin: String
    public var contextualIntent: String?
    public var profiles: [Profile]
}

/// Something people want to show, such as a share or a change over time. It
/// crosses the models: columns, a tree and areas can all show a share.
public struct ReaderQuestion: Codable, Hashable, Sendable, Identifiable {
    /// Such as `share`.
    public var id: String
    /// Such as "Share".
    public var name: String
    /// The question in full, such as "What is the whole made of?"
    public var asks: String

    public init(id: String, name: String, asks: String) {
        self.id = id
        self.name = name
        self.asks = asks
    }
}

public struct Profile: Codable, Sendable, Identifiable {
    public var id: String
    /// The id as words, such as `Grouped column`.
    public var name: String
    public var purpose: String
    /// Reference to the authoritative contract, or `unqualified-source-candidate`.
    public var contract: String?
    public var status: String
    public var parameters: String?
    /// Engines with historical source or fixture evidence for this profile.
    public var historicalEngines: [String]
    /// Engines proposed for this profile without historical evidence.
    public var candidateEngines: [String]
    public var historicalEvidenceCount: Int
    public var supplementalCaseCount: Int
    public var semanticInput: String?
    public var requiredChecks: String?
    public var decisionStatus: String
    public var realizationEvidence: String
    public var runtimeAdmission: String
    public var contractMaturity: String

    /// All engines that may realize this profile; many-to-many by design.
    public var engines: [String] {
        var seen = Set<String>()
        return (historicalEngines + candidateEngines).filter { seen.insert($0).inserted }
    }
}
