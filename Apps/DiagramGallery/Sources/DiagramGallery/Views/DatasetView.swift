import SwiftUI
import DiagramAdvisor
import UniformTypeIdentifiers
import Diagrams
import DiagramCatalog
import DiagramProjection
import DiagramRuntime
import SwiftHighlightEditor

/// Starts from data instead of an example: one dataset with its context,
/// the views the engine finds for it, and two of them side by side.
///
/// The gallery keeps no rules of its own. Suitability, missing facts,
/// recipes and local rendering come from `Projector.select`, drawings from
/// `Projector.project` and the gallery's runtime, so the page shows what any
/// host of the engine gets.
@MainActor @Observable final class DatasetWorkbench {
    enum Additivity: String, CaseIterable, Identifiable {
        case unknown, additive, notAdditive
        var id: Self { self }
        var title: String {
            switch self {
            case .unknown: "Not confirmed"
            case .additive: "Values add up"
            case .notAdditive: "Values don't add up"
            }
        }
        var value: Bool? {
            switch self {
            case .unknown: nil
            case .additive: true
            case .notAdditive: false
            }
        }
    }

    /// One view of the dataset: a profile and, optionally, an engine.
    struct ViewChoice: Identifiable, Hashable {
        let id: Int
        var selector: ProfileSelector
        /// The catalogue engine; nil picks the first route this Mac draws.
        var engine: String?
    }

    /// Empty until the person opens data or asks for the sample.
    var dataText = ""
    var contextText = ""
    var additivity: Additivity = .unknown
    /// Where the data came from, shown in the title.
    var origin: String?
    var theme = "editorial"
    var views: [ViewChoice] = [
        ViewChoice(id: 0, selector: ProfileSelector("keyed-measures/bar/grouped-column")!),
        ViewChoice(id: 1, selector: ProfileSelector("keyed-measures/bar/stacked-absolute-column")!),
    ]

    var isEmpty: Bool { dataText.isEmpty && contextText.isEmpty }

    /// The dataset as the engine reads it, or why it can't.
    var dataset: Result<Dataset, DrawingFailure> {
        do {
            return .success(try Dataset(data: dataText, context: contextText.isEmpty ? nil : contextText,
                                        qualifications: DataQualifications(additive: additivity.value)))
        } catch {
            return .failure(DrawingFailure("The data or context isn't JSON: \(error)"))
        }
    }

    /// The engine's answer for the current dataset: every catalogue
    /// specimen with a recipe, best fits first. Starts no renderer.
    func selection(projector: Projector) -> Selection? {
        guard case .success(let dataset) = dataset else { return nil }
        let withRecipes = Set(projector.recipes.recipes.map(\.specimen))
        let selectors = projector.catalog.specimens.filter { withRecipes.contains($0.id) }.map(\.selector)
        return projector.select(dataset, among: selectors, support: RenderSupport(runtime: GalleryRenderer.runtime))
    }

    /// The sample: three cities, two channels, additive counts, rows in a
    /// different order than the context declares. Loaded only on request.
    func loadSample() {
        guard let folder = Bundle.module.url(forResource: "Datasets", withExtension: nil)?
            .appending(path: "sales-by-channel"),
            let data = try? String(contentsOf: folder.appending(path: "data.json"), encoding: .utf8),
            let context = try? String(contentsOf: folder.appending(path: "context.json"), encoding: .utf8) else { return }
        dataText = data
        contextText = context
        additivity = .unknown
        origin = "Sample: sales by channel"
    }

    /// Reads a JSON file of rows; a context file next to it named
    /// `<name>.context.json` or `context.json` comes along.
    func open(_ url: URL) throws {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        dataText = try String(contentsOf: url, encoding: .utf8)
        let folder = url.deletingLastPathComponent()
        let stem = url.deletingPathExtension().lastPathComponent
        let candidates = [folder.appending(path: "\(stem).context.json"), folder.appending(path: "context.json")]
        contextText = candidates.lazy.compactMap { try? String(contentsOf: $0, encoding: .utf8) }.first ?? ""
        additivity = .unknown
        origin = url.lastPathComponent
    }
}

// MARK: - Middle column

/// The views the engine finds for the dataset, grouped by how they fit.
struct DatasetCandidateList: View {
    @Bindable var model: GalleryModel

