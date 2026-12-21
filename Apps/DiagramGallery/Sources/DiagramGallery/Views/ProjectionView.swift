import SwiftUI
import Foundation
import Diagrams
import DiagramCatalog
import DiagramProjection
import SwiftHighlightEditor

/// The engine's catalogue as a showcase: one specimen, one payload and one
/// theme, projected by Swift-Diagram-Engine onto every engine that has a
/// recipe for it and drawn side by side.
@MainActor @Observable final class ProjectionShowcase {
    /// One specimen that at least one engine has a recipe for.
    struct Entry: Identifiable, Hashable {
        var id: String { specimen }
        let specimen: String
        let name: String
        let selector: ProfileSelector
        let purpose: String
        /// Catalogue engine IDs with a recipe, such as `vega-lite`.
        let engines: [String]
        /// The specimen's example payload, as editable JSON.
        let data: String
    }

    let projector: Result<Projector, ProjectionFailure>
    let entries: [Entry]
    /// The theme contexts the design tokens offer, such as `editorial` and `midnight`.
    let themes: [String]
    /// Every theme resolved into a document style, in the order of ``themes``.
    let looks: [DocumentLook]
    /// The catalogue's engine IDs and the gallery engines that draw them.
    let catalogueEngines: [String: GalleryEngine]
    var selection: Entry.ID?
    var theme: String
    /// Edited payloads, by specimen.
    var edits: [String: String] = [:]

    init() {
        do {
            let projector = try Projector.bundled()
            self.projector = .success(projector)
            let specimens = Set(projector.recipes.recipes.map(\.specimen))
            entries = specimens.sorted().compactMap { id in
                guard let specimen = projector.catalog.specimen(id) else { return nil }
                return Entry(specimen: id, name: specimen.name, selector: specimen.selector,
                             purpose: specimen.semantics.purpose,
                             engines: projector.recipes.engines(for: id).sorted(),
                             data: Self.pretty(specimen.example.data))
            }
            themes = projector.resolver.modifiers["theme"] ?? []
            looks = themes.compactMap { DocumentLook(theme: $0, projector: projector) }
            catalogueEngines = Dictionary(projector.catalog.engines.compactMap { engine in
                engine.language.flatMap(GalleryEngine.init(language:)).map { (engine.id, $0) }
            }, uniquingKeysWith: { first, _ in first })
        } catch {
            projector = .failure(ProjectionFailure(String(describing: error)))
            entries = []
            themes = []
            looks = []
            catalogueEngines = [:]
        }
        selection = entries.first?.id
        theme = themes.first ?? "editorial"
    }

    func entry(_ id: Entry.ID?) -> Entry? { entries.first { $0.id == id } }

    /// A theme, resolved into a document style.
    func look(_ theme: String) -> DocumentLook? { looks.first { $0.theme == theme } }

    /// The gallery engine for a catalogue engine ID, such as `antv-g2`.
    func galleryEngine(_ catalogueID: String) -> GalleryEngine? { catalogueEngines[catalogueID] }

    /// A catalogue engine ID as the gallery names it.
    func title(_ catalogueID: String) -> String { galleryEngine(catalogueID)?.title ?? catalogueID }

    func data(of entry: Entry) -> String { edits[entry.id] ?? entry.data }

    func setData(_ text: String, of entry: Entry) {
        edits[entry.id] = text == entry.data ? nil : text
    }

    /// Projects the entry's payload onto one engine.
    func project(_ entry: Entry, data text: String, engine: String, theme: String) async throws(ProjectionFailure) -> Projection {
        let projector: Projector
        switch self.projector {
        case .success(let value): projector = value
        case .failure(let failure): throw failure
        }
        guard let specimen = projector.catalog.specimen(entry.specimen) else {
            throw ProjectionFailure("The catalogue has no specimen \(entry.specimen).")
        }
        let data: JSONValue
        do {
            data = try JSONValue(json: text)
        } catch {
            throw ProjectionFailure("The payload isn't JSON: \(error.localizedDescription)")
        }
        let input = ProjectionInput(selector: specimen.selector, data: data, context: specimen.example.context,
                                    parameters: specimen.example.parameters, theme: ["theme": theme])
        do {
            return try await projector.project(input, engine: engine)
        } catch let error as ProjectionError {
            throw ProjectionFailure(error)
        } catch {
            throw ProjectionFailure(String(describing: error))
        }
    }

