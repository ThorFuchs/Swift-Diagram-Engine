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
    /// Words that a drawing with the option has.
    public var shows: [String]?

    public init(id: String, type: String, uses: [String], set: [String: JSONValue], shows: [String]? = nil) {
        self.id = id
        self.type = type
        self.uses = uses
        self.set = set
        self.shows = shows
    }
}

public struct FixtureFile: Codable, Sendable {
    public var version: Int
    public var fixtures: [OptionFixture]

    public init(version: Int = 1, fixtures: [OptionFixture]) {
        self.version = version
        self.fixtures = fixtures
    }
}

/// A document to send along the route, and what is known about it.
struct Fixture: Sendable {
    static let example = "example", computation = "computation", style = ["theme": "editorial"]

    var id: String
    var document: DiagramDocument
    var uses: [String] = []
    var shows: [String] = []

    static func example(_ specimen: Specimen) throws -> Fixture {
        Fixture(id: example, document: try DiagramDocument(example: specimen, style: style))
    }

    /// The catalogue's raw rows with its pipeline.
    static func computation(_ computation: DiagramComputation) throws -> Fixture {
        let example = computation.example
        let bound = try computation.bound(to: example.columns, settings: example.settings ?? [:])
        guard let selector = ProfileSelector(computation.type.description) else { throw FixtureError("\(computation.type) is no selector") }
        let document = DiagramDocument(
            source: .init(content: .rows(example.rows), context: bound.context.merging(example.context ?? [:]) { $1 }),
            prepare: bound.pipeline, projection: .init(type: selector, additive: true), style: style)
        return Fixture(id: self.computation, document: document)
    }

    static func option(_ option: OptionFixture, of specimen: Specimen) throws -> Fixture {
        var root = try JSONDecoder().decode(JSONValue.self, from: Data(example(specimen).document.text().utf8))
        for (pointer, value) in option.set.sorted(by: { $0.key < $1.key }) {
            let steps = pointer.split(separator: "/").map { $0.replacingOccurrences(of: "~1", with: "/").replacingOccurrences(of: "~0", with: "~") }
            guard pointer.hasPrefix("/"), let next = put(value, at: steps[...], in: root) else {
                throw FixtureError("\(option.id) of \(option.type): nothing at \(pointer)")
            }
            root = next
        }
        return Fixture(id: option.id, document: try DiagramDocument(parsing: String(decoding: JSONEncoder().encode(root), as: UTF8.self)),
                       uses: option.uses, shows: option.shows ?? [])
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
