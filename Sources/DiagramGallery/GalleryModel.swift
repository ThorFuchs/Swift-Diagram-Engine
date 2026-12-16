import Foundation
import Observation

/// What the sidebar selects.
public enum SidebarItem: Hashable, Sendable {
    case home
    case playground
    case engine(DiagramEngine)
}

/// One diagram to draw.
struct DrawingKey: Hashable, Sendable {
    let engine: DiagramEngine
    let source: String
    let dark: Bool
    var hints: RenderHints = .none

    /// The key for an example: drawn for dark mode only where the engine
    /// and the example both read well on dark.
    init(example: GalleryExample, source: String, darkAppearance: Bool) {
        engine = example.engine
        self.source = source
        dark = darkAppearance && example.engine.drawsDark && example.darkSafe
        hints = example.hints
    }

    init(engine: DiagramEngine, source: String, darkAppearance: Bool) {
        self.engine = engine
        self.source = source
        dark = darkAppearance && engine.drawsDark
    }

    /// Whether the drawing needs a white page under it: always for engines
    /// that only draw on white, and in dark mode for a light drawing.
    func paper(darkAppearance: Bool) -> Bool {
        !engine.drawsDark || (darkAppearance && !dark)
    }
}

enum DrawingState: Sendable {
    case drawn(Drawing)
    case failed(DrawingFailure)
}

/// Draws diagrams and keeps them, so scrolling and switching stay fluid.
/// The engines serialise their own work; the store keeps at most a few
/// hundred drawings and forgets the oldest first.
@MainActor @Observable final class DrawingStore {
    private(set) var states: [DrawingKey: DrawingState] = [:]
    @ObservationIgnored private var order: [DrawingKey] = []
    @ObservationIgnored private var inFlight: Set<DrawingKey> = []
    @ObservationIgnored private let capacity = 400

    func state(_ key: DrawingKey) -> DrawingState? { states[key] }

    func load(_ key: DrawingKey) async {
        guard states[key] == nil, !inFlight.contains(key) else { return }
        inFlight.insert(key)
        defer { inFlight.remove(key) }
        let state: DrawingState
        do {
            state = .drawn(try await DiagramRenderer.draw(key.engine, source: key.source, dark: key.dark, hints: key.hints))
        } catch {
            state = .failed(error)
        }
        guard !Task.isCancelled || states[key] == nil else { return }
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

    var selection: SidebarItem? = .home
    /// The example shown in the detail column, per engine.
    var selectedExample: [DiagramEngine: GalleryExample.ID] = [:]
    var search = ""
    /// Shows only the examples of one tier.
    var tierFilter: ExampleTier?
    /// Edited sources, by example id. Edits live only in the running app.
    var edits: [String: String] = [:]

    var playgroundEngine: DiagramEngine = .mermaid
    var playgroundSources: [DiagramEngine: String] = [:]
    /// The file the playground source came from, for Save.
    var playgroundFile: URL?

    public init() {
        catalogue = Catalogue.load()
        for engine in DiagramEngine.available {
            selectedExample[engine] = catalogue.examples(of: engine).first?.id
        }
    }

    var engines: [DiagramEngine] { DiagramEngine.available }

    func source(of example: GalleryExample) -> String { edits[example.id] ?? example.source }

    func setSource(_ source: String, of example: GalleryExample) {
        edits[example.id] = source == example.source ? nil : source
    }

    var playgroundSource: String {
        get { playgroundSources[playgroundEngine] ?? playgroundEngine.starter }
        set { playgroundSources[playgroundEngine] = newValue }
    }

    func openInPlayground(_ source: String, engine: DiagramEngine, file: URL? = nil) {
        playgroundEngine = engine
        playgroundSources[engine] = source
        playgroundFile = file
        search = ""
        selection = .playground
    }

    /// Opens a file in the playground, choosing the engine by its name and,
    /// for JSON, by its content.
    func open(_ url: URL) throws {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        let source = try String(contentsOf: url, encoding: .utf8)
        guard let engine = DiagramEngine.detect(fileName: url.lastPathComponent, source: source) else {
            throw DrawingFailure("No engine of this gallery reads “\(url.lastPathComponent)”.")
        }
        openInPlayground(source, engine: engine, file: url)
    }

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

    func show(_ example: GalleryExample) {
        search = ""
        selection = .engine(example.engine)
        selectedExample[example.engine] = example.id
    }
}
