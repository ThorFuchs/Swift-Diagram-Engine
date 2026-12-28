import SwiftUI
import Diagrams
import DiagramCatalog
import DiagramProjection
import JSON
import SwiftHighlightEditor

// MARK: - Middle column

/// The middle column on the home page while the sidebar lists diagram types:
/// every kind of relation with what it is for.
struct ModelOverview: View {
    let model: GalleryModel

    var body: some View {
        List {
            ForEach(model.types.models) { entry in
                Button {
                    model.selection = .model(entry.id)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: entry.symbol)
                            .font(.title2)
                            .foregroundStyle(.tint)
                            .frame(width: 34)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.name).font(.headline)
                            Text(entry.purpose).font(.callout).foregroundStyle(.secondary).lineLimit(2)
                        }
                    }
                    .padding(.vertical, 4)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .navigationTitle("Diagram Types")
        .navigationSubtitle("\(model.types.all.count) types")
    }
}

/// The types of a model or question by family, or the types of one family each with its
/// examples from every engine.
struct TypeList: View {
    let model: GalleryModel
    let item: SidebarItem
    let title: String
    let showsExamples: Bool
    @Environment(\.showsOneColumn) private var showsOneColumn

    var body: some View {
        let families = model.families(of: item)
        let types = families.flatMap(\.types)
        List(selection: model.rowSelection(inOneColumn: showsOneColumn, get: { model.typeSelection(in: item) },
                                           set: { model.select($0, in: item) })) {
            if showsExamples {
                ForEach(types) { type in
                    Section {
                        TypeRow(model: model, type: type)
                            .tag(TypeSelection.type(type.id))
                        ForEach(type.examples) { example in
                            ExampleRow(model: model, example: example, showsEngine: true)
                                .tag(TypeSelection.example(example.id))
                        }
                    }
                }
            } else {
                ForEach(families) { family in
                    Section {
                        ForEach(family.types) { type in
                            TypeRow(model: model, type: type)
                                .tag(TypeSelection.type(type.id))
                        }
                    } header: {
                        Text(family.name).help(family.purpose)
                    }
                }
            }
        }
        .navigationTitle(title)
        .navigationSubtitle("\(types.count) types, \(types.reduce(0) { $0 + $1.examples.count }) examples")
    }
}

/// One diagram type in a list: its name, how far it has come and the engines
/// that draw it.
struct TypeRow: View {
    let model: GalleryModel
    let type: DiagramTypes.Kind
    /// The common name that a search found the type by.
    var foundAs: String?

    /// The gallery's engines that draw the type.
    private var engines: [GalleryEngine] {
        type.realizations.compactMap { model.projections.galleryEngine($0.engine) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label {
                Text(type.name).font(.headline)
            } icon: {
                StatusIcon(status: type.status)
            }
            if let foundAs {
                Text("Also called \(foundAs)")
                    .font(.callout)
            }
            Text(type.purpose)
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            if !engines.isEmpty {
                HStack(spacing: 6) {
                    ForEach(engines) { engine in
                        Image(systemName: engine.symbol)
                            .foregroundStyle(engine.tint)
                            .help(engine.title)
                            .accessibilityLabel(engine.title)
                    }
                }
                .font(.caption)
            }
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
    }
}

private struct StatusIcon: View {
    let status: DiagramTypes.Status

    var body: some View {
        Image(systemName: status.symbol)
            .foregroundStyle(status == .document ? AnyShapeStyle(.green) : AnyShapeStyle(.secondary))
            .help(status.title)
            .accessibilityLabel(status.title)
    }
}

// MARK: - Detail

/// One diagram type: the drawing of every engine side by side, then what the
/// drawing is made of. Data, projection, presentation and style each have
/// their own card, as in the engine's diagram document.
struct TypeDetail: View {
    @Bindable var model: GalleryModel
    let type: DiagramTypes.Kind
    @Environment(\.showsOneColumn) private var showsOneColumn

