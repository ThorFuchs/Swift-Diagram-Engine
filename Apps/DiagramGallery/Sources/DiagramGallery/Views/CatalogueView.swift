import SwiftUI

/// The middle column of the catalogue: what to narrow the types by. Each
/// number says how many types would be left.
struct CatalogueFilters: View {
    @Bindable var model: GalleryModel

    var body: some View {
        List {
            Section("What to Show") {
                ForEach(model.types.questions) { question in
                    FilterRow(title: question.name, symbol: question.symbol, help: question.asks,
                              count: count { $0.question = question.id }, isOn: isOn(\.question, question.id))
                }
            }
            Section("Data") {
                ForEach(model.types.models) { entry in
                    FilterRow(title: entry.name, symbol: entry.symbol, help: entry.purpose,
                              count: count { $0.model = entry.id }, isOn: isOn(\.model, entry.id))
                }
            }
            Section("Drawn By") {
                ForEach(model.engines) { engine in
                    FilterRow(title: engine.title, symbol: engine.symbol, tint: engine.tint, help: engine.tagline,
                              count: count { $0.engine = engine }, isOn: isOn(\.engine, engine))
                }
            }
        }
        .navigationTitle("Catalogue")
        .navigationSubtitle("\(total(model.filter)) of \(model.types.all.count) types")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Show All", systemImage: "line.3.horizontal.decrease.circle") {
                    withAnimation(.smooth) { model.filter = CatalogueFilter() }
                }
                .disabled(model.filter.isEmpty)
                .help("Take all filters away")
            }
        }
    }

    private func total(_ filter: CatalogueFilter) -> Int {
        model.types.models(matching: filter).reduce(0) { $0 + $1.types.count }
    }

    private func count(_ change: (inout CatalogueFilter) -> Void) -> Int {
        var filter = model.filter
        change(&filter)
        return total(filter)
    }

    /// Choosing a filter goes back from an opened type to the list it changes.
    private func isOn<Value: Equatable & Sendable>(_ path: WritableKeyPath<CatalogueFilter, Value?> & Sendable,
                                                    _ value: Value) -> Binding<Bool> {
        Binding(get: { model.filter[keyPath: path] == value }, set: { on in
            withAnimation(.smooth) {
                model.filter[keyPath: path] = on ? value : nil
                model.select(nil, in: .catalogue)
            }
        })
    }
}

private struct FilterRow: View {
    let title: String
    let symbol: String
    var tint: Color = .accentColor
    let help: String
    let count: Int
    @Binding var isOn: Bool

    var body: some View {
        Button { isOn.toggle() } label: {
            HStack {
                Label {
                    Text(title)
                } icon: {
                    Image(systemName: symbol).foregroundStyle(tint)
                }
                Spacer()
                if isOn {
                    Image(systemName: "checkmark").foregroundStyle(.tint)
                }
                Text(count, format: .number)
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(count == 0 && !isOn)
        .help(help)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Every diagram type as a drawing, by the shape of its data, in the chosen
/// look. The search field and the filters narrow it.
struct CatalogueWall: View {
    @Bindable var model: GalleryModel
    @Environment(\.showsOneColumn) private var showsOneColumn

    var body: some View {
        if showsOneColumn {
            wall.searchable(text: $model.search, prompt: "Search types")
        } else {
            wall
        }
    }

    @ViewBuilder private var wall: some View {
        let models = model.catalogueModels
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 14)], alignment: .leading, spacing: 14) {
                ForEach(models) { entry in
                    Section {
                        ForEach(entry.types) { type in
                            TypeTile(model: model, type: type) {
                                withAnimation(.smooth) { model.open(type) }
                            }
                        }
                    } header: {
                        VStack(alignment: .leading, spacing: 2) {
                            Label("\(entry.name) · \(entry.types.count)", systemImage: entry.symbol)
                                .font(.title2.weight(.semibold))
                            Text(entry.purpose)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.top, 14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isHeader)
                    }
                }
            }
            .padding(20)
        }
        .overlay {
            if models.isEmpty {
                ContentUnavailableView("No matching type", systemImage: "line.3.horizontal.decrease.circle",
                                       description: Text("Take a filter away or search for something else."))
            }
        }
        .background { AuroraBackground(tint: .cyan).ignoresSafeArea() }
        .navigationTitle("Catalogue")
        .navigationSubtitle("\(models.reduce(0) { $0 + $1.types.count }) diagram types")
        .toolbar {
            ToolbarItem(placement: .primaryAction) { ThemeMenu(model: model) }
        }
    }
}