    static func pretty(_ value: JSONValue) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        guard let data = try? encoder.encode(value) else { return "null" }
        return String(decoding: data, as: UTF8.self)
    }
}

/// Why a payload didn't project.
struct ProjectionFailure: Error, Hashable, Sendable {
    let message: String

    init(_ message: String) { self.message = message }

    init(_ error: ProjectionError) {
        switch error {
        case .invalidPayload(let violations):
            message = "The payload doesn't fit the specimen's schema:\n"
                + violations.map { "• " + String(describing: $0) }.joined(separator: "\n")
        case .semanticViolations(let found):
            message = "The data contradicts the profile:\n"
                + found.map { "• \($0.path): \($0.message) \($0.suggestion)" }.joined(separator: "\n")
        case .noRecipe(let specimen, let engine): message = "No \(engine) recipe for \(specimen)."
        case .unknownSelector(let selector): message = "No specimen for \(selector)."
        case .engineHasNoLanguage(let engine): message = "The catalogue engine \(engine) has no diagram language."
        case .missingStyleRole(let role): message = "The theme has no style role \(role)."
        case .missingResource(let resource): message = "Missing resource \(resource)."
        case .template(let detail): message = "The recipe failed: \(detail)"
        }
    }
}

/// The middle column: the specimens the engines can draw from one payload.
struct ProjectionList: View {
    @Bindable var showcase: ProjectionShowcase

    var body: some View {
        List(selection: $showcase.selection) {
            Section {
                ForEach(showcase.entries) { entry in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(entry.name).font(.headline)
                        Text(entry.selector.description)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                        Text(entry.engines.map(showcase.title).joined(separator: " · "))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                    .tag(entry.id)
                }
            } header: {
                Text("Specimens with recipes")
            } footer: {
                Text("A specimen is an engine-independent diagram with a JSON Schema for its data. Liquid recipes project it onto each engine's own source.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .overlay {
            if case .failure(let failure) = showcase.projector {
                ContentUnavailableView("The catalogue didn't load", systemImage: "books.vertical",
                                       description: Text(failure.message))
            } else if showcase.entries.isEmpty {
                ContentUnavailableView("No recipes yet", systemImage: "books.vertical")
            }
        }
        .navigationTitle("Projections")
        .navigationSubtitle("\(showcase.entries.count) specimens")
    }
}

/// One specimen projected onto every engine with a recipe, side by side,
/// with its payload in the editor below: edit the data or switch the theme
/// and every engine follows.
struct ProjectionDetail: View {
    @Bindable var model: GalleryModel
    let entry: ProjectionShowcase.Entry
    @State private var settled: String?

    private var showcase: ProjectionShowcase { model.projections }
    private var data: String { showcase.data(of: entry) }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 380), spacing: 16)], spacing: 16) {
                    ForEach(entry.engines, id: \.self) { engine in
                        ProjectionTile(model: model, entry: entry, engine: engine,
                                       data: settled ?? data, theme: showcase.theme)
                    }
                }
                .padding(16)
            }
            CodeEditor(text: Binding(get: { data }, set: { showcase.setData($0, of: entry) }), language: "json")
                .codeTheme(.xcode)
                .codeBracketClosing()
                .codeBracketMatching()
                .accessibilityLabel("Payload of \(entry.name)")
                .frame(minHeight: 140, idealHeight: 220, maxHeight: 320)
                .clipShape(.rect(cornerRadius: 18))
                .glassEffect(.regular, in: .rect(cornerRadius: 18))
                .padding([.horizontal, .bottom], 16)
        }
        .background { AuroraBackground(tint: .cyan).ignoresSafeArea() }
        .navigationTitle(entry.name)
        .navigationSubtitle(entry.purpose)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if data != entry.data {
                    Button("Reset", systemImage: "arrow.uturn.backward") {
                        withAnimation(.smooth) { showcase.setData(entry.data, of: entry) }
                    }
                    .help("Restore the specimen's example payload")
                }
                Picker("Theme", selection: Binding(get: { showcase.theme }, set: { showcase.theme = $0 })) {
                    ForEach(showcase.themes, id: \.self) { theme in
                        Text(theme.capitalized).tag(theme)
                    }
                }
                .pickerStyle(.segmented)
                .help("The design-token theme every engine draws with")
            }
        }
        .task(id: data) {
            if settled != nil { try? await Task.sleep(for: .milliseconds(300)) }
            guard !Task.isCancelled else { return }
            settled = data
        }
    }
}

