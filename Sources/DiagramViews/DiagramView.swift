// SPDX-License-Identifier: Apache-2.0
#if canImport(SwiftUI) && canImport(CoreGraphics)
import CoreGraphics
import Diagrams
import DiagramRuntime
import ImageIO
import SwiftUI

/// Shows one diagram drawn by a ``DiagramRuntime``.
///
/// The view uses the same path as every other host: a ``DiagramSlot``, so a
/// result for an older request is never shown over a newer one. While a
/// diagram draws, or when it fails, the source stays visible.
public struct DiagramView: View {
    let request: DiagramRequest
    let runtime: DiagramRuntime
    @State private var slot: DiagramSlot?
    @State private var phase: Phase = .drawing
    @Environment(\.displayScale) private var displayScale

    enum Phase {
        case drawing
        case drawn(DiagramArtwork, CGImage?)
        case failed(DiagramRenderError)
    }

    public init(_ request: DiagramRequest, runtime: DiagramRuntime) {
        self.request = request
        self.runtime = runtime
    }

    public var body: some View {
        content
            .task(id: request) { await draw() }
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case .drawing:
            source.overlay(alignment: .topTrailing) { ProgressView().controlSize(.small).padding(4) }
        case .drawn(let artwork, let image?):
            Image(decorative: image, scale: displayScale)
                .resizable()
                .frame(width: artwork.width, height: artwork.height)
                .accessibilityLabel(Text("\(artwork.language.description) diagram"))
        case .drawn:
            source
        case .failed(let error):
            VStack(alignment: .leading, spacing: 6) {
                Label(error.description, systemImage: "exclamationmark.triangle")
                    .font(.callout)
                source
            }
        }
    }

    private var source: some View {
        Text(request.source)
            .font(.system(.body, design: .monospaced))
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    @MainActor private func draw() async {
        let slot = self.slot ?? DiagramSlot(runtime: runtime)
        self.slot = slot
        if let cached = runtime.cached(request) {
            show(cached)
            return
        }
        phase = .drawing
        switch await slot.render(request) {
        case .current(let result): show(result)
        case .obsolete, .cancelled: break
        }
    }

    @MainActor private func show(_ result: Result<DiagramArtwork, DiagramRenderError>) {
        switch result {
        case .success(let artwork):
            phase = .drawn(artwork, Self.image(artwork, scale: displayScale))
        case .failure(let error):
            phase = .failed(error)
        }
    }

    static func image(_ artwork: DiagramArtwork, scale: Double) -> CGImage? {
        guard let png = try? artwork.png(scale: max(scale, 1)),
              let source = CGImageSourceCreateWithData(png as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
}
#endif