    private var document: DiagramDocument? {
        type.specimen.flatMap { model.projections.document(of: $0, theme: model.documentTheme) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                drawings
                let gaps = model.types.gaps(of: type)
                if !gaps.isEmpty { missing(gaps) }
                if !type.recipeEngines.isEmpty { LookStrip(model: model, type: type) }
                if model.showsCards, let knowledge = model.knowledge, let card = knowledge.card(type) {
                    ProfileCard(model: model, card: card, preparation: knowledge.preparation(type))
                }
                if let specimen = type.specimen, let document {
                    DocumentCards(model: model, specimen: specimen, document: document, isDrawn: !type.recipeEngines.isEmpty)
                }
            }
            .padding(20)
            .frame(maxWidth: 1280)
            .frame(maxWidth: .infinity)
        }
        .background { AuroraBackground(tint: .cyan).ignoresSafeArea() }
        .navigationTitle(type.name)
        .navigationSubtitle(type.id)
        .toolbar {
            ToolbarItem(placement: .primaryAction) { ThemeMenu(model: model) }
            ToolbarItem(placement: .primaryAction) {
                Toggle(isOn: $model.showsCards.animation(.smooth)) {
                    Label("Card", systemImage: "text.book.closed")
                }
                .help("Show or hide what the diagram says, hides and is not for")
            }
            if let specimen = type.specimen, let document {
                ToolbarItemGroup(placement: showsOneColumn ? .secondaryAction : .primaryAction) {
                    if model.projections.isEdited(specimen) {
                        Button("Reset", systemImage: "arrow.uturn.backward") {
                            withAnimation(.smooth) { model.projections.reset(specimen) }
                        }
                        .help("Restore the catalogue's example")
                    }
                    DocumentButton(document: document)
                }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(type.purpose).font(.title3)
            if !type.commonNames.isEmpty {
                Text("Also called \(type.commonNames.formatted(.list(type: .or)))")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Label(type.status.title, systemImage: type.status.symbol)
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var drawings: some View {
        let examples = type.representatives
        if !type.recipeEngines.isEmpty || !examples.isEmpty {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: .wideTile), spacing: 16)], spacing: 16) {
                if let document {
                    ForEach(type.recipeEngines, id: \.self) { engine in
                        DocumentTile(model: model, document: document, engine: engine)
                    }
                }
                ForEach(examples) { example in
                    ExampleTile(model: model, example: example)
                }
            }
        }
    }

    private func missing(_ gaps: [String]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("What's missing").font(.headline)
            ForEach(gaps, id: \.self) { gap in
                Label(gap, systemImage: "circle.dashed")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 18))
    }
}

/// The whole document as JSON, to read and copy.
private struct DocumentButton: View {
    let document: DiagramDocument
    @State private var shown = false