/// One engine's drawing of a projected specimen.
private struct ProjectionTile: View {
    let model: GalleryModel
    let entry: ProjectionShowcase.Entry
    let engine: String
    let data: String
    let theme: String
    @State private var state: TileState?
    @State private var showsSource = false

    private enum TileState {
        case drawn(Projection, Drawing)
        case failed(Projection?, DrawingFailure)
    }

    private struct Key: Hashable {
        let specimen: String, engine: String, data: String, theme: String
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                let galleryEngine = projectedEngine
                Label(model.projections.title(engine), systemImage: galleryEngine?.symbol ?? "square.dashed")
                    .font(.headline)
                    .foregroundStyle(galleryEngine?.tint ?? .secondary)
                Spacer()
                if case .drawn(_, let drawing) = state {
                    Text("\(drawing.milliseconds, format: .number.precision(.fractionLength(0))) ms")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                if let projection {
                    Button("Projected Source", systemImage: "chevron.left.forwardslash.chevron.right") {
                        showsSource.toggle()
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .help("Show the source the recipe projected for this engine")
                    .popover(isPresented: $showsSource, arrowEdge: .bottom) {
                        ProjectedSource(projection: projection, title: model.projections.title(engine))
                    }
                }
                if let projection, let galleryEngine {
                    Button("Open in Playground", systemImage: "pencil.and.scribble") {
                        model.openInPlayground(projection.request.source, engine: galleryEngine)
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .help("Edit the projected \(galleryEngine.title) source in the playground")
                }
            }
            Group {
                switch state {
                case .drawn(_, let drawing):
                    PDFThumbnail(pdf: drawing.pdf)
                        .transition(.opacity)
                case .failed(_, let failure):
                    FailureView(failure: failure)
                case nil:
                    ProgressView()
                        .controlSize(.small)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(height: 300)
            .frame(maxWidth: .infinity)
        }
        .padding(14)
        .glassEffect(.regular, in: .rect(cornerRadius: 18))
        .task(id: Key(specimen: entry.id, engine: engine, data: data, theme: theme)) { await draw() }
    }

    private var projection: Projection? {
        switch state {
        case .drawn(let projection, _): projection
        case .failed(let projection, _): projection
        case nil: nil
        }
    }

    private var projectedEngine: GalleryEngine? {
        projection.flatMap { GalleryEngine(language: $0.request.language) }
            ?? model.projections.galleryEngine(engine)
    }

    private func draw() async {
        let projection: Projection
        do {
            projection = try await model.projections.project(entry, data: data, engine: engine, theme: theme)
        } catch {
            guard !Task.isCancelled else { return }
            withAnimation(.smooth(duration: 0.2)) { state = .failed(nil, DrawingFailure(error.message)) }
            return
        }
        let result: TileState
        do {
            result = .drawn(projection, try await GalleryRenderer.draw(projection.request))
        } catch {
            result = .failed(projection, error)
        }
        guard !Task.isCancelled else { return }
        withAnimation(.smooth(duration: 0.2)) { state = result }
    }
}

/// The source a recipe projected, read-only, with what the projection chose.
private struct ProjectedSource: View {
    let projection: Projection
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\(title) source").font(.headline)
            Text("\(projection.specimen) · \(projection.request.language.id) · \(projection.request.source.count) characters")
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
            ScrollView([.vertical, .horizontal]) {
                Text(projection.request.source)
                    .font(.system(.callout, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
            }
            .background(.quaternary.opacity(0.35), in: .rect(cornerRadius: 10))
            Button("Copy Source", systemImage: "doc.on.doc") { Export.copySource(projection.request.source) }
        }
        .padding(16)
        .frame(width: 520, height: 420)
    }
}
