import SwiftUI
import Diagrams

/// The playground's middle column: the engine to write for, and examples
/// and files to start from.
struct PlaygroundSidebar: View {
    @Bindable var model: GalleryModel

    var body: some View {
        List {
            Section("Engine") {
                ForEach(model.engines) { engine in
                    Button {
                        withAnimation(.smooth) { model.playgroundEngine = engine }
                        model.compactColumn = .detail
                    } label: {
                        HStack {
                            Label {
                                Text(engine.title)
                            } icon: {
                                Image(systemName: engine.symbol).foregroundStyle(engine.tint)
                            }
                            Spacer()
                            if engine == model.playgroundEngine {
                                Image(systemName: "checkmark").foregroundStyle(.tint)
                            }
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
            Section("Start from") {
                Button("Open File…", systemImage: "folder") { model.chooseFile(.diagram) }
                    .buttonStyle(.plain)
                Button("Blank \(model.playgroundEngine.title) Starter", systemImage: "doc.badge.plus") {
                    model.openInPlayground(model.playgroundEngine.starter, engine: model.playgroundEngine)
                }
                .buttonStyle(.plain)
                ForEach(model.catalogue.examples(of: model.playgroundEngine)) { example in
                    Button {
                        model.openInPlayground(model.source(of: example), engine: example.engine)
                    } label: {
                        Label(example.title, systemImage: "doc.text")
                            .lineLimit(1)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .navigationTitle("Playground")
    }
}

/// The source and its drawing: with a divider to drag on the Mac, side by side on a wide iPad, and
/// the drawing above the source where there is less room.
private struct Panes<Source: View, Drawn: View>: View {
    @ViewBuilder let source: Source
    @ViewBuilder let drawing: Drawn
    #if os(iOS)
    @State private var isWide = false
    #endif

    var body: some View {
        #if os(macOS)
        HSplitView {
            source
            drawing
        }
        #else
        let layout = isWide ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
        layout {
            drawing
            source
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onGeometryChange(for: Bool.self) { $0.size.width >= 700 } action: { isWide = $0 }
        #endif
    }
}

/// Write a diagram in any engine and watch it drawn as you type: the
/// highlighted source beside the drawing.
struct PlaygroundView: View {
    @Bindable var model: GalleryModel
    /// The source a moment after the last keystroke, and its engine.
    @State private var settled: (engine: GalleryEngine, source: String)?
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.showsOneColumn) private var showsOneColumn

    private var engine: GalleryEngine { model.playgroundEngine }
    private var key: DrawingKey {
        let source = settled.flatMap { $0.engine == engine ? $0.source : nil } ?? model.playgroundSource
        return DrawingKey(engine: engine, source: source, darkAppearance: colorScheme == .dark, look: model.look)
    }
    private var drawing: Drawing? {
        if case .drawn(let drawing) = model.store.state(key) { drawing } else { nil }
    }
    private var failure: DrawingFailure? {
        if case .failed(let failure) = model.store.state(key) { failure } else { nil }
    }

    var body: some View {
        Panes {
            SourceEditor(text: $model.playgroundSource, engine: engine, failure: failure)
                .clipShape(.rect(cornerRadius: 18))
                .glassEffect(.regular, in: .rect(cornerRadius: 18))
                .padding(16)
                #if os(macOS)
                .frame(minWidth: 280, idealWidth: 460)
                #endif
                .id(engine)
        } drawing: {
            LiveCanvas(key: key, store: model.store, paper: key.paper(darkAppearance: colorScheme == .dark), paperColor: key.paperColor)
                #if os(macOS)
                .frame(minWidth: 320)
                #endif
        }
        .background { AuroraBackground(tint: engine.tint).ignoresSafeArea() }
        .navigationTitle("Playground")
        .navigationSubtitle(model.playgroundFile?.lastPathComponent ?? engine.title)
        .toolbar {
            ToolbarItem(placement: .status) {
                if let drawing {
                    Text("\(drawing.milliseconds, format: .number.precision(.fractionLength(0))) ms")
                        .font(.callout.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Picker("Engine", selection: $model.playgroundEngine.animation(.smooth)) {
                    ForEach(model.engines) { engine in
                        Label(engine.title, systemImage: engine.symbol).tag(engine)
                    }
                }
                .pickerStyle(.menu)
                .help("The engine that draws the source")
            }
            ToolbarItem(placement: showsOneColumn ? .secondaryAction : .primaryAction) {
                ThemeMenu(model: model, engine: engine)
            }
            ToolbarItem(placement: showsOneColumn ? .secondaryAction : .primaryAction) {
                RequestButton(request: GalleryRenderer.request(engine, source: key.source, dark: key.dark,
                                                               hints: key.hints, look: key.look))
            }
            ToolbarSpacer(.fixed, placement: .primaryAction)
            ToolbarItemGroup(placement: .primaryAction) {
                DrawingActions(drawing: drawing, source: model.playgroundSource, engine: engine,
                               name: model.playgroundFile?.deletingPathExtension().lastPathComponent ?? "diagram")
            }
        }
        .task(id: [engine.rawValue, model.playgroundSource]) {
            if settled?.engine == engine { try? await Task.sleep(for: .milliseconds(300)) }
            guard !Task.isCancelled else { return }
            settled = (engine, model.playgroundSource)
        }
    }
}

/// Shows the request the engine gets for the playground's source.
struct RequestButton: View {
    let request: DiagramRequest
    @State private var shown = false

    var body: some View {
        Button("Request", systemImage: "shippingbox") { shown.toggle() }
            .help("The request Swift-Diagram-Engine draws: language, appearance, size, style and the source as sent")
            .popover(isPresented: $shown, arrowEdge: .bottom) { RequestInspector(request: request) }
    }
}

/// A ``DiagramRequest`` as the engine receives it.
struct RequestInspector: View {
    let request: DiagramRequest

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Request").font(.headline)
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 6) {
                GridRow { Text("Language").foregroundStyle(.secondary); Text(request.language.id).monospaced() }
                GridRow { Text("Appearance").foregroundStyle(.secondary); Text(request.appearance == .dark ? "dark" : "light") }
                GridRow {
                    Text("Chart size").foregroundStyle(.secondary)
                    Text(request.chartSize.map { "\(Int($0.width)) × \(Int($0.height)) pt" } ?? "the engine's")
                }
                GridRow {
                    Text("Style").foregroundStyle(.secondary)
                    if let style = request.style {
                        HStack(spacing: 6) {
                            Text(style.fontFamily ?? "no font")
                            PaletteStrip(colors: style.palette.map(Color.init(diagram:)), height: 12)
                                .frame(width: 90)
                        }
                    } else {
                        Text("none")
                    }
                }
            }
            .font(.callout)
            Text("Source as sent · \(request.source.count) characters")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            ScrollView([.vertical, .horizontal]) {
                Text(request.source)
                    .font(.system(.callout, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
            }
            .background(.quaternary.opacity(0.35), in: .rect(cornerRadius: 10))
            Button("Copy Source", systemImage: "doc.on.doc") { Export.copySource(request.source) }
        }
        .padding(16)
        .popoverSize(width: 520, height: 460)
    }
}
