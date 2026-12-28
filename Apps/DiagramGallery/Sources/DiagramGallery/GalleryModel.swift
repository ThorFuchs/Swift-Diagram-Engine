import SwiftUI
import Observation
import Diagrams

/// What the sidebar selects.
public enum SidebarItem: Hashable, Sendable {
    case home
    /// Every diagram type as a drawing, to search and filter.
    case catalogue
    /// Which diagram suits a question, from Apple's foundation models.
    case advisor
    case playground
    /// Your own data: the catalogue picks the views it fits.
    case dataset
    /// The design-token themes, drawn by every engine.
    case styles
    /// What every engine can do, and what the runtime is doing.
    case engineRoom
    case engine(GalleryEngine)
    /// A model of the classification, such as values by key, with all its types.
    case model(String)
    /// Something people want to show, such as a share, with the types that answer it.
    case question(String)
    /// A family, `model/family`, with its types and their examples.
    case family(String)

    /// Whether the middle column holds only the controls of the page in the detail column. The others lead
    /// from a list, or from the question to the advisor, to what the detail column shows.
    var isPage: Bool {
        switch self {
        case .home, .catalogue, .playground, .dataset, .styles, .engineRoom: true
        case .advisor, .engine, .model, .question, .family: false
        }
    }
}

/// What lies on the sidebar where only one column fits, as on an iPhone.
enum Step: Hashable, Sendable {
    /// The page, or the list of examples or types.
    case middle
    /// The example, type or answer chosen there.
    case detail
}

/// The two ways into the examples, chosen at the top of the sidebar.
public enum Entrance: String, CaseIterable, Identifiable, Hashable, Sendable {
    case engines, types

    public var id: Self { self }

    var title: String {
        switch self {
        case .engines: "Engines"
        case .types: "Diagram Types"
        }
    }
}

/// What the middle column selects below a model, question or family.
enum TypeSelection: Hashable, Sendable {
    /// A diagram type, by its `model/family/profile`.
    case type(String)
    /// An example, by its id.
    case example(String)
}

/// One diagram to draw.
struct DrawingKey: Hashable, Sendable {
    let engine: GalleryEngine
    let source: String
    let dark: Bool
    var hints: RenderHints = .none
    /// The chosen theme, for engines it reaches.
    var look: DocumentLook?
    /// The page colour under a styled drawing: the theme's background.
    var styledPage: DiagramColor?

    /// The key for an example: drawn for dark mode only where the engine
    /// and the example both read well on dark. Under a theme, every engine
    /// the theme reaches takes on the theme and its appearance.
    init(example: GalleryExample, source: String, darkAppearance: Bool, look: DocumentLook? = nil) {
        engine = example.engine
        self.source = source
        hints = example.hints
        if let look, example.engine.takesThemes {
            dark = look.isDark && example.engine.drawsDark
            self.look = look
            styledPage = example.engine.themeReach == .appearance ? nil
                : look.style.background ?? DiagramColor(red: 255, green: 255, blue: 255)
        } else {
            dark = darkAppearance && example.engine.drawsDark && example.darkSafe
        }
    }

    init(engine: GalleryEngine, source: String, darkAppearance: Bool, look: DocumentLook? = nil) {
        self.engine = engine
        self.source = source
        if let look, engine.takesThemes {
            dark = look.isDark && engine.drawsDark
            self.look = look
            styledPage = engine.themeReach == .appearance ? nil
                : look.style.background ?? DiagramColor(red: 255, green: 255, blue: 255)
        } else {
            dark = darkAppearance && engine.drawsDark
        }
    }

    /// Whether the drawing needs a page under it: always under a theme and
    /// for engines that only draw on white, and in dark mode for a light
    /// drawing.
    func paper(darkAppearance: Bool) -> Bool {
        styledPage != nil || !engine.drawsDark || (darkAppearance && !dark)
    }

    /// The colour of that page: the theme's background, or white.
    var paperColor: Color { styledPage.map(Color.init(diagram:)) ?? .white }
}

enum DrawingState: Sendable {
    case drawn(Drawing)
    case failed(DrawingFailure)
}