    var body: some View {
        let workbench = model.workbench
        List {
            if case .success(let projector) = model.projections.projector, let selection = workbench.selection(projector: projector) {
                ForEach(selection.inputFindings, id: \.self) { finding in
                    FindingRow(finding: finding, symbol: "exclamationmark.octagon")
                }
                ForEach([SelectionCandidate.Suitability.suitable, .needsInformation, .unsuitable], id: \.self) { kind in
                    let candidates = selection.candidates.filter { $0.suitability == kind }
                    if !candidates.isEmpty {
                        Section(kind.title) {
                            ForEach(candidates) { candidate in
                                CandidateRow(candidate: candidate)
                            }
                        }
                    }
                }
            }
        }
        .overlay {
            if workbench.isEmpty {
                ContentUnavailableView("No data yet", systemImage: "tablecells",
                                       description: Text("Open a JSON file of rows, or load the sample."))
            } else if case .failure(let failure) = workbench.dataset {
                ContentUnavailableView("Not readable", systemImage: "exclamationmark.triangle",
                                       description: Text(failure.message))
            }
        }
        .navigationTitle("Your Data")
        .navigationSubtitle(workbench.origin ?? "Nothing open")
    }
}

private extension SelectionCandidate.Suitability {
    var title: String {
        switch self {
        case .suitable: "Fits"
        case .needsInformation: "Needs an answer"
        case .unsuitable: "Doesn't fit"
        }
    }

    var symbol: String {
        switch self {
        case .suitable: "checkmark.circle"
        case .needsInformation: "questionmark.circle"
        case .unsuitable: "xmark.circle"
        }
    }
}

private struct CandidateRow: View {
    let candidate: SelectionCandidate

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(candidate.name, systemImage: candidate.suitability.symbol)
                .font(.headline)
            Text(candidate.purpose)
                .font(.callout)
                .foregroundStyle(.secondary)
            Text(candidate.coverage == .checked ? "Every constraint checked" : "Only the schemas checked")
                .font(.caption)
                .foregroundStyle(.secondary)
            ForEach(candidate.violations.prefix(3), id: \.self) { FindingRow(finding: $0, symbol: "xmark.octagon") }
            ForEach(candidate.missing, id: \.self) { FindingRow(finding: $0, symbol: "questionmark.bubble") }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

struct FindingRow: View {
    let finding: SelectionFinding
    let symbol: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(finding.message, systemImage: symbol)
                .font(.caption)
            Text(finding.suggestion)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(finding.path)
                .font(.caption2.monospaced())
                .foregroundStyle(.tertiary)
        }
    }
}

// MARK: - Detail

/// Two views of the dataset side by side, with the data and its context
/// in editors below. Editing either updates both views; a theme switch
/// changes the drawings, never the data.
struct DatasetDetail: View {
    @Bindable var model: GalleryModel
    /// Whether the views lie one below the other. Beside the two other columns of an iPad there is no room for two.
    @State private var isNarrow = false

    private var workbench: DatasetWorkbench { model.workbench }

