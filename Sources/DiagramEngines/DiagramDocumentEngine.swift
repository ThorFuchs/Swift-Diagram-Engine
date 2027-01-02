// SPDX-License-Identifier: Apache-2.0
import DiagramPreparation
import DiagramProjection
import DiagramRuntime
import Diagrams
import Foundation
import JSON

extension DiagramLanguage {
    /// A `DiagramDocument`: data, what is computed from it and how it is shown, as JSON that names no engine.
    public static let diagram = DiagramLanguage(id: "diagram")!
}

/// Diagram documents as a language of their own, so that a code block with the word `diagram` is drawn like one with
/// `mermaid`.
///
/// ```json
/// {
///   "version": 1,
///   "source": {
///     "columns": { "region": { "order": ["North", "South"] }, "sales": { "unit": "items" } },
///     "rows": [ { "region": "North", "sales": 125 }, { "region": "South", "sales": 80 } ]
///   },
///   "projection": {
///     "type": "keyed-measures/bar/vertical-category-column",
///     "roles": { "category": "region", "value": "sales" }
///   }
/// }
/// ```
///
/// The engine computes the document's preparation, chooses one of the other engines and lets it draw; see
/// `Projector.project(_:for:appearance:style:)` for the choice. The diagram takes the request's appearance and style,
/// unless the document names a theme or profile. Its size is the document's, so the request's chart size isn't used.
///
/// A mistake in the document is a `DiagramError.parse(_:)` that names each place in it, such as
/// `source.columns.region.order`, and what to do. Where no engine draws the diagram type, it is
/// `DiagramError.unsupportedLanguage(_:)`, so a host shows the source.
@MainActor
public final class DiagramDocumentEngine: DiagramEngine {
    /// The longest document, in UTF-8 bytes.
    public nonisolated static let maximumSourceLength = 1 << 20

    /// The registration for documents that `engines` draw.
    ///
    /// The versions of the engines and the recipes are part of the version, so a cache never shows an older drawing.
    /// The engines are created when a document needs them.
    public nonisolated static func registration(engines: [DiagramRegistry.Registration]) -> DiagramRegistry.Registration {
        let engines = engines.filter { $0.descriptor.language != .diagram }
        let parts = [String(RecipeBook.bundledRevision, radix: 16)] + engines.map(\.descriptor.engineVersion)
        let descriptor = DiagramEngineDescriptor(
            language: .diagram, displayName: "Diagram document",
            engineVersion: "diagram-document-\(DiagramDocument.version)+swift-diagram-engine.1+engines." + StableHash.text(of: parts),
            upstreamVersion: String(DiagramDocument.version), package: "Swift-Diagram-Engine", fenceNames: ["diagram"],
            fileExtensions: ["diagram.json"], sourceFormat: .json, maximumSourceLength: maximumSourceLength,
            supportsDarkAppearance: true)
        return DiagramRegistry.Registration(descriptor: descriptor) {
            DiagramDocumentEngine(engines: engines, version: descriptor.engineVersion)
        }
    }

    private let registrations: [DiagramRegistry.Registration]
    private let version: String
    private var registry: DiagramRegistry?
    private var projector: Task<Projector, any Error>?

    init(engines: [DiagramRegistry.Registration], version: String) {
        (registrations, self.version) = (engines, version)
    }

    public func render(_ request: DiagramRequest) async throws -> DiagramArtwork {
        guard request.source.utf8.count <= Self.maximumSourceLength else { throw DiagramError.tooLong(limit: Self.maximumSourceLength) }
        let projection = try await projection(for: request)
        let artwork = try await engines().render(projection.request)
        return artwork.stamped(language: request.language, engineVersion: version)
    }

    /// The request to the engine that draws the document, and what the projection found.
    public func projection(for request: DiagramRequest) async throws -> Projection {
        let support = RenderSupport(runtime: DiagramRuntime(registry: try engines(), capabilities: DiagramRegistry.standardCapabilities))
        do {
            let projector = try await loadedProjector()
            var projection = try await projector.project(DiagramDocument(parsing: request.source), for: support,
                                                         appearance: request.appearance, style: request.style)
            projection.request.idPrefix = request.idPrefix
            return projection
        } catch let error as DiagramDocumentError {
            throw DiagramError.parse(DiagramDiagnostic(message: error.description))
        } catch let error as NoRendererError {
            throw DiagramError.unsupportedLanguage(error.routes.lazy.compactMap(\.language).first ?? request.language)
        } catch let error as JSONFailure {
            guard !error.isCancellation else { throw CancellationError() }
            throw DiagramError.parse(DiagramDiagnostic(json: error, in: request.source))
        }
    }

    /// Reads the catalogue and the recipes once, away from the main actor.
    private func loadedProjector() async throws -> Projector {
        if let projector { return try await projector.value }
        let loading = Task.detached(priority: Task.currentPriority) { try Projector.bundled() }
        projector = loading
        return try await loading.value
    }

    private func engines() throws -> DiagramRegistry {
        if let registry { return registry }
        let made = try DiagramRegistry(registrations)
        registry = made
        return made
    }

    public func prewarm() async { _ = try? await loadedProjector() }

    public func reset() {
        registry?.unload()
        projector = nil
    }
}

extension DiagramArtwork {
    /// The same drawing under another language or version.
    func stamped(language: DiagramLanguage? = nil, engineVersion: String) -> DiagramArtwork {
        var copy = DiagramArtwork(language: language ?? self.language, pdf: pdf, svg: svg, width: width, height: height, baseline: baseline,
                                  engineVersion: engineVersion)
        copy.scene = scene
        return copy
    }
}

extension DiagramDiagnostic {
    /// Text that isn't JSON, with its place. Swift-JSON counts columns in UTF-8 bytes, a diagnostic in UTF-16 units.
    package init(json failure: JSONFailure, in source: String) {
        self.init(message: "This is not valid JSON (\(failure.code.rawValue)).")
        guard let place = failure.location, let bytes = Int(exactly: place.byteOffset), bytes <= source.utf8.count else { return }
        let before = String(decoding: source.utf8.prefix(bytes), as: UTF8.self)
        let lines = before.split(separator: "\n", omittingEmptySubsequences: false)
        line = lines.count
        column = (lines.last?.utf16.count ?? 0) + 1
        utf16Offset = before.utf16.count
    }
}