/// The drawings the views show, by request, so scrolling and switching stay
/// fluid. Drawing goes through ``GalleryRenderer/runtime``, which shares work
/// for equal requests; a view always reads the state of its own key, so a
/// result for an older source is never shown for a newer one. The store keeps
/// at most a few hundred drawings and forgets the oldest first.
@MainActor @Observable final class DrawingStore {
    private(set) var states: [DrawingKey: DrawingState] = [:]
    @ObservationIgnored private var order: [DrawingKey] = []
    @ObservationIgnored private var inFlight: Set<DrawingKey> = []
    @ObservationIgnored private let capacity = 400

    func state(_ key: DrawingKey) -> DrawingState? { states[key] }

    func load(_ key: DrawingKey) async {
        // The view that is drawing the key may go away and store nothing, so wait for its end and look again.
        while inFlight.contains(key) {
            do { try await Task.sleep(for: .milliseconds(50)) } catch { return }
        }
        guard states[key] == nil else { return }
        inFlight.insert(key)
        defer { inFlight.remove(key) }
        let state: DrawingState
        do {
            state = .drawn(try await GalleryRenderer.draw(key.engine, source: key.source, dark: key.dark, hints: key.hints, look: key.look))
        } catch {
            state = .failed(error)
        }
        // A cancelled load stores nothing: the next view that needs the key draws it again.
        guard !Task.isCancelled else { return }
        states[key] = state
        order.append(key)
        if order.count > capacity {
            states[order.removeFirst()] = nil
        }
    }
}

/// The gallery's state: what is selected, the sources edited in the
/// running app, and the playground.
@MainActor @Observable public final class GalleryModel {
    let catalogue: Catalogue
    let store = DrawingStore()
    /// The engine's catalogue: its types, documents, recipes and themes.
    let projections: ProjectionShowcase
    /// The examples by diagram type.
    let types: DiagramTypes
    /// One dataset with its context, drawn in two views.
    let workbench = DatasetWorkbench()
    /// The catalogue's drawings of the types.
    let typeDrawings = TypeDrawings()
    /// The question to the advisor and its answers.
    let advisor = AdvisorDesk()
    /// The cards of the types; nil until ``loadKnowledge()`` has read them.
    private(set) var knowledge: CatalogueKnowledge?
    /// Which types the catalogue page shows.
    var filter = CatalogueFilter()
    /// Whether a type's page shows its card.
    var showsCards = true {
        didSet { defaults?.set(showsCards, forKey: Self.cardsKey) }
    }
    /// Where the look and the cards switch are kept between launches; nil keeps nothing.
    @ObservationIgnored private let defaults: UserDefaults?
    private static let cardsKey = "showsCards"
    private static let themeKey = "theme"
    private static let classicKey = "classicLook"

    var selection: SidebarItem? = .home {
        didSet {
            showsControls = false
            path = [.middle]
            switch selection {
            case .engine: entrance = .engines
            case .model(let id): entrance = .types; expandedModels.insert(id)
            case .question: entrance = .types
            case .family(let id): entrance = .types; expandedModels.insert(String(id.prefix { $0 != "/" }))
            default: break
            }
        }
    }
    /// The way from the sidebar to what is in front, where only one column fits.
    var path: [Step] = [.middle]
    /// Whether a sheet shows the controls of the page, where only one column fits.
    var showsControls = false
    /// Whether the Open dialog is up, and for what.
    var opensFile = false
    private(set) var fileKind = FileKind.diagram
    @ObservationIgnored private var opensFileNext = false
    /// Which list the sidebar shows. Use ``enter(_:)`` to switch.
    private(set) var entrance: Entrance = .engines
    /// The models whose families the sidebar shows.
    var expandedModels: Set<String> = []
    /// The type or example shown in the detail column, per model, question and family.
    private var selectedType: [SidebarItem: TypeSelection] = [:]
    /// The example shown in the detail column, per engine.
    var selectedExample: [GalleryEngine: GalleryExample.ID] = [:]
    var search = ""
    /// Shows only the examples of one tier.
    var tierFilter: ExampleTier?
    /// Edited sources, by example id. Edits live only in the running app.
    var edits: [String: String] = [:]