    var body: some View {
        Group {
            if workbench.isEmpty {
                ContentUnavailableView {
                    Label("Start with your data", systemImage: "tablecells")
                } description: {
                    Text("Rows with a category, a segment and a value, and a context with the unit and the order of categories and segments. The engine tells you which views fit.")
                } actions: {
                    Button("Open Data…", systemImage: "folder") { model.chooseFile(.data) }
                    Button("Load Sample", systemImage: "tray.and.arrow.down") { workbench.loadSample() }
                }
            } else {
                if isNarrow {
                    ScrollView {
                        VStack(spacing: 16) {
                            panels
                            editors.frame(height: 260)
                        }
                        .padding(16)
                    }
                } else {
                    VStack(spacing: 0) {
                        HStack(alignment: .top, spacing: 16) { panels }
                            .padding(16)
                        HStack(spacing: 12) { editors }
                            .frame(minHeight: 160, idealHeight: 220, maxHeight: 320)
                            .padding([.horizontal, .bottom], 16)
                    }
                }
            }
        }
        #if os(iOS)
        .onGeometryChange(for: Bool.self) { $0.size.width < 720 } action: { isNarrow = $0 }
        #endif
        .background { AuroraBackground(tint: .mint).ignoresSafeArea() }
        .navigationTitle(workbench.origin ?? "Your Data")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Open Data…", systemImage: "folder") { model.chooseFile(.data) }
                    .help("Open a JSON file of rows; a context.json next to it comes along")
            }
            ToolbarItemGroup(placement: isNarrow ? .secondaryAction : .primaryAction) {
                Picker("Additivity", selection: Binding(get: { workbench.additivity }, set: { workbench.additivity = $0 })) {
                    ForEach(DatasetWorkbench.Additivity.allCases) { Text($0.title).tag($0) }
                }
                .help("Whether the values of a category add up to a meaningful total; only you can confirm it")
                if case .success(let projector) = model.projections.projector {
                    Picker("Theme", selection: Binding(get: { workbench.theme }, set: { workbench.theme = $0 })) {
                        ForEach(projector.resolver.modifiers["theme"] ?? [], id: \.self) { Text($0.capitalized).tag($0) }
                    }
                    .toolbarPicker(asMenu: isNarrow)
                    .help("The design-token theme both views draw with")
                    ShapePicker(model: model)
                        .toolbarPicker(asMenu: isNarrow)
                }
            }
        }
    }

    private var panels: some View {
        ForEach(workbench.views) { choice in
            DatasetViewPanel(model: model, choice: choice)
        }
    }

    @ViewBuilder private var editors: some View {
        editor("Data", text: Binding(get: { workbench.dataText }, set: { workbench.dataText = $0 }))
        editor("Context", text: Binding(get: { workbench.contextText }, set: { workbench.contextText = $0 }))
    }

    private func editor(_ title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline).padding(.leading, 6)
            CodeEditor(text: text, language: "json")
                .codeTheme(.xcode)
                .codeBracketClosing()
                .codeBracketMatching()
                .accessibilityLabel(title)
                .clipShape(.rect(cornerRadius: 14))
                .glassEffect(.regular, in: .rect(cornerRadius: 14))
        }
    }
}

/// One view: its profile and engine, the drawing, and the outputs this Mac
/// can actually write. A failure keeps the last good drawing, marked as
/// out of date, and never touches the other view.
private struct DatasetViewPanel: View {
    @Bindable var model: GalleryModel
    let choice: DatasetWorkbench.ViewChoice
    @State private var lastGood: (projection: Projection, drawing: Drawing)?
    @State private var failure: DrawingFailure?
    @State private var stale = false

    private var workbench: DatasetWorkbench { model.workbench }

    private struct Key: Hashable {
        let data: String, context: String, additive: Bool?, selector: ProfileSelector, engine: String?, theme: String, isClassic: Bool
    }

