import SwiftUI

/// The whole gallery in three columns: the engines or the diagram types in
/// the sidebar, their examples in the middle, and the selected diagram drawn
/// live in the detail. Where only one column fits, they lie on one another.
public struct GalleryView: View {
    @State private var model = GalleryModel(defaults: .standard)
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    #endif

    private var showsOneColumn: Bool {
        #if os(iOS)
        sizeClass == .compact
        #else
        false
        #endif
    }

    public init() {}

    public var body: some View {
        Group {
            if showsOneColumn {
                OneColumn(model: model)
            } else {
                NavigationSplitView {
                    Sidebar(model: model)
                        .navigationSplitViewColumnWidth(min: 200, ideal: 230, max: 300)
                } content: {
                    ContentColumn(model: model)
                        .navigationSplitViewColumnWidth(min: 260, ideal: 320, max: 420)
                } detail: {
                    DetailColumn(model: model)
                }
                .searchable(text: $model.search, placement: .sidebar, prompt: "Search types and examples")
            }
        }
        .environment(\.showsOneColumn, showsOneColumn)
        .focusedSceneValue(\.galleryModel, model)
        .modifier(FileOpening(model: model))
        .task { await model.loadKnowledge() }
        .task { await GalleryRenderer.prewarm() }
    }
}

/// The columns on one another, for an iPhone and a narrow window.
///
/// A split view would collapse by itself, but then the page behind a row of the sidebar counts as gone as soon
/// as it is there: its tasks are cancelled, and nothing draws on it.
private struct OneColumn: View {
    @Bindable var model: GalleryModel

    var body: some View {
        NavigationStack(path: $model.path) {
            Group {
                if model.isSearching { SearchResults(model: model) } else { Sidebar(model: model) }
            }
            .searchable(text: $model.search, prompt: "Search types and examples")
            .navigationDestination(for: Step.self) { step in
                switch step {
                case .middle: ContentColumn(model: model)
                case .detail: DetailColumn(model: model)
                }
            }
        }
        // What the catalogue was searched for would hide the sidebar.
        .onChange(of: model.path.isEmpty) { _, isSidebar in
            if isSidebar { model.search = "" }
        }
    }
}

private struct Sidebar: View {
    @Bindable var model: GalleryModel
    @Environment(\.showsOneColumn) private var showsOneColumn

    /// A single column goes on to a row at once, so no row stays selected there.
    private var selection: Binding<SidebarItem?> {
        guard showsOneColumn else { return $model.selection }
        return Binding(get: { nil }, set: { if let item = $0 { model.selection = item } })
    }