    /// The design-token theme every engine that applies document styles
    /// draws with, or nil for each engine's own look.
    var theme: String? {
        didSet { defaults?.set(theme, forKey: Self.themeKey) }
    }

    /// Whether themes draw with square corners and flat colours instead of the rounded look.
    var isClassic: Bool {
        get { projections.isClassic }
        set {
            projections.isClassic = newValue
            defaults?.set(newValue, forKey: Self.classicKey)
        }
    }

    var playgroundEngine: GalleryEngine = .mermaid
    var playgroundSources: [GalleryEngine: String] = [:]
    /// The file the playground source came from, for Save.
    var playgroundFile: URL?

    /// - Parameter defaults: where the look is read from and kept.
    public init(defaults: UserDefaults? = nil) {
        self.defaults = defaults
        catalogue = Catalogue.load()
        projections = ProjectionShowcase()
        types = DiagramTypes(catalog: projections.catalog, examples: catalogue.allExamples)
        for engine in GalleryEngine.available {
            selectedExample[engine] = catalogue.examples(of: engine).first?.id
        }
        guard let defaults else { return }
        showsCards = defaults.object(forKey: Self.cardsKey) as? Bool ?? true
        projections.isClassic = defaults.bool(forKey: Self.classicKey)
        // A theme that an earlier version offered may be gone.
        theme = defaults.string(forKey: Self.themeKey).flatMap { projections.themes.contains($0) ? $0 : nil }
    }

    /// Reads the cards once.
    func loadKnowledge() async {
        guard knowledge == nil else { return }
        knowledge = try? await CatalogueKnowledge.load()
    }

    var engines: [GalleryEngine] { GalleryEngine.available }

    /// The chosen theme, resolved, or nil for each engine's own look.
    var look: DocumentLook? { theme.flatMap { projections.look($0) } }

    /// The theme of the diagram documents, which always have one.
    var documentTheme: String { theme ?? projections.themes.first ?? "editorial" }

    /// The key for an example as the gallery shows it now.
    func key(for example: GalleryExample, source: String? = nil, darkAppearance: Bool) -> DrawingKey {
        DrawingKey(example: example, source: source ?? self.source(of: example), darkAppearance: darkAppearance, look: look)
    }

    /// An example picked at random from the showcase tier.
    func surprise() -> GalleryExample? {
        let showcases = catalogue.allExamples.filter { $0.tier == .showcase }
        return (showcases.isEmpty ? catalogue.allExamples : showcases).randomElement()
    }

    func source(of example: GalleryExample) -> String { edits[example.id] ?? example.source }

    func setSource(_ source: String, of example: GalleryExample) {
        edits[example.id] = source == example.source ? nil : source
    }

    var playgroundSource: String {
        get { playgroundSources[playgroundEngine] ?? playgroundEngine.starter }
        set { playgroundSources[playgroundEngine] = newValue }
    }

    func openInPlayground(_ source: String, engine: GalleryEngine, file: URL? = nil) {
        playgroundEngine = engine
        playgroundSources[engine] = source
        playgroundFile = file
        search = ""
        selection = .playground
    }

    /// Shows the Open dialog; ``FileOpening`` reads the file.
    func chooseFile(_ kind: FileKind) {
        fileKind = kind
        // Over a sheet the dialog would not open, so it follows the sheet.
        if showsControls {
            opensFileNext = true
            showsControls = false
        } else {
            opensFile = true
        }
    }

    /// The controls are gone; now the Open dialog has room.
    func controlsClosed() {
        if opensFileNext { opensFile = true }
        opensFileNext = false
    }

    /// Goes from the controls or a list to what they lead to, where only one column fits.
    func leaveControls() {
        showsControls = false
        if selection?.isPage == false { path = [.middle, .detail] }
    }

    /// Opens a file in the playground, choosing the engine by its name and,
    /// for JSON, by its content.
    func open(_ url: URL) throws {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        let source = try String(contentsOf: url, encoding: .utf8)
        guard let engine = GalleryEngine.detect(fileName: url.lastPathComponent, source: source) else {
            throw DrawingFailure("No engine of this gallery reads “\(url.lastPathComponent)”.")
        }
        openInPlayground(source, engine: engine, file: url)
    }

