// SPDX-License-Identifier: Apache-2.0
/// A rendering engine in the active scope. The catalogue only describes
/// engines; it never links one.
public struct EngineScope: Codable, Sendable {
    public var schemaVersion: Int
    public var status: String
    public var asOf: String
    public var engines: [Engine]
    public var excluded: [Exclusion]

    public struct Exclusion: Codable, Sendable {
        public var id: String
        public var reason: String
    }
}

public struct Engine: Codable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var package: String?
    public var repository: String?
    public var lane: String
    public var lifecycle: String
    public var technicalDispatch: String?
    public var input: String?
    public var realization: String?
    public var scope: String?
    public var holds: String?
}