    var body: some View {
        let selection: Selection? = if case .success(let projector) = model.projections.projector {
            workbench.selection(projector: projector)
        } else { nil }
        let candidate = selection?.candidate(choice.selector)
        let routes = candidate?.renderableRoutes() ?? []
        let engine = choice.engine.flatMap { id in routes.first { $0.engine == id } } ?? routes.first
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Picker("View", selection: Binding(get: { choice.selector }, set: { setSelector($0) })) {
                    ForEach(selection?.candidates.filter(\.hasRecipe) ?? [], id: \.selector) { candidate in
                        Label(candidate.name, systemImage: candidate.suitability.symbol).tag(candidate.selector)
                    }
                }
                .labelsHidden()
                Picker("Engine", selection: Binding(get: { engine?.engine ?? "" }, set: { setEngine($0) })) {
                    ForEach(routes, id: \.engine) { route in
                        Text(model.projections.title(route.engine)).tag(route.engine)
                    }
                }
                .labelsHidden()
                .disabled(routes.isEmpty)
                .help(choice.engine == nil ? "Chosen automatically: the first route \(Device.this) draws" : "Chosen by you")
            }
            ZStack {
                if let lastGood {
                    PDFThumbnail(pdf: lastGood.drawing.pdf)
                        .opacity(stale ? 0.35 : 1)
                        .accessibilityLabel(stale ? "Out-of-date drawing of \(candidate?.name ?? "the view")" : "Drawing of \(candidate?.name ?? "the view")")
                }
                if stale || lastGood == nil, let failure {
                    VStack(alignment: .leading, spacing: 6) {
                        if lastGood != nil { Label("Out of date", systemImage: "clock.badge.exclamationmark").font(.caption.bold()) }
                        FailureView(failure: failure)
                    }
                } else if lastGood == nil {
                    ProgressView().controlSize(.small)
                }
            }
            .frame(height: 300)
            .frame(maxWidth: .infinity)
            if let candidate {
                if candidate.routes.isEmpty {
                    Text("No recipe for this view yet.").font(.caption).foregroundStyle(.secondary)
                } else if routes.isEmpty, let reason = candidate.routes.first.flatMap(sourceOnlyReason) {
                    Text("Source only on \(Device.this): \(reason)").font(.caption).foregroundStyle(.secondary)
                }
                ForEach(candidate.missing, id: \.self) { FindingRow(finding: $0, symbol: "questionmark.bubble") }
            }
            if let lastGood, !stale {
                HStack {
                    Text("\(lastGood.drawing.size.width, format: .number) × \(lastGood.drawing.size.height, format: .number) pt")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    Spacer()
                    ForEach(ExportFormat.allCases.filter { $0.isAvailable(for: lastGood.drawing) }) { format in
                        if let galleryEngine = GalleryEngine(language: lastGood.projection.request.language) {
                            ExportButton(format: format, drawing: lastGood.drawing, source: lastGood.projection.request.source,
                                         engine: galleryEngine, name: lastGood.projection.specimen)
                                .buttonStyle(.borderless)
                                .help("Save the \(format.title) of this view")
                        }
                    }
                }
            }
        }
        .padding(14)
        .glassEffect(.regular, in: .rect(cornerRadius: 18))
        .task(id: Key(data: workbench.dataText, context: workbench.contextText, additive: workbench.additivity.value,
                      selector: choice.selector, engine: engine?.engine, theme: workbench.theme,
                      isClassic: model.projections.isClassic)) {
            await draw(engine: engine?.engine)
        }
    }

    private func sourceOnlyReason(_ route: SelectionRoute) -> String? {
        if case .sourceOnly(let reason) = route.rendering { return reason }
        return nil
    }

    private func setSelector(_ selector: ProfileSelector) {
        guard let index = workbench.views.firstIndex(where: { $0.id == choice.id }) else { return }
        workbench.views[index].selector = selector
        workbench.views[index].engine = nil
    }

    private func setEngine(_ engine: String) {
        guard let index = workbench.views.firstIndex(where: { $0.id == choice.id }) else { return }
        workbench.views[index].engine = engine
    }

    /// Projects and draws this view. Typing quickly cancels the previous
    /// task, so a late result or a late projection error is never shown.
    private func draw(engine: String?) async {
        if lastGood != nil { try? await Task.sleep(for: .milliseconds(250)) }
        guard !Task.isCancelled else { return }
        guard case .success(let projector) = model.projections.projector, case .success(let dataset) = workbench.dataset else {
            if case .failure(let failure) = workbench.dataset { fail(failure) }
            return
        }
        guard let engine else {
            fail(DrawingFailure("No engine on \(Device.this) draws this view."))
            return
        }
        do {
            let projection = try await projector.project(dataset, as: choice.selector, engine: engine,
                                                         theme: DocumentLook.context(theme: workbench.theme, isClassic: model.projections.isClassic))
            guard !Task.isCancelled else { return }
            let drawing = try await GalleryRenderer.draw(projection.request)
            guard !Task.isCancelled else { return }
            withAnimation(.smooth(duration: 0.2)) {
                lastGood = (projection, drawing)
                failure = nil
                stale = false
            }
        } catch {
            guard !Task.isCancelled else { return }
            fail(Self.failure(error))
        }
    }

    private func fail(_ failure: DrawingFailure) {
        withAnimation(.smooth(duration: 0.2)) {
            self.failure = failure
            stale = lastGood != nil
        }
    }

    static func failure(_ error: any Error) -> DrawingFailure {
        switch error {
        case let error as DrawingFailure: error
        case let error as ProjectionError: DrawingFailure(ProjectionFailure(error).message)
        case let error as ExactPayloadError: DrawingFailure(error.description)
        default: DrawingFailure(String(describing: error))
        }
    }
}
