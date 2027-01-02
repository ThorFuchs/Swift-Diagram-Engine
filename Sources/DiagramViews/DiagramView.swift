// SPDX-License-Identifier: Apache-2.0
#if canImport(SwiftUI) && canImport(CoreGraphics)
import CoreGraphics
import DiagramKitUI
import Diagrams
import DiagramRuntime
import ImageIO
import SwiftUI

/// Shows one diagram drawn by a `DiagramRuntime`.
///
/// The view uses the same path as every other host: a `DiagramSlot`, so a
/// result for an older request is never shown over a newer one. While a
/// diagram draws, or when it fails, the source stays visible.
///
/// With ``init(_:runtime:fonts:selection:onElementTap:)`` the marks of native charts and graphs can be selected.
public struct DiagramView: View {
    let request: DiagramRequest
    let runtime: DiagramRuntime
    /// Nil shows every drawing as an image.
    private let elements: Elements?
    @State private var slot: DiagramSlot?
    @State private var phase: Phase = .drawing
    @Environment(\.displayScale) private var displayScale

    private struct Elements {
        let fonts: SceneFonts
        let selection: Binding<DiagramElementID?>?
        let onTap: ((DiagramElement) -> Void)?
    }

    enum Phase {
        case drawing
        case drawn(DiagramArtwork, CGImage?)
        case failed(DiagramRenderError)
    }

    public init(_ request: DiagramRequest, runtime: DiagramRuntime) {
        self.request = request
        self.runtime = runtime
        elements = nil
    }

    /// A diagram whose elements show their texts at the pointer, can be selected and copied, and are known to assistive technologies.
    ///
    /// That needs a drawing with a scene (`DiagramArtwork.scene`), as native charts and graphs have. Every other drawing is
    /// an image, as with ``init(_:runtime:)``. How a selected element looks is part of the request's style,
    /// `DiagramStyle.highlight`. For a menu of your own, show the scene in a `DiagramSceneView`.
    ///
    /// ```swift
    /// DiagramView(request, runtime: runtime, fonts: .catalogue, selection: $selected) { element in open(element.id) }
    /// ```
    ///
    /// - Parameters:
    ///   - fonts: The fonts that measured the drawing. With `DiagramEngines` these are `SceneFonts.catalogue`.
    ///   - selection: The marked element. Without a binding, nothing can be selected.
    ///   - onElementTap: Called for a tap or click on an element, and for Return on the selected one.
    public init(_ request: DiagramRequest, runtime: DiagramRuntime, fonts: SceneFonts, selection: Binding<DiagramElementID?>? = nil,
                onElementTap: ((DiagramElement) -> Void)? = nil) {
        self.request = request
        self.runtime = runtime
        elements = Elements(fonts: fonts, selection: selection, onTap: onElementTap)
    }

    public var body: some View {
        content
            .task(id: request) { await draw() }
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case .drawing:
            source.overlay(alignment: .topTrailing) { ProgressView().controlSize(.small).padding(4) }
        case .drawn(let artwork, _) where elements != nil && artwork.scene != nil:
            if let elements, let scene = artwork.scene { interactive(scene, elements) }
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

    @ViewBuilder private func interactive(_ scene: DiagramScene, _ elements: Elements) -> some View {
        let view = DiagramSceneView(scene, selection: elements.selection, fonts: elements.fonts, style: request.style)
        if let onTap = elements.onTap { view.onElementTap(onTap) } else { view }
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
            let isScene = elements != nil && artwork.scene != nil
            phase = .drawn(artwork, isScene ? nil : Self.image(artwork, scale: displayScale))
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
