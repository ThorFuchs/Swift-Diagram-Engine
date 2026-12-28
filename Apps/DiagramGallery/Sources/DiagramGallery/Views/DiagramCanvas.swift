import SwiftUI
import PDFKit

/// A drawn diagram as a zoomable, scrollable PDF page (or pages), the way
/// Preview shows it: pinch or ⌘-scroll to zoom, text selectable where the
/// engine kept text as text.
struct PDFCanvas {
    let pdf: Data
    /// A light page under engines that only draw on white.
    let paper: Bool
    /// The colour of that page.
    var color: Color = .white

    @MainActor private func makeView() -> PDFView {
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

    @MainActor private func update(_ view: PDFView, _ coordinator: Coordinator, dark: Bool = false) {
        #if os(iOS)
        let backdrop = UIColor(paper ? color : dark ? Color(white: 0.11) : .white).cgColor
        guard coordinator.pdf != pdf || coordinator.backdrop != backdrop else { return }
        coordinator.backdrop = backdrop
        #else
        guard coordinator.pdf != pdf else { return }
        #endif
        coordinator.pdf = pdf
        let document = PDFDocument(data: pdf)
        #if os(iOS)
        document?.delegate = coordinator
        for index in 0..<(document?.pageCount ?? 0) {
            (document?.page(at: index) as? BackedPage)?.backdrop = backdrop
        }
        #endif
        view.document = document
        #if os(iOS)
        // A continuous view fits the width only and cuts off a tall drawing in the low canvas of an iPhone.
        view.displayMode = view.document?.pageCount == 1 ? .singlePage : .singlePageContinuous
        #endif
        view.autoScales = true
        view.displaysPageBreaks = paper
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject {
        var pdf: Data?
        #if os(iOS)
        var backdrop: CGColor?
        #endif
    }
}

#if os(iOS)
extension PDFCanvas.Coordinator: PDFDocumentDelegate {
    nonisolated func classForPage() -> AnyClass { BackedPage.self }
}

/// A page on a colour of its own. PDFKit puts white under every page, and the light
/// lines of a dark drawing disappear on it.
private final class BackedPage: PDFPage {
    nonisolated(unsafe) var backdrop: CGColor?

    override func draw(with box: PDFDisplayBox, to context: CGContext) {
        if let backdrop {
            context.saveGState()
            context.setFillColor(backdrop)
            context.fill(bounds(for: box))
            context.restoreGState()
        }
        super.draw(with: box, to: context)
    }
}
#endif

#if os(macOS)
extension PDFCanvas: NSViewRepresentable {
    func makeNSView(context: Context) -> PDFView { makeView() }
    func updateNSView(_ view: PDFView, context: Context) { update(view, context.coordinator) }
}
#else
extension PDFCanvas: UIViewRepresentable {
    func makeUIView(context: Context) -> PDFView { makeView() }
    func updateUIView(_ view: PDFView, context: Context) {
        update(view, context.coordinator, dark: context.environment.colorScheme == .dark)
    }
}
#endif

/// A vector picture that scales sharply and keeps its proportions.
///
/// AppKit draws a PDF as an image. UIKit has no such image, so there the page is drawn into a canvas.
struct VectorPicture: View {
    #if os(macOS)
    private let image: NSImage

    init(_ image: NSImage) { self.image = image }

    init?(pdf: Data) {
        guard let image = NSImage(data: pdf) else { return nil }
        self.init(image)
    }

    var body: some View {
        Image(nsImage: image)
            .resizable()
            .interpolation(.high)
            .aspectRatio(contentMode: .fit)
    }
    #else
    private let page: CGPDFPage
    private let box: CGRect

    init?(pdf: Data) {
        guard let provider = CGDataProvider(data: pdf as CFData),
              let page = CGPDFDocument(provider)?.page(at: 1) else { return nil }
        let box = page.getBoxRect(.cropBox)
        guard box.width > 0, box.height > 0 else { return nil }
        self.page = page
        self.box = box
    }

    var body: some View {
        Canvas { context, size in
            context.withCGContext { context in
                context.translateBy(x: 0, y: size.height)
                context.scaleBy(x: size.width / box.width, y: -size.height / box.height)
                context.translateBy(x: -box.minX, y: -box.minY)
                context.interpolationQuality = .high
                context.drawPDFPage(page)
            }
        }
        .aspectRatio(box.width / box.height, contentMode: .fit)
    }
    #endif
}

/// The first page of a PDF as a vector image that scales sharply.
struct PDFThumbnail: View {
    let pdf: Data

    var body: some View {
        if let picture = VectorPicture(pdf: pdf) {
            picture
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
