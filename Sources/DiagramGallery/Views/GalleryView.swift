import SwiftUI

/// The whole gallery in three columns: the engines and the playground in
/// the sidebar, an engine's examples in sections, and the selected
/// diagram drawn live in the detail.
public struct GalleryView: View {
    @State private var model = GalleryModel()

    public init() {}

    public var body: some View {
        NavigationSplitView {
            Sidebar(model: model)
                .navigationSplitViewColumnWidth(min: 200, ideal: 230, max: 300)
        } content: {
            ContentColumn(model: model)
                .navigationSplitViewColumnWidth(min: 260, ideal: 320, max: 420)
        } detail: {
            DetailColumn(model: model)
        }
        .searchable(text: $model.search, placement: .sidebar, prompt: "Search examples")
        .focusedSceneValue(\.galleryModel, model)
        .task { await DiagramRenderer.prewarm() }
    }
}

private struct Sidebar: View {
    @Bindable var model: GalleryModel

    var body: some View {
        List(selection: $model.selection) {
            Section {
                Label("Home", systemImage: "sparkles")
                    .tag(SidebarItem.home)
                Label("Playground", systemImage: "pencil.and.scribble")
                    .tag(SidebarItem.playground)
            }
            Section("Engines") {
                ForEach(model.engines) { engine in
                    Label {
                        Text(engine.title)
                    } icon: {
                        Image(systemName: engine.symbol)
                            .foregroundStyle(engine.tint)
                    }
                    .badge(model.catalogue.examples(of: engine).count)
                    .tag(SidebarItem.engine(engine))
                }
            }
            let missing = DiagramEngine.allCases.filter { !$0.isAvailable }
            if !missing.isEmpty {
                Section("Coming soon") {
                    ForEach(missing) { engine in
                        Label(engine.title, systemImage: engine.symbol)
                            .foregroundStyle(.tertiary)
                            .help("\(engine.package) joins the gallery with its first release.")
                            .selectionDisabled()
                    }
                }
            }
        }
        .navigationTitle("Diagrams")
    }
}

/// The middle column: search results, an engine's examples, or the way
/// into the playground.
private struct ContentColumn: View {
    @Bindable var model: GalleryModel

    var body: some View {
        if !model.search.trimmingCharacters(in: .whitespaces).isEmpty {
            let results = model.searchResults
            List {
                ForEach(results) { example in
                    Button { model.show(example) } label: { ExampleRow(model: model, example: example, showsEngine: true) }
                        .buttonStyle(.plain)
                }
            }
            .overlay {
                if results.isEmpty { ContentUnavailableView.search(text: model.search) }
            }
            .navigationTitle("Search")
            .navigationSubtitle("\(results.count) examples")
        } else {
            switch model.selection {
            case .engine(let engine):
                ExampleList(model: model, engine: engine)
            case .playground:
                PlaygroundSidebar(model: model)
            case .home, nil:
                EngineOverview(model: model)
            }
        }
    }
}

private struct DetailColumn: View {
    @Bindable var model: GalleryModel

    var body: some View {
        switch model.selection {
        case .engine(let engine):
            if let id = model.selectedExample[engine], let example = model.catalogue.example(id: id) {
                ExampleDetail(model: model, example: example)
                    .id(example.id)
            } else {
                ContentUnavailableView("Choose an example", systemImage: engine.symbol,
                                       description: Text(engine.tagline))
            }
        case .playground:
            PlaygroundView(model: model)
        case .home, nil:
            HomeView(model: model)
        }
    }
}

/// An engine's examples under their section headings.
struct ExampleList: View {
    @Bindable var model: GalleryModel
    let engine: DiagramEngine

    var body: some View {
        List(selection: Binding(get: { model.selectedExample[engine] }, set: { model.selectedExample[engine] = $0 })) {
            ForEach(model.catalogue.sections(of: engine)) { section in
                Section {
                    ForEach(section.examples) { example in
                        ExampleRow(model: model, example: example, showsEngine: false)
                            .tag(example.id)
                    }
                } header: {
                    Label(section.title, systemImage: section.symbol)
                }
            }
        }
        .navigationTitle(engine.title)
        .navigationSubtitle("\(model.catalogue.examples(of: engine).count) examples")
        .overlay {
            if model.catalogue.examples(of: engine).isEmpty {
                ContentUnavailableView("No examples", systemImage: engine.symbol, description: Text(engine.tagline))
            }
        }
    }
}

/// One example in a list: a live thumbnail, its title and what it shows.
struct ExampleRow: View {
    let model: GalleryModel
    let example: GalleryExample
    let showsEngine: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 12) {
            let dark = example.engine.drawsDark && colorScheme == .dark
            DrawingView(key: DrawingKey(engine: example.engine, source: model.source(of: example), dark: dark),
                        store: model.store) { drawing in
                PDFThumbnail(pdf: drawing.pdf)
                    .padding(example.engine.drawsDark ? 0 : 3)
                    .background(example.engine.drawsDark ? Color.clear : .white, in: .rect(cornerRadius: 6))
            }
            .frame(width: 72, height: 54)
            .background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 3) {
                if showsEngine {
                    Text(example.engine.title.uppercased())
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(example.engine.tint)
                }
                Text(example.title)
                    .font(.headline)
                    .lineLimit(2)
                Text(example.summary)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 4)
        .contentShape(.rect)
    }
}

/// The middle column on the home page: every engine with what it draws.
private struct EngineOverview: View {
    @Bindable var model: GalleryModel

    var body: some View {
        List {
            ForEach(model.engines) { engine in
                Button {
                    model.selection = .engine(engine)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: engine.symbol)
                            .font(.title2)
                            .foregroundStyle(engine.tint)
                            .frame(width: 34)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(engine.title).font(.headline)
                            Text(engine.tagline).font(.callout).foregroundStyle(.secondary).lineLimit(2)
                        }
                    }
                    .padding(.vertical, 4)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .navigationTitle("Engines")
    }
}

extension FocusedValues {
    /// The model of the gallery window in front.
    @Entry var galleryModel: GalleryModel?
}
