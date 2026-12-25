// SPDX-License-Identifier: Apache-2.0

/// How one engine draws one diagram type today.
///
/// The build derives these from the recipes, the gallery's examples and the
/// packages without a release, so the list can't promise more than exists.
/// ``Profile/historicalEngines`` and ``Profile/candidateEngines`` are older
/// proposals; use realizations to say what works.
public struct Realization: Codable, Hashable, Sendable {
    public enum Route: String, Codable, Hashable, Sendable, CaseIterable {
        /// A recipe writes the engine's source from the type's contract, so a
        /// diagram document draws with this engine.
        case recipe
        /// The engine draws the type from its own typed input.
        case native
        /// The gallery has hand-written source that shows the type.
        case example
        /// A package without a release draws it; this package doesn't link it.
        case unreleased
    }

    /// Canonical `model/family/profile`.
    public var type: ProfileSelector
    /// The catalogue engine id, such as `vega-lite`.
    public var engine: String
    public var route: Route
    /// How many gallery examples show the type with this engine.
    public var examples: Int
}

/// Which diagram type an example of the Diagram Gallery shows.
public struct CatalogExample: Codable, Hashable, Sendable, Identifiable {
    /// The catalogue engine id.
    public var engine: String
    /// The file below the gallery's examples folder, such as
    /// `plot/bar/simple-books-read.plot.json`.
    public var path: String
    /// The type it shows, or nil with a ``note`` that says why there is none.
    public var type: ProfileSelector?
    public var note: String?

    public var id: String { path }
}

struct RealizationFile: Codable, Sendable {
    var realizations: [Realization]
    var examples: [CatalogExample]
}

extension Catalog {
    /// What draws `type` today, in the catalogue's engine order. Empty: nothing yet.
    public func realizations(of type: ProfileSelector) -> [Realization] {
        let type = current(type)
        return realizations.filter { $0.type == type }
    }

    /// The gallery's examples of `type`, from every engine.
    public func examples(of type: ProfileSelector) -> [CatalogExample] {
        let type = current(type)
        return examples.filter { $0.type == type }
    }
}
