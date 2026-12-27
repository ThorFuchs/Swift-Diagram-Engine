// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import DiagramProfiles
import DiagramProjection
import Foundation
import JSON

/// Members to set in the example of a type, from `tools/coverage/fixtures.json`.
public struct OptionFixture: Codable, Sendable {
    public var id: String
    public var type: String
    /// The members of the contract that it adds, such as `data/*/icon`.
    public var uses: [String]
    /// Values by JSON Pointer into the diagram document.
    public var set: [String: JSONValue]
    /// Members of the example to leave out, by JSON Pointer.
    public var remove: [String]?
    /// Words that a drawing with the option has.
    public var shows: [String]?
    /// Words that it can't have, because this case replaces or removes them.
    public var hides: [String]?
    /// Why the values may be added up. Whoever says that they may has to give the reason.
    public var basis: String?

    public init(id: String, type: String, uses: [String], set: [String: JSONValue], remove: [String]? = nil, shows: [String]? = nil, hides: [String]? = nil, basis: String? = nil) {
        self.id = id
        self.type = type
        self.uses = uses
        self.set = set
        self.remove = remove
        self.shows = shows
        self.hides = hides
        self.basis = basis
    }

    static let additive = "/projection/additive"
}

/// Test cases that belong together: they differ in one fact or one member, so that the drawings can be compared.
public struct Control: Codable, Sendable {
    public struct Member: Codable, Sendable {
        /// `example` or the name of a fixture.
        public var fixture: String
        public var role: String

        public init(fixture: String, role: String) {
            self.fixture = fixture
            self.role = role
        }
    }

    public var id: String
    public var type: String
    /// The path of the fact or member, such as `context.outlines`.
    public var input: String
    /// What the example says about the fact, and what follows for the other cases.
    public var judgement: String
    public var cases: [Member]
    /// Words that a drawing of the example has.
    public var exampleShows: [String]?

    public init(id: String, type: String, input: String, judgement: String, cases: [Member], exampleShows: [String]? = nil) {
        self.id = id
        self.type = type
        self.input = input
        self.judgement = judgement
        self.cases = cases
        self.exampleShows = exampleShows
    }
}

public struct FixtureFile: Codable, Sendable {
    public var version: Int
    public var fixtures: [OptionFixture]
    public var controls: [Control]

    public init(version: Int = 2, fixtures: [OptionFixture], controls: [Control] = []) {
        self.version = version
        self.fixtures = fixtures
        self.controls = controls
    }
}

/// A document to send along the route, and what is known about it.
struct Fixture: Sendable {
    static let example = "example", computation = "computation", style = ["theme": "editorial"]

    var id: String
    var document: DiagramDocument
    var uses: [String] = []
    var shows: [String] = []
    var hides: [String] = []

    static func example(_ specimen: Specimen) throws -> Fixture {
        Fixture(id: example, document: try DiagramDocument(example: specimen, style: style))
    }

    /// The catalogue's raw rows with its pipeline. Nobody says here whether the results may be added up.
    static func computation(_ computation: DiagramComputation) throws -> Fixture {
        let example = computation.example
        let bound = try computation.bound(to: example.columns, settings: example.settings ?? [:])
        guard let selector = ProfileSelector(computation.type.description) else { throw FixtureError("\(computation.type) is no selector") }
        let document = DiagramDocument(
            source: .init(content: .rows(example.rows), context: bound.context.merging(example.context ?? [:]) { $1 }),
            prepare: bound.pipeline, projection: .init(type: selector), style: style)
        return Fixture(id: self.computation, document: document)
    }

    static func option(_ option: OptionFixture, of specimen: Specimen) throws -> Fixture {
        var root = try JSONDecoder().decode(JSONValue.self, from: Data(example(specimen).document.text().utf8))
        for (pointer, value) in option.set.sorted(by: { $0.key < $1.key }) {
            guard pointer.hasPrefix("/"), let next = put(value, at: steps(pointer)[...], in: root) else {
                throw FixtureError("\(option.id) of \(option.type): nothing at \(pointer)")
            }
            root = next
        }
        for pointer in option.remove ?? [] {
            guard pointer.hasPrefix("/"), let next = without(steps(pointer)[...], in: root) else { throw FixtureError("\(option.id) of \(option.type): nothing to remove at \(pointer)") }
            root = next
        }
        return Fixture(id: option.id, document: try DiagramDocument(parsing: String(decoding: JSONEncoder().encode(root), as: UTF8.self)),
                       uses: option.uses, shows: option.shows ?? [], hides: option.hides ?? [])
    }

    private static func steps(_ pointer: String) -> [String] {
        pointer.split(separator: "/").map { $0.replacingOccurrences(of: "~1", with: "/").replacingOccurrences(of: "~0", with: "~") }
    }

    /// `root` without the member at a place that has to exist.
    private static func without(_ steps: ArraySlice<String>, in root: JSONValue) -> JSONValue? {
        guard let step = steps.first else { return nil }
        switch root {
        case .array(var items):
            guard let index = Int(step), items.indices.contains(index), let next = without(steps.dropFirst(), in: items[index]) else { return nil }
            items[index] = next
            return .array(items)
        case .object(var members):
            guard let member = members[step] else { return nil }
            if steps.count == 1 { members[step] = nil } else {
                guard let next = without(steps.dropFirst(), in: member) else { return nil }
                members[step] = next
            }
            return .object(members)
        default: return nil
        }
    }

    /// `value` at a place whose parents exist, or whose missing parents are objects.
    private static func put(_ value: JSONValue, at steps: ArraySlice<String>, in root: JSONValue?) -> JSONValue? {
        guard let step = steps.first else { return value }
        switch root {
        case .array(var items)?:
            guard let index = Int(step), items.indices.contains(index), let next = put(value, at: steps.dropFirst(), in: items[index]) else { return nil }
            items[index] = next
            return .array(items)
        case .object(var members)?:
            guard let next = put(value, at: steps.dropFirst(), in: members[step]) else { return nil }
            members[step] = next
            return .object(members)
        case nil: return put(value, at: steps.dropFirst(), in: nil).map { .object([step: $0]) }
        default: return nil
        }
    }
}

struct FixtureError: Error, CustomStringConvertible {
    var description: String
    init(_ description: String) { self.description = description }
}
