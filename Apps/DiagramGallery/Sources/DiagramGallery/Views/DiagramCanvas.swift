import SwiftUI
import PDFKit
import AppKit

/// A drawn diagram as a zoomable, scrollable PDF page (or pages), the way
/// Preview shows it: pinch or ⌘-scroll to zoom, text selectable where the
/// engine kept text as text.
struct PDFCanvas: NSViewRepresentable {
    let pdf: Data
    /// A light page under engines that only draw on white.
    let paper: Bool

    func makeNSView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displaysPageBreaks = false
        view.pageShadowsEnabled = false
        view.backgroundColor = .clear
        view.minScaleFactor = 0.1
        view.maxScaleFactor = 8
        return view
    }

    func updateNSView(_ view: PDFView, context: Context) {
        guard context.coordinator.pdf != pdf else { return }
        context.coordinator.pdf = pdf
        view.document = PDFDocument(data: pdf)
        view.autoScales = true
        view.displaysPageBreaks = paper
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator {
        var pdf: Data?
    }
}

/// The first page of a PDF as a vector image that scales sharply.
struct PDFThumbnail: View {
    let pdf: Data

    var body: some View {
        if let image = NSImage(data: pdf) {
            Image(nsImage: image)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
        } else {
            Image(systemName: "questionmark.square.dashed")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
        }
    }
}

/// Loads a diagram from the store and shows it, its error, or a spinner.
struct DrawingView<Drawn: View>: View {
    let key: DrawingKey
    let store: DrawingStore
    @ViewBuilder let drawn: (Drawing) -> Drawn

    var body: some View {
        Group {
            switch store.state(key) {
            case .drawn(let drawing):
                drawn(drawing)
                    .transition(.opacity)
            case .failed(let failure):
                FailureView(failure: failure)
            case nil:
                ProgressView()
                    .controlSize(.small)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .animation(.smooth(duration: 0.25), value: store.state(key) == nil)
        .task(id: key) { await store.load(key) }
    }
}

/// A diagram that didn't draw: the engine's message and where it points.
struct FailureView: View {
    let failure: DrawingFailure

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(failure.line.map { "Line \($0)" + (failure.column.map { ", column \($0)" } ?? "") } ?? "Doesn't draw",
                  systemImage: "exclamationmark.triangle.fill")
                .font(.headline)
                .foregroundStyle(.red)
            Text(failure.message)
                .font(.system(.callout, design: .monospaced))
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: 520, alignment: .leading)
        .glassEffect(.regular.tint(.red.opacity(0.12)), in: .rect(cornerRadius: 18))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The drawn page: on white paper for engines that draw only on light
/// backgrounds, on the theme's background under a design-token theme, and
/// straight on the glass for the others.
struct Page<Content: View>: View {
    let paper: Bool
    var color: Color = .white
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(paper ? 16 : 0)
            .background {
                if paper {
                    RoundedRectangle(cornerRadius: 14).fill(color)
                        .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
                }
            }
    }
}
