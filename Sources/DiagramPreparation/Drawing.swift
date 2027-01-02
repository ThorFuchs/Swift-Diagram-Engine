// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import DiagramProjection
import DiagramRuntime
import Diagrams
import JSON

/// No engine of the runtime draws the diagram type of a document. The document itself may be fine.
public struct NoRendererError: Error, Hashable, Sendable, CustomStringConvertible {
    public var type: ProfileSelector
    /// The engines that could draw it, and why each doesn't here. Empty if the type has no recipe at all.
    public var routes: [SelectionRoute]

    public var description: String {
        let reasons = routes.compactMap { route -> String? in
            guard case .sourceOnly(let reason) = route.rendering else { return nil }
            return "\(route.engine): \(reason)"
        }
        return "Nothing here draws \(type)." + (reasons.isEmpty ? "" : " " + reasons.joined(separator: "; "))
    }
}

extension Projector {
    /// The request that draws a document here: computes ``PreparedDocument``, chooses the engine and projects.
    ///
    /// The document names no engine, so this call chooses one that `support` can draw with. Engines that also draw SVG come
    /// first, because their drawing stays sharp on the web, too; within that the order of `nestedEngines` holds. An engine that can't draw
    /// a part of the document, such as an arrow or the note about gathered members, gives way to the next one, and one without the
    /// notebook look to one that has it, if the style asks for that look.
    /// Nothing is left out silently.
    ///
    /// ```swift
    /// let projection = try await projector.project(document, for: RenderSupport(runtime: runtime), appearance: .dark)
    /// let artwork = try await runtime.render(projection.request)
    /// ```
    ///
    /// - Parameters:
    ///   - document: the document, with or without a preparation.
    ///   - support: what the runtime draws, `RenderSupport(runtime:)`.
    ///   - appearance: the background, unless the document or `style` names one.
    ///   - style: the style of the text around the diagram. A document that names a theme or profile keeps its own.
    /// - Throws: `DiagramDocumentError` with each place in the document, ``NoRendererError``, `DiagramError` for an
    ///   invalid `style`, or `CancellationError`.
    public func project(_ document: DiagramDocument, for support: RenderSupport, appearance: DiagramAppearance = .light,
                        style: DiagramStyle? = nil) async throws -> Projection {
        try style?.validate()
        guard let specimen = catalog.specimens(for: document.projection.type).first else {
            throw DiagramDocumentError(findings: [SelectionFinding(
                rule: "type", path: "projection.type", message: "The catalogue has no diagram type \(document.projection.type).",
                suggestion: "Use model/family/profile, such as keyed-measures/bar/grouped-column.")])
        }
        let prepared = try prepare(document).document
        let locations = DocumentLocations(document: prepared, specimen: specimen, isComputed: prepared.source.content != document.source.content)
        var input = try resolve(prepared).input
        if document.style["theme"] == nil, document.style[Self.profileKey] == nil {
            // The theme of a dark page. A style with a background of its own goes on top.
            if appearance == .dark { input.theme["theme"] = "midnight" }
            input.documentStyle = style
        }

        let routes = routes(for: specimen, support: support)
        let drawable = routes.filter(\.rendering.isRenderable)
        guard !drawable.isEmpty else { throw NoRendererError(type: specimen.selector, routes: routes) }
        let ordered = drawable.filter { $0.delivers(.svg) } + drawable.filter { !$0.delivers(.svg) }
        var refusal: [SelectionFinding]?, exact: Projection?
        for route in ordered {
            try Task.checkCancellation()
            do {
                let projection = try await project(input, engine: route.engine)
                if projection.othersNote == nil {
                    guard projection.leftOut.contains(where: { $0.path == "style.look" }) else { return projection }
                    // The notebook look was asked for, so an engine that has it is better.
                    exact = exact ?? projection
                    continue
                }
                refusal = refusal ?? [SelectionFinding(
                    rule: "addition", path: "presentation.othersNote", message: "\(route.engine) can't write the note with the gathered entries.",
                    suggestion: "Remove it.")]
            } catch let error as ProjectionError {
                // A recipe reports a cancelled task as its own failure.
                try Task.checkCancellation()
                guard let findings = locations.findings(of: error) else { throw error }
                switch error {
                // Another engine may draw it.
                case .optionsNotDrawn, .additionNotDrawn: refusal = refusal ?? findings
                default: throw DiagramDocumentError(findings: findings)
                }
            } catch let error as ExactPayloadError {
                throw DiagramDocumentError(findings: locations.findings(of: error) ?? [])
            }
        }
        if let exact { return exact }
        throw DiagramDocumentError(findings: refusal ?? [])
    }

    /// The engines with a recipe for `specimen`, in the order of `nestedEngines`, then any others.
    private func routes(for specimen: Specimen, support: RenderSupport) -> [SelectionRoute] {
        let known = recipes.engines(for: specimen.id)
        let ordered = nestedEngines.filter(known.contains) + known.filter { !nestedEngines.contains($0) }
        return ordered.map { route(to: $0, support: support) }
    }
}
