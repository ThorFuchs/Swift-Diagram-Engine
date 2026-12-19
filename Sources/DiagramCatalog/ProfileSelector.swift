// SPDX-License-Identifier: Apache-2.0
/// The canonical catalogue key `model/family/profile`.
///
/// A model names the primary data relation, a family the communication
/// intent within that model, and a profile the bounded input contract and
/// projection. Bare family or profile IDs are not globally unique; for
/// example `point-interval-estimate` exists under both `keyed-measures/dot`
/// and `sample-populations/estimate-interval`.
public struct ProfileSelector: Hashable, Sendable, Codable, CustomStringConvertible {
    public var model: String
    public var family: String
    public var profile: String

    public init(model: String, family: String, profile: String) {
        self.model = model
        self.family = family
        self.profile = profile
    }

    /// Parses `model/family/profile`. Returns nil for any other shape.
    public init?(_ text: String) {
        let parts = text.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 3, parts.allSatisfy({ !$0.isEmpty }) else { return nil }
        self.init(model: String(parts[0]), family: String(parts[1]), profile: String(parts[2]))
    }

    public var description: String { "\(model)/\(family)/\(profile)" }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let text = try container.decode(String.self)
        guard let selector = ProfileSelector(text) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Expected model/family/profile, got \(text)")
        }
        self = selector
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(description)
    }
}
