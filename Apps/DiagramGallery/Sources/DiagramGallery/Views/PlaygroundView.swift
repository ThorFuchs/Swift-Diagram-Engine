import SwiftUI
import AppKit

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
                Button("Open File…", systemImage: "folder") { openFile() }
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

    private func openFile() {
        guard let url = Export.chooseFile() else { return }
        do { try model.open(url) } catch { NSAlert(error: error).runModal() }
    }
}

/// Write a diagram in any engine and watch it drawn as you type: the
/// highlighted source on the left, the drawing on the right.
struct PlaygroundView: View {
    @Bindable var model: GalleryModel
    /// The source a moment after the last keystroke, and its engine.
    @State private var settled: (engine: GalleryEngine, source: String)?
    @Environment(\.colorScheme) private var colorScheme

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
        HSplitView {
            SourceEditor(text: $model.playgroundSource, engine: engine, failure: failure)
                .clipShape(.rect(cornerRadius: 18))
                .glassEffect(.regular, in: .rect(cornerRadius: 18))
                .padding(16)
                .frame(minWidth: 280, idealWidth: 460)
                .id(engine)
            LiveCanvas(key: key, store: model.store, paper: key.paper(darkAppearance: colorScheme == .dark), paperColor: key.paperColor)
                .frame(minWidth: 320)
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
            ToolbarItem(placement: .primaryAction) {
                ThemeMenu(model: model, engine: engine)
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
