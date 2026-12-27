// SPDX-License-Identifier: Apache-2.0
import DiagramRuntime

/// How far one step of a route came. The words are those of `schema/profile-coverage-2.schema.json`.
public enum StepState: String, Codable, Sendable {
    case passed
    /// There is nothing to do, such as a preparation of rows that are ready.
    case notNeeded
    /// The input was turned down with a reason, before anything wrong could be drawn.
    case refused
    /// This composition doesn't offer it, such as a recipe, a platform or a format that doesn't exist.
    case unsupported
    /// Something from outside is missing, or an earlier step didn't pass.
    case blocked
    /// It could have run and didn't.
    case notRun
    /// It ran, and nobody can tell from here whether the result is right.
    case unknown
    /// It ran and is wrong.
    case failed
}

public struct Step: Codable, Hashable, Sendable {
    public var state: StepState
    public var code: String?
    public var message: String?

    public init(_ state: StepState, _ code: String? = nil, _ message: String? = nil) {
        self.state = state
        self.code = code
        self.message = message.map { String($0.prefix(500)) }
    }
}

public struct Note: Codable, Hashable, Sendable {
    public var code: String
    public var path: String
    public var message: String
}

/// A member of the input that the drawing leaves out. It always has a name here; one that nobody named is a failure.
public struct OmittedOption: Codable, Hashable, Sendable {
    public var option: String
    public var path: String
    public var effect: String
    public var message: String
    /// The engines that draw it.
    public var engines: [String]
}

/// What was read back from one drawing.
public struct Output: Codable, Hashable, Sendable {
    public var format: String
    public var step: Step
    public var width: Double?
    public var height: Double?
    public var pages: Int?
    /// Shapes and texts of an SVG.
    public var elements: Int?
    /// `searchable`, or `outlines` where the engine draws glyphs as shapes.
    public var text: String?
    public var labelsExpected: Int?
    public var labelsFound: Int?
    /// Words that this case has to show, and those of them that the drawing has.
    public var wordsExpected: Int?
    public var wordsFound: Int?
    /// Shapes and texts of an SVG by the layer that the file names, such as `outlines`.
    public var layers: [String: Int]?
    /// These two change from system to system, so the export keeps them apart.
    public var ink: Double?
    public var digest: String?

    public init(format: String, step: Step) {
        self.format = format
        self.step = step
    }
}

/// One fixture on one engine. The engine is the one that was asked for.
public struct Observation: Codable, Sendable {
    public var record = "observation"
    public var type: String
    public var engine: String
    public var fixture: String
    public var fixtureDigest: String?
    public var contract = Step(.notRun)
    public var preparation = Step(.notRun)
    public var selection = Step(.notRun)
    public var projection = Step(.notRun)
    public var backend = Step(.notRun)
    /// What the case says about adding the values up, or nil if it says nothing.
    public var additive: Bool?
    /// Each rule that the case breaks, with its path.
    public var violations: [Note] = []
    public var suitability: String?
    /// The engine whose language the request or the drawing has.
    public var usedEngine: String?
    public var backendVersion: String?
    public var sourceDigest: String?
    public var unresolvedInputs: [Note] = []
    public var defaults: [String] = []
    public var omittedOptions: [OmittedOption] = []
    public var outputs: [Output] = []

    public init(type: String, engine: String, fixture: String) {
        self.type = type
        self.engine = engine
        self.fixture = fixture
    }
}

/// The first line of a file of observations.
public struct RunHeader: Codable, Sendable {
    public struct Backend: Codable, Sendable {
        public var engine: String
        public var language: String
        public var package: String
        public var platforms: [String]
        public var formats: [String]
        /// The version that this build links, or nil with a reason.
        public var version: String?
        public var unavailable: String?
    }

    public var record = "run"
    public var format = 2
    public var platform: String
    public var architecture: String
    public var catalogueTypes: [String]
    public var backends: [Backend]
    public var labels: [String: String]
    public var shard: Int
    public var shards: Int
    public var renders: Bool
}

public struct RunEnd: Codable, Sendable {
    public var record = "end"
    public var observations: Int
    public var seconds: Double

    public init(observations: Int, seconds: Double) {
        self.observations = observations
        self.seconds = seconds
    }
}