    var isSearching: Bool { !search.trimmingCharacters(in: .whitespaces).isEmpty }

    /// Examples whose title, summary or source contains the search text.
    var searchResults: [GalleryExample] {
        let needle = search.trimmingCharacters(in: .whitespaces)
        guard !needle.isEmpty else { return [] }
        return catalogue.allExamples.filter {
            $0.title.localizedCaseInsensitiveContains(needle)
                || $0.summary.localizedCaseInsensitiveContains(needle)
                || $0.source.localizedCaseInsensitiveContains(needle)
                || $0.engine.title.localizedCaseInsensitiveContains(needle)
        }
    }

    /// Diagram types whose name, common name, purpose, key or card contains the search text.
    var typeResults: [DiagramTypes.Kind] {
        let needle = search.trimmingCharacters(in: .whitespaces)
        return needle.isEmpty ? [] : types.search(needle, knowledge: knowledge)
    }

    func show(_ example: GalleryExample) {
        search = ""
        selection = .engine(example.engine)
        selectedExample[example.engine] = example.id
        path = [.middle, .detail]
    }

    // MARK: Diagram types

    /// The diagram type an example shows, if it shows one.
    func type(of example: GalleryExample) -> DiagramTypes.Kind? {
        types.typeOfExample[example.id].flatMap(types.type)
    }

    func show(_ type: DiagramTypes.Kind) {
        search = ""
        let family = SidebarItem.family("\(type.selector.model)/\(type.selector.family)")
        selectedType[family] = .type(type.id)
        selection = family
        path = [.middle, .detail]
    }

    /// Opens a type from a tile or a card: in place on the catalogue and advisor pages, otherwise under its family.
    func open(_ type: DiagramTypes.Kind) {
        if let page = selection, page == .catalogue || page == .advisor {
            selectedType[page] = .type(type.id)
        } else {
            show(type)
        }
    }

    /// The type opened on the catalogue or advisor page.
    func openedType(in item: SidebarItem) -> DiagramTypes.Kind? {
        guard case .type(let id)? = selectedType[item] else { return nil }
        return types.type(id)
    }

    /// The catalogue page as filtered and searched.
    var catalogueModels: [DiagramTypes.Model] {
        types.models(matching: filter, search: search.trimmingCharacters(in: .whitespaces), knowledge: knowledge)
    }

    /// The families below a sidebar item.
    func families(of item: SidebarItem) -> [DiagramTypes.Family] {
        switch item {
        case .model(let id): types.model(id)?.families ?? []
        case .question(let id): types.question(id)?.families ?? []
        case .family(let id): types.family(id).map { [$0] } ?? []
        default: []
        }
    }

    /// What is shown below a model, question or family: the person's choice, or its first type.
    func typeSelection(in item: SidebarItem) -> TypeSelection? {
        selectedType[item] ?? families(of: item).first?.types.first.map { .type($0.id) }
    }

    func select(_ choice: TypeSelection?, in item: SidebarItem) { selectedType[item] = choice }

    /// Switches the sidebar's list and stays with what is shown: an example
    /// is found under its type, a type under the engine that draws it.
    func enter(_ entrance: Entrance) {
        guard entrance != self.entrance else { return }
        // Only the sidebar's list changes, so a single column stays where it is.
        let path = path
        defer { self.path = path }
        switch (entrance, selection) {
        case (.types, .some(.engine(let engine))):
            if let example = selectedExample[engine].flatMap(catalogue.example(id:)), let type = type(of: example) {
                let family = SidebarItem.family("\(type.selector.model)/\(type.selector.family)")
                selectedType[family] = .example(example.id)
                selection = family
            } else {
                selection = types.models.first.map { .model($0.id) }
            }
        case (.engines, .some(.model)), (.engines, .some(.question)), (.engines, .some(.family)):
            let shown = selection.flatMap(typeSelection(in:))
            let example: GalleryExample? = switch shown {
            case .example(let id)?: catalogue.example(id: id)
            case .type(let id)?: types.type(id)?.examples.first
            case nil: nil
            }
            if let example { show(example) } else { selection = .home }
        default: break
        }
        self.entrance = entrance
    }
}