    var body: some View {
        List(selection: selection) {
            Section {
                Label("Home", systemImage: "sparkles")
                    .tag(SidebarItem.home)
                Label("Catalogue", systemImage: "square.grid.3x3")
                    .badge(model.types.all.count)
                    .help("Every diagram type as a drawing, to search and filter")
                    .tag(SidebarItem.catalogue)
                Label("Advisor", systemImage: "sparkle.magnifyingglass")
                    .help("Say what you want to show and get diagram types recommended")
                    .tag(SidebarItem.advisor)
                Label("Playground", systemImage: "pencil.and.scribble")
                    .tag(SidebarItem.playground)
                Label("Your Data", systemImage: "tablecells")
                    .tag(SidebarItem.dataset)
                Label {
                    Text("Styles")
                } icon: {
                    Image(systemName: model.look == nil ? "paintpalette" : "paintpalette.fill")
                }
                .badge(model.look.map { Text($0.title) })
                .tag(SidebarItem.styles)
                Label("Engine Room", systemImage: "gauge.with.dots.needle.67percent")
                    .tag(SidebarItem.engineRoom)
            }
            switch model.entrance {
            case .engines: engines
            case .types: types
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            Picker("Browse by", selection: Binding(get: { model.entrance }, set: { entrance in
                withAnimation(.smooth) { model.enter(entrance) }
            })) {
                ForEach(Entrance.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .help("Browse the examples by the engine that draws them or by what they show")
        }
        .navigationTitle("Diagrams")
    }

    @ViewBuilder private var engines: some View {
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
        let missing = GalleryEngine.allCases.filter { !$0.isAvailable }
        if !missing.isEmpty {
            Section("Not on this platform") {
                ForEach(missing) { engine in
                    Label(engine.title, systemImage: engine.symbol)
                        .foregroundStyle(.tertiary)
                        .help(unavailability(engine))
                        .selectionDisabled()
                }
            }
        }
    }

    /// The questions, then the models, each opening to its families.
    @ViewBuilder private var types: some View {
        Section("What to Show") {
            ForEach(model.types.questions) { question in
                Label(question.name, systemImage: question.symbol)
                    .badge(question.types.count)
                    .help(question.asks)
                    .tag(SidebarItem.question(question.id))
            }
        }
        Section("Diagram Types") {
            ForEach(model.types.models) { entry in
                DisclosureGroup(isExpanded: expansion(of: entry.id)) {
                    ForEach(entry.families) { family in
                        Text(family.name)
                            .badge(family.types.count)
                            .help(family.purpose)
                            .tag(SidebarItem.family(family.id))
                    }
                } label: {
                    Label(entry.name, systemImage: entry.symbol)
                        .help(entry.purpose)
                        .tag(SidebarItem.model(entry.id))
                }
            }
        }
    }

    private func expansion(of id: String) -> Binding<Bool> {
        Binding(get: { model.expandedModels.contains(id) }, set: { expanded in
            if expanded { model.expandedModels.insert(id) } else { model.expandedModels.remove(id) }
        })
    }

    /// Why the engine's runtime doesn't draw an engine here.
    private func unavailability(_ engine: GalleryEngine) -> String {
        switch GalleryRenderer.runtime.availability(of: engine.diagramLanguage) {
        case .available: "\(engine.package) draws it."
        case .unavailable(let reason): "\(engine.package): \(reason)."
        }
    }
}

/// What the search finds: types first, then examples.
private struct SearchResults: View {
    let model: GalleryModel

    var body: some View {
        let results = model.searchResults
        let types = model.typeResults
        List {
            if !types.isEmpty {
                Section("Diagram Types") {
                    ForEach(types) { type in
                        Button { model.show(type) } label: {
                            TypeRow(model: model, type: type,
                                    foundAs: type.commonName(matching: model.search.trimmingCharacters(in: .whitespaces)))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            if !results.isEmpty {
                Section("Examples") {
                    ForEach(results) { example in
                        Button { model.show(example) } label: { ExampleRow(model: model, example: example, showsEngine: true) }
                            .buttonStyle(.plain)
                    }
                }
            }
        }
        .overlay {
            if results.isEmpty, types.isEmpty { ContentUnavailableView.search(text: model.search) }
        }
        .navigationTitle("Search")
        .navigationSubtitle("\(types.count) types, \(results.count) examples")
    }
}

/// The middle column: search results, an engine's examples, or the way
/// into the playground. In a single column a page stands here itself, with its controls in a sheet.
private struct ContentColumn: View {
    @Bindable var model: GalleryModel
    @Environment(\.showsOneColumn) private var showsOneColumn

    var body: some View {
        if showsOneColumn, let page = model.selection, page.isPage {
            DetailColumn(model: model)
                .toolbar {
                    // Home has the engines on the page, and a type opened in the catalogue has no filters.
                    if page != .home, model.openedType(in: page) == nil {
                        ToolbarItem(placement: .primaryAction) {
                            Button("Controls", systemImage: page == .catalogue ? "line.3.horizontal.decrease" : "slider.horizontal.3") {
                                model.showsControls = true
                            }
                        }
                    }
                }
                .sheet(isPresented: $model.showsControls, onDismiss: { model.controlsClosed() }) {
                    NavigationStack {
                        column.toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done", systemImage: "checkmark") { model.showsControls = false }
                            }
                        }
                    }
                    .presentationDetents([.medium, .large])
                }
        } else {
            column
        }
    }

    @ViewBuilder private var column: some View {
        // The catalogue page shows what the search finds itself, as drawings.
        if model.isSearching, model.selection != .catalogue {
            SearchResults(model: model)
        } else {
            switch model.selection {
            case .engine(let engine):
                ExampleList(model: model, engine: engine)
            case .catalogue:
                CatalogueFilters(model: model)
            case .advisor:
                AdvisorPanel(model: model, desk: model.advisor)
            case .playground:
                PlaygroundSidebar(model: model)
            case .dataset:
                DatasetCandidateList(model: model)
            case .model(let id):
                TypeList(model: model, item: .model(id), title: model.types.model(id)?.name ?? id, showsExamples: false)
            case .question(let id):
                TypeList(model: model, item: .question(id), title: model.types.question(id)?.asks ?? id, showsExamples: false)
            case .family(let id):
                TypeList(model: model, item: .family(id), title: model.types.family(id)?.name ?? id, showsExamples: true)
            case .styles:
                StyleList(model: model)
            case .engineRoom:
                RuntimePanel(model: model)
            case .home, nil:
                switch model.entrance {
                case .engines: EngineOverview(model: model)
                case .types: ModelOverview(model: model)
                }
            }
        }
    }
}

/// What the selection of the sidebar shows, large.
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
        case .catalogue:
            if let type = model.openedType(in: .catalogue) {
                OpenedType(model: model, item: .catalogue, type: type, back: "Catalogue")
            } else {
                CatalogueWall(model: model)
            }
        case .advisor:
            if let type = model.openedType(in: .advisor) {
                OpenedType(model: model, item: .advisor, type: type, back: "Advisor")
            } else {
                AdvisorDetail(model: model, desk: model.advisor)
            }
        case .playground:
            PlaygroundView(model: model)
        case .dataset:
            DatasetDetail(model: model)
        case .model(let id):
            typeDetail(in: .model(id))
        case .question(let id):
            typeDetail(in: .question(id))
        case .family(let id):
            typeDetail(in: .family(id))
        case .styles:
            StyleDetail(model: model)
        case .engineRoom:
            EngineRoomDetail(model: model)
        case .home, nil:
            HomeView(model: model)
        }
    }

    @ViewBuilder private func typeDetail(in item: SidebarItem) -> some View {
        switch model.typeSelection(in: item) {
        case .type(let id)?:
            if let type = model.types.type(id) {
                TypeDetail(model: model, type: type)
                    .id(type.id)
            }
        case .example(let id)?:
            if let example = model.catalogue.example(id: id) {
                ExampleDetail(model: model, example: example)
                    .id(example.id)
            }
        case nil:
            ContentUnavailableView("Choose a diagram type", systemImage: "square.stack.3d.up")
        }
    }
}

/// An engine's examples under their diagram types, each with its simple,
/// advanced and showcase example and then its variations; the toolbar
/// narrows them to one tier.
struct ExampleList: View {
    @Bindable var model: GalleryModel
    let engine: GalleryEngine
    @Environment(\.showsOneColumn) private var showsOneColumn

    private var sections: [GallerySection] {
        model.catalogue.sections(of: engine).compactMap { section in
            guard let tier = model.tierFilter else { return section }
            let examples = section.examples.filter { $0.tier == tier }
            return examples.isEmpty ? nil : GallerySection(engine: engine, title: section.title, symbol: section.symbol,
                                                           summary: section.summary, examples: examples)
        }
    }

    var body: some View {
        let sections = sections
        let count = sections.reduce(0) { $0 + $1.examples.count }
        List(selection: model.rowSelection(inOneColumn: showsOneColumn, get: { model.selectedExample[engine] },
                                           set: { model.selectedExample[engine] = $0 })) {
            ForEach(sections) { section in
                Section {
                    ForEach(section.examples) { example in
                        ExampleRow(model: model, example: example, showsEngine: false)
                            .tag(example.id)
                    }
                } header: {
                    Label(section.title, systemImage: section.symbol)
                        .help(section.summary ?? section.title)
                }
            }
        }
        .navigationTitle(engine.title)
        .navigationSubtitle("\(count) examples in \(sections.count) types")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                EngineInfoButton(engine: engine)
            }
            ToolbarItem(placement: .primaryAction) {
                Picker("Tier", selection: $model.tierFilter.animation(.smooth)) {
                    Text("All tiers").tag(ExampleTier?.none)
                    ForEach(ExampleTier.allCases) { tier in
                        Label(tier.title, systemImage: tier.symbol).tag(ExampleTier?.some(tier))
                    }
                }
                .pickerStyle(.menu)
                .help("Show every example, or only the simple, advanced or showcase ones")
            }
        }
        .overlay {
            if count == 0 {
                ContentUnavailableView("No examples", systemImage: engine.symbol, description: Text(engine.tagline))
            }
        }
    }
}

