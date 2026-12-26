// SPDX-License-Identifier: Apache-2.0
// Compiled where Package.swift links Swift-GraphViz (macOS and iOS).
#if canImport(GraphViz)
import CoreGraphics
import Diagrams
import Foundation
import GraphViz
import VectorKit

/// Graphviz graphs in DOT through Swift-GraphViz's native engine, drawn as
/// PDF by Swift-VectorKit. Graphviz has no dark theme: graphs are drawn for
/// a light background. macOS and iOS only.
@MainActor
public final class GraphvizDiagramEngine: DiagramEngine {
    public nonisolated static let descriptor = DiagramEngineDescriptor(
        language: .graphviz, displayName: "Graphviz",
        engineVersion: "graphviz-\(GraphvizEngine.graphvizVersion)+swift-diagram-engine.1",
        upstreamVersion: GraphvizEngine.graphvizVersion,
        package: "Swift-GraphViz", fenceNames: ["dot", "graphviz"], fileExtensions: ["dot", "gv"],
        sourceFormat: .text, maximumSourceLength: GraphvizEngine.maximumSourceLength,
        supportsDarkAppearance: false)

    /// A registration that creates an engine.
    public nonisolated static var registration: DiagramRegistry.Registration {
        DiagramRegistry.Registration(descriptor: descriptor) { GraphvizDiagramEngine() }
    }

    public init() {}

    public func render(_ request: DiagramRequest) async throws -> DiagramArtwork {
        try request.style?.validate()
        let language = request.language
        let layout = Self.layout(in: request.source)
        // The style as graph, node and edge defaults after the opening brace.
        let fills = DocumentFills(parts: request)
        let injection = (fills?.style ?? request.style)?.graphvizInjection(for: request.source)
        let source = injection?.apply(to: request.source) ?? request.source
        return try await Task.detached(priority: .userInitiated) {
            do {
                let drawing = try GraphvizEngine().svg(source, options: GraphvizOptions(layout: layout))
                try Task.checkCancellation()
                let svg = fills?.apply(to: drawing.svg) ?? drawing.svg
                let fonts = StyleFonts.renderer(for: request.style) ?? VectorRenderer()
                let pdf = try fills == nil ? drawing.pdf(renderer: fonts) : fonts.pdf(from: Self.inPoints(svg))
                return DiagramArtwork(language: language, pdf: pdf.data, svg: svg,
                                      width: pdf.size.width, height: pdf.size.height,
                                      engineVersion: Self.descriptor.engineVersion)
            } catch let error as GraphvizError {
                throw DiagramError(error).restored(by: injection)
            }
        }.value
    }

    /// The SVG with a root size without `pt`, as Swift-GraphViz gives it to VectorKit: there, one unit is one point.
    nonisolated static func inPoints(_ svg: String) -> String {
        svg.replacing(/(<svg\s+width="[\d.]+)pt("\s+height="[\d.]+)pt"/, maxReplacements: 1) { "\($0.1)\($0.2)\"" }
    }

    /// The `layout` a DOT source asks for in its graph attributes, as
    /// Graphviz's `-K` would; `dot` if it asks for none or an unknown one.
    nonisolated static func layout(in source: String) -> GraphvizLayout {
        let pattern = #"(?m)^\s*(?:graph\s*\[[^\]]*?)?\blayout\s*=\s*"?([a-z]+)"?"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: source, range: NSRange(source.startIndex..., in: source)),
              let range = Range(match.range(at: 1), in: source) else { return .dot }
        return GraphvizLayout(rawValue: String(source[range])) ?? .dot
    }
}

extension DiagramError {
    init(_ error: GraphvizError) {
        switch error {
        case .parse(let diagnostic):
            self = .parse(DiagramDiagnostic(message: diagnostic.message, line: diagnostic.line,
                                            column: diagnostic.column, utf16Offset: diagnostic.utf16Offset))
        case .tooLong: self = .tooLong(limit: GraphvizEngine.maximumSourceLength)
        case .invalidOptions(let message): self = .invalidOptions(message)
        case .engine(let message): self = .engine(message)
        }
    }
}
#endif