    var body: some View {
        Button("Document", systemImage: "curlybraces") { shown.toggle() }
            .help("Show this diagram as one JSON document, for the command line or another app")
            .popover(isPresented: $shown, arrowEdge: .bottom) {
                let text = (try? document.text()) ?? ""
                VStack(alignment: .leading, spacing: 10) {
                    Text("Diagram document").font(.headline)
                    ScrollView([.vertical, .horizontal]) {
                        Text(text)
                            .font(.system(.callout, design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                    }
                    .background(.quaternary.opacity(0.35), in: .rect(cornerRadius: 10))
                    Button("Copy Document", systemImage: "doc.on.doc") { Export.copySource(text) }
                }
                .padding(16)
                .popoverSize(width: 520, height: 520)
            }
    }
}

// MARK: - Drawings

/// An engine's drawing of the document, through its recipe.
private struct DocumentTile: View {
    let model: GalleryModel
    let document: DiagramDocument
    let engine: String
    @State private var state: TileState?
    @State private var showsSource = false

    private enum TileState {
        case drawn(Projection, Drawing)
        case failed(Projection?, DrawingFailure)
    }

    var body: some View {
        let galleryEngine = model.projections.galleryEngine(engine)
        VStack(alignment: .leading, spacing: 10) {
            HStack {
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
                    .help("Show the source the recipe wrote for this engine")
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
                    ScrollView { FailureView(failure: failure) }
                case nil:
                    ProgressView()
                        .controlSize(.small)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(height: 280)
            .frame(maxWidth: .infinity)
        }
        .padding(14)
        .glassEffect(.regular, in: .rect(cornerRadius: 18))
        .task(id: document) { await draw() }
    }

    private var projection: Projection? {
        switch state {
        case .drawn(let projection, _): projection
        case .failed(let projection, _): projection
        case nil: nil
        }
    }

    /// Draws the document a moment after the last edit. An edit cancels the
    /// task, so an older result never replaces a newer one.
    private func draw() async {
        if state != nil { try? await Task.sleep(for: .milliseconds(250)) }
        guard !Task.isCancelled else { return }
        let projection: Projection
        do {
            projection = try await model.projections.project(document, engine: engine)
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

/// An engine's drawing from its own source: one of the gallery's examples.
private struct ExampleTile: View {
    let model: GalleryModel
    let example: GalleryExample
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let dark = colorScheme == .dark
        let key = model.key(for: example, darkAppearance: dark)
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(example.engine.title, systemImage: example.engine.symbol)
                    .font(.headline)
                    .foregroundStyle(example.engine.tint)
                Text(example.title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                Button("Show Example", systemImage: "arrow.up.right") { model.show(example) }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .help("Open this example with its source; it is written in the engine's own language")
            }
            DrawingView(key: key, store: model.store) { drawing in
                Page(paper: key.paper(darkAppearance: dark), color: key.paperColor) {
                    PDFThumbnail(pdf: drawing.pdf)
                }
            }
            .frame(height: 280)
            .frame(maxWidth: .infinity)
        }
        .padding(14)
        .glassEffect(.regular, in: .rect(cornerRadius: 18))
    }
}

/// The source a recipe wrote, read-only, with what the projection chose.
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
        .popoverSize(width: 520, height: 420)
    }
}

// MARK: - The document's parts

/// Data, projection, presentation and style of a document, each in a card.
private struct DocumentCards: View {
    @Bindable var model: GalleryModel
    let specimen: Specimen
    let document: DiagramDocument
    /// Whether an engine draws the document. Without one, its structure is
    /// still checked against the contract.
    let isDrawn: Bool
    @State private var sourceText = ""
    @State private var sourceProblem: String?
    @Environment(\.showsOneColumn) private var showsOneColumn

    var body: some View {
        let findings = model.projections.findings(in: document)
        VStack(alignment: .leading, spacing: 16) {
            if !isDrawn {
                Text("The contract is ready: this is the document the type needs. Drawing it waits for a recipe.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            ForEach(findings.problems, id: \.self) { FindingRow(finding: $0, symbol: "exclamationmark.triangle") }
            let layout = showsOneColumn ? AnyLayout(VStackLayout(spacing: 16)) : AnyLayout(HStackLayout(alignment: .top, spacing: 16))
            layout {
                data
                VStack(spacing: 16) {
                    projection
                    presentation
                    style
                }
                .frame(minWidth: 280, maxWidth: showsOneColumn ? .infinity : 380)
            }
        }
        // An edit elsewhere, such as Reset, brings its own text.
        .onChange(of: document.source, initial: true) { _, _ in
            if (try? document.replacingSource(with: sourceText).source) != document.source {
                sourceText = document.sourceText
                sourceProblem = nil
            }
        }
    }

    private func edit(_ change: (inout DiagramDocument) -> Void) {
        var document = self.document
        change(&document)
        model.projections.setDocument(document, of: specimen)
    }

    // MARK: Data

    private var data: some View {
        Card(title: "Data", symbol: "tablecells", text: "What is known, independent of any drawing.") {
            if case .rows(let rows) = document.source.content {
                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                    GridRow {
                        Text("Column")
                        Text("Kind")
                        Text("Unit")
                        Text("Order")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    ForEach(document.columnNames, id: \.self) { name in
                        let column = document.source.columns[name]
                        GridRow {
                            Text(name).font(.callout.monospaced())
                            Text(column?.kind?.rawValue.capitalized ?? "–")
                            Text(column?.unit ?? "–")
                            Text(Self.order(of: column))
                                .lineLimit(1)
                        }
                        .font(.callout)
                    }
                }
                Text("\(rows.count) rows").font(.caption).foregroundStyle(.secondary)
            } else {
                Text("This type reads an object, not a table.").font(.callout)
            }
            CodeEditor(text: $sourceText, language: "json")
                .codeTheme(.xcode)
                .codeBracketClosing()
                .codeBracketMatching()
                .accessibilityLabel("Data of \(specimen.name) as JSON")
                .frame(height: 340)
                .clipShape(.rect(cornerRadius: 12))
                .onChange(of: sourceText) { _, text in read(text) }
            if let sourceProblem {
                Label(sourceProblem, systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private static func order(of column: DiagramDocument.Column?) -> String {
        guard let order = column?.order else { return "–" }
        return order.map { $0.stringValue ?? $0.description }.joined(separator: ", ")
    }

    /// Takes over the edited source once it reads; until then the last good
    /// drawings stay.
    private func read(_ text: String) {
        do {
            let edited = try document.replacingSource(with: text)
            sourceProblem = nil
            if edited.source != document.source { edit { $0.source = edited.source } }
        } catch let error as DiagramDocumentError {
            sourceProblem = error.findings.map { "\($0.message) \($0.suggestion)" }.joined(separator: "\n")
        } catch {
            sourceProblem = "The data isn't JSON yet."
        }
    }

    // MARK: Projection

    private var projection: some View {
        Card(title: "Projection", symbol: "arrow.triangle.branch", text: "Which column plays which role, and what is computed.") {
            if case .rows = document.source.content {
                ForEach(specimen.input.roles) { role in
                    RoleRow(role: role, columns: document.columnNames, column: Binding(
                        get: { document.projection.roles[role.name] ?? role.name },
                        set: { column in edit { $0.projection.roles[role.name] = column == role.name ? nil : column } }))
                }
                if specimen.input.roles.contains(where: { $0.kind == .measure }) {
                    Picker("Values add up", selection: Binding(
                        get: { document.projection.additive },
                        set: { additive in edit { $0.projection.additive = additive } })) {
                        Text("Not confirmed").tag(Bool?.none)
                        Text("Yes").tag(Bool?.some(true))
                        Text("No").tag(Bool?.some(false))
                    }
                    .help("Whether the measure can be added up in this grouping; only you can confirm it")
                }
            }
            ForEach(ParameterControl.options(of: specimen)) { control in
                ParameterRow(control: control, value: Binding(
                    get: { document.projection.options[control.name] },
                    set: { value in edit { $0.projection.options[control.name] = value } }))
            }
        }
    }

    // MARK: Presentation

    private var presentation: some View {
        Card(title: "Presentation", symbol: "rectangle.dashed", text: "Size and furniture of the drawing. The statement stays the same.") {
            ForEach(ParameterControl.presentation(of: specimen)) { control in
                ParameterRow(control: control, value: Binding(
                    get: { document.presentation[control.name] },
                    set: { value in edit { $0.presentation[control.name] = value } }))
            }
        }
    }

    // MARK: Style

    private var style: some View {
        Card(title: "Style", symbol: "paintpalette", text: "The design-token theme, the same for the whole gallery.") {
            Picker("Theme", selection: Binding(get: { model.documentTheme }, set: { theme in
                withAnimation(.smooth) { model.theme = theme }
            })) {
                ForEach(model.projections.looks) { Text($0.title).tag($0.theme) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            ShapePicker(model: model)
                .pickerStyle(.segmented)
                .labelsHidden()
            if let look = model.projections.look(model.documentTheme) {
                HStack(spacing: 4) {
                    ForEach(Array(look.palette.enumerated()), id: \.offset) { _, color in
                        RoundedRectangle(cornerRadius: 4).fill(color).frame(height: 18)
                    }
                }
                .accessibilityHidden(true)
            }
        }
    }
}

/// A part of the document on glass.
private struct Card<Content: View>: View {
    let title: String
    let symbol: String
    let text: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Label(title, systemImage: symbol).font(.headline)
                Text(text).font(.caption).foregroundStyle(.secondary)
            }
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 18))
    }
}

/// A role of the diagram type and the column that fills it.
private struct RoleRow: View {
    let role: DataRole
    let columns: [String]
    @Binding var column: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Picker(role.name, selection: $column) {
                if !columns.contains(column) {
                    Text(role.required ? "Choose a column" : "None").tag(column)
                }
                ForEach(columns, id: \.self) { Text($0).tag($0) }
            }
            Text([role.kind.rawValue, role.scale?.rawValue, role.required ? nil : "optional"].compactMap(\.self).joined(separator: ", "))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

/// An option or layout setting. While the document leaves it out, the control
/// shows the standard value.
private struct ParameterRow: View {
    let control: ParameterControl
    @Binding var value: JSON?

    private var current: JSON? { value ?? control.standard }

    var body: some View {
        switch control.kind {
        case .toggle:
            Toggle(control.title, isOn: Binding(get: { current?.booleanValue ?? false }, set: { value = .boolean($0) }))
        case .number(let integer):
            LabeledContent(control.title) {
                TextField(control.title, value: Binding(get: { current?.doubleValue }, set: { set($0, integer: integer) }),
                          format: .number.grouping(.never))
                    .labelsHidden()
                    .multilineTextAlignment(.trailing)
                    .frame(width: 90)
            }
        case .choice(let choices):
            Picker(control.title, selection: Binding(get: { current?.stringValue ?? "" }, set: { value = .string($0) })) {
                if !choices.contains(current?.stringValue ?? "") { Text("–").tag(current?.stringValue ?? "") }
                ForEach(choices, id: \.self) { Text($0).tag($0) }
            }
        case .text:
            LabeledContent(control.title) {
                Text(current?.description ?? "–").font(.callout.monospaced()).lineLimit(2)
            }
        }
    }

    /// An emptied field goes back to the standard value.
    private func set(_ number: Double?, integer: Bool) {
        value = number.flatMap { ParameterControl.json($0, integer: integer) }
    }
}