/// The engine's capabilities in a popover: versions, platforms, outputs and limitations.
private struct EngineInfoButton: View {
    let engine: GalleryEngine
    @State private var shown = false

    var body: some View {
        Button("About \(engine.title)", systemImage: "info.circle") { shown.toggle() }
            .help("What \(engine.package) can do")
            .popover(isPresented: $shown, arrowEdge: .bottom) {
                if let capability = GalleryRenderer.runtime.capabilities.first(where: { $0.language == engine.diagramLanguage }) {
                    CapabilityCard(capability: capability)
                        .padding(8)
                        .popoverSize(width: 416)
                } else {
                    Text(engine.tagline).padding()
                }
            }
    }
}

/// A small capsule naming an example's tier.
struct TierBadge: View {
    let tier: ExampleTier

    var body: some View {
        Label(tier.title, systemImage: tier.symbol)
            .font(.caption2.weight(.semibold))
            .labelStyle(.titleAndIcon)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .foregroundStyle(tint)
            .background(tint.opacity(0.14), in: .capsule)
    }

    private var tint: Color {
        switch tier {
        case .simple: .teal
        case .advanced: .indigo
        case .showcase: .orange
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
            let key = model.key(for: example, darkAppearance: colorScheme == .dark)
            let paper = key.paper(darkAppearance: colorScheme == .dark)
            DrawingView(key: key, store: model.store) { drawing in
                PDFThumbnail(pdf: drawing.pdf)
                    .padding(paper ? 3 : 0)
                    .background(paper ? key.paperColor : .clear, in: .rect(cornerRadius: 6))
            }
            .frame(width: 72, height: 54)
            .background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    if showsEngine {
                        Text(example.engine.title.uppercased())
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(example.engine.tint)
                    }
                    if let tier = example.tier { TierBadge(tier: tier) }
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
