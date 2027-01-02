import SwiftUI
import SwiftHighlight
import SwiftHighlightEditor
import DiagramEngines
import DiagramKitUI
import Diagrams

/// The diagram drawn live: while a new version draws, the last one stays
/// in place; when the source doesn't draw, the engine's message floats
/// over the last good drawing.
struct LiveCanvas: View {
    let key: DrawingKey
    let store: DrawingStore
    /// A page under the drawing.
    let paper: Bool
    /// Its colour: white, or the background of the chosen theme.
    var paperColor: Color = .white
    @State private var shown: Drawing?
    @State private var selection: DiagramElementID?
    @AppStorage("canvasSelects") private var selects = true

    private var failure: DrawingFailure? {
        if case .failed(let failure) = store.state(key) { failure } else { nil }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            if let shown {
                Page(paper: paper, color: paperColor) {
                    if selects, let scene = shown.scene {
                        DiagramSceneView(scene, selection: $selection, fonts: .catalogue, style: shown.style)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        PDFCanvas(pdf: shown.pdf, paper: paper, color: paperColor)
                    }
                }
                .padding(20)
                .padding(.top, shown.scene == nil ? 0 : 28)
                .opacity(failure == nil ? 1 : 0.35)
                .blur(radius: failure == nil ? 0 : 2)
            } else if failure == nil {
                ProgressView("Drawing…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            if let failure {
                FailureView(failure: failure)
                    .frame(maxHeight: shown == nil ? .infinity : nil)
                    .padding(24)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .topTrailing) {
            if shown?.scene != nil { modes }
        }
        .animation(.smooth(duration: 0.25), value: failure)
        .onChange(of: key) { selection = nil }
        .task(id: key) {
            if case .drawn(let drawing) = store.state(key) { shown = drawing; return }
            await store.load(key)
            if case .drawn(let drawing) = store.state(key) {
                withAnimation(.smooth(duration: 0.2)) { shown = drawing }
            }
        }
    }
}

private extension LiveCanvas {
    /// A drawing with elements can be explored or, as a PDF page, zoomed.
    var modes: some View {
        Picker("Pointer", selection: $selects) {
            Label("Select", systemImage: "cursorarrow").tag(true)
                .help("Point at a mark for its value, click to select it")
            Label("Zoom", systemImage: "plus.magnifyingglass").tag(false)
                .help("Zoom and scroll the drawing as a PDF page")
        }
        .pickerStyle(.segmented)
        .labelStyle(.iconOnly)
        .labelsHidden()
        .fixedSize()
        .padding(12)
    }
}

/// The source in Swift-Highlight's editor, with the engine's grammar and
/// the line an error names underlined.
struct SourceEditor: View {
    @Binding var text: String
    let engine: GalleryEngine
    let failure: DrawingFailure?

    var body: some View {
        CodeEditor(text: $text, language: engine.language)
            .codeTheme(.xcode)
            .codeBracketClosing()
            .codeBracketMatching()
            .codeDiagnostics(diagnostics)
            .accessibilityLabel("\(engine.title) source")
    }

    private var diagnostics: [CodeDiagnostic] {
        guard let failure, let range = Self.range(of: failure, in: text) else { return [] }
        return [CodeDiagnostic(range: range, severity: .error, message: failure.message, source: engine.title)]
    }

    /// The UTF-16 range from the error's column to the end of its line.
    nonisolated static func range(of failure: DrawingFailure, in text: String) -> NSRange? {
        guard let line = failure.line, line >= 1 else { return nil }
        let lines = text.components(separatedBy: "\n")
        guard line <= lines.count else { return nil }
        let start = lines[..<(line - 1)].reduce(0) { $0 + $1.utf16.count + 1 }
        let length = lines[line - 1].utf16.count
        let column = min(max((failure.column ?? 1) - 1, 0), length)
        return NSRange(location: start + column, length: max(length - column, min(1, length)))
    }
}

/// Copy, Save As and the render time, as one glass group.
struct DrawingActions: View {
    let drawing: Drawing?
    let source: String
    let engine: GalleryEngine
    let name: String
    @Environment(\.showsOneColumn) private var showsOneColumn

    var body: some View {
        // In a single column Copy moves into the menu and leaves the bar to the title.
        if !showsOneColumn { copy }
        Menu(Self.exportTitle, systemImage: Self.exportSymbol) {
            ForEach(ExportFormat.allCases) { format in
                ExportButton(format: format, drawing: drawing, source: source, engine: engine, name: name)
            }
            Divider()
            if showsOneColumn { copy }
            Button("Copy Source", systemImage: "doc.plaintext") { Export.copySource(source) }
        }
        .help("Save the drawing as PDF, SVG or PNG, or its source")
    }

    private var copy: some View {
        Button("Copy", systemImage: "doc.on.doc") {
            if let drawing { Export.copy(drawing, source: source) }
        }
        .disabled(drawing == nil)
        .help("Copy the drawing as PDF and PNG, with its source")
        .keyboardShortcut("c", modifiers: [.command, .shift])
    }

    #if os(macOS)
    private static let exportTitle = "Save As", exportSymbol = "square.and.arrow.down"
    #else
    private static let exportTitle = "Share", exportSymbol = "square.and.arrow.up"
    #endif
}
