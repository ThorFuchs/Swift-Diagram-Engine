import SwiftUI
import DiagramAdvisor
import DiagramProfiles

/// The middle column of the advisor: the question, the model that answers it,
/// and earlier answers.
struct AdvisorPanel: View {
    let model: GalleryModel
    @Bindable var desk: AdvisorDesk

    var body: some View {
        List {
            Section("What do you want to show?") {
                TextField("Your question, and what your data holds", text: $desk.request, axis: .vertical)
                    .lineLimit(4...10)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(ask)
                HStack {
                    if desk.isWorking {
                        Button("Stop", systemImage: "stop.fill") { desk.stop() }
                    } else {
                        Button("Find Diagrams", systemImage: "sparkle.magnifyingglass", action: ask)
                            .buttonStyle(.glassProminent)
                            .disabled(!desk.canAsk || model.knowledge == nil)
                    }
                    Spacer()
                }
            }
            ModelSection(desk: desk)
            Section("Try") {
                ForEach(AdvisorDesk.samples, id: \.self) { sample in
                    Button { desk.request = sample } label: {
                        Text(sample)
                            .font(.callout)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
            if !desk.history.isEmpty {
                Section("Earlier") {
                    ForEach(desk.history, id: \.request) { advice in
                        Button {
                            desk.show(advice)
                            model.select(nil, in: .advisor)
                            model.compactColumn = .detail
                        } label: {
                            Label(advice.request, systemImage: "clock")
                                .lineLimit(2)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .navigationTitle("Advisor")
    }

    private func ask() {
        guard let knowledge = model.knowledge, desk.canAsk else { return }
        model.select(nil, in: .advisor)
        model.compactColumn = .detail
        desk.ask(knowledge)
    }
}

/// Which of Apple's models answers, and why one can't.
private struct ModelSection: View {
    @Bindable var desk: AdvisorDesk

    var body: some View {
        Section {
            if AppleModel.allCases.count > 1 {
                Picker("Model", selection: $desk.preferred) {
                    Text("Best Available").tag(AppleModel?.none)
                    ForEach(AppleModel.allCases) { Text($0.title).tag(AppleModel?.some($0)) }
                }
            }
            ForEach(AppleModel.allCases) { model in
                switch model.status {
                case .ready:
                    Label("\(model.title): ready", systemImage: "checkmark.circle")
                case .nearLimit:
                    Label("\(model.title): today's limit is almost used up", systemImage: "exclamationmark.circle")
                case .unavailable(let reason):
                    Label("\(model.title): \(reason)", systemImage: "circle.dashed")
                        .foregroundStyle(.secondary)
                }
            }
            .font(.caption)
            // A footer would show only the first line here.
            Text(AppleModel.allCases.contains(.privateCloudCompute)
                ? "\(AppleModel.onDevice.title) works offline. With Private Cloud Compute your question goes to Apple's servers, which don't keep it."
                : "The model works offline, and your question stays on \(Device.this).")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let raise = AppleModel.raiseLimit {
                Button("Show Options for a Higher Limit", action: raise)
            }
        } header: {
            Text("Apple Foundation Models")
        }
    }
}

/// The advisor's answer: up to three types with their drawing and the reason,
/// then the rest of the longlist.
struct AdvisorDetail: View {
    let model: GalleryModel
    let desk: AdvisorDesk

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let note = desk.note {
                    Label(note, systemImage: "info.circle")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                switch desk.phase {
                case .idle: intro
                case .working(let step): progress(step)
                case .answered(let advice): answer(advice)
                case .failed(let message):
                    ContentUnavailableView("No recommendation", systemImage: "sparkle.magnifyingglass", description: Text(message))
                }
            }
            .padding(20)
            .frame(maxWidth: 1100)
            .frame(maxWidth: .infinity)
        }
        .background { AuroraBackground(tint: .indigo).ignoresSafeArea() }
        .navigationTitle("Advisor")
        .toolbar {
            ToolbarItem(placement: .primaryAction) { ThemeMenu(model: model) }
        }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Which diagram suits your question?", systemImage: "sparkle.magnifyingglass")
                .font(.title2.weight(.semibold))
            Text("Say in your own words what you want to show and what your data holds. A foundation model of Apple reads a summary of all \(model.types.all.count) diagram types, then the full cards of the most promising ones, and recommends up to three.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
    }

    @ViewBuilder private func progress(_ step: DiagramAdvisor.Step?) -> some View {
        HStack(spacing: 12) {
            ProgressView().controlSize(.small)
            Text(Self.text(step)).font(.title3)
        }
        .accessibilityElement(children: .combine)
        if case .comparing(let types)? = step { tiles(types) }
    }

    static func text(_ step: DiagramAdvisor.Step?) -> String {
        switch step {
        case nil: "Starting…"
        case .topics: "Reading your question…"
        case .longlist(let count): "Choosing among \(count) diagram types…"
        case .comparing(let types): "Reading the cards of \(types.count) types…"
        }
    }

    @ViewBuilder private func answer(_ advice: Advice) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(advice.request).font(.title2.weight(.semibold)).textSelection(.enabled)
            Text("Answered by \(advice.model). A model can be wrong; the card of each type says when it doesn't fit.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        ForEach(Array(advice.choices.enumerated()), id: \.element.id) { index, choice in
            if let type = model.types.type(choice.type.description) {
                RecommendationCard(model: model, type: type, choice: choice, isFirst: index == 0)
            }
        }
        if let question = advice.question {
            Label(question, systemImage: "questionmark.bubble")
                .font(.title3)
                .textSelection(.enabled)
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassEffect(.regular, in: .rect(cornerRadius: 18))
                .help("Add the answer to your question and ask again")
        }
        if !advice.others.isEmpty {
            Text("Also considered").font(.headline)
            tiles(advice.others)
        }
    }

    private func tiles(_ types: [DiagramType]) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 14)], spacing: 14) {
            ForEach(types.compactMap { model.types.type($0.description) }) { type in
                TypeTile(model: model, type: type) {
                    withAnimation(.smooth) { model.open(type) }
                }
            }
        }
    }
}

/// One recommended type: its drawing beside the reason.
private struct RecommendationCard: View {
    let model: GalleryModel
    let type: DiagramTypes.Kind
    let choice: Advice.Choice
    let isFirst: Bool
    @Environment(\.showsOneColumn) private var showsOneColumn

    var body: some View {
        let layout = showsOneColumn ? AnyLayout(VStackLayout(spacing: 20)) : AnyLayout(HStackLayout(alignment: .top, spacing: 20))
        layout {
            TypeDrawing(model: model, type: type)
                .frame(maxWidth: showsOneColumn ? .infinity : 340)
                .frame(height: isFirst ? 250 : 200)
            VStack(alignment: .leading, spacing: 10) {
                Text(type.name).font(isFirst ? .title2.weight(.semibold) : .title3.weight(.semibold))
                Text(choice.reason)
                line(choice.data, symbol: "tablecells", label: "Your data")
                line(choice.caution, symbol: "exclamationmark.triangle", label: "Look out for")
                Button("Show Diagram", systemImage: "arrow.right") {
                    withAnimation(.smooth) { model.open(type) }
                }
                .buttonStyle(.glass)
            }
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(18)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
    }

    @ViewBuilder private func line(_ text: String, symbol: String, label: String) -> some View {
        if !text.isEmpty {
            Label(text, systemImage: symbol)
                .font(.callout)
                .foregroundStyle(.secondary)
                .accessibilityLabel("\(label): \(text)")
        }
    }
}
