import SwiftUI
import DiagramAdvisor

/// One example, drawn large and live, with its source in the editor below:
/// edit it and the drawing follows; reset restores the original.
struct ExampleDetail: View {
    @Bindable var model: GalleryModel
    let example: GalleryExample
    @State private var settled: String?
    @State private var showsSource = true
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.showsOneColumn) private var showsOneColumn

    private var source: String { model.source(of: example) }
    private var edited: Bool { source != example.source }
    private var key: DrawingKey {
        model.key(for: example, source: settled ?? source, darkAppearance: colorScheme == .dark)
    }
    private var drawing: Drawing? {
        if case .drawn(let drawing) = model.store.state(key) { drawing } else { nil }
    }
    private var failure: DrawingFailure? {
        if case .failed(let failure) = model.store.state(key) { failure } else { nil }
    }

    var body: some View {
        VStack(spacing: 0) {
            LiveCanvas(key: key, store: model.store, paper: key.paper(darkAppearance: colorScheme == .dark), paperColor: key.paperColor)
                .frame(minHeight: 260)
            if example.tier != nil || !example.features.isEmpty || model.type(of: example) != nil {
                features
            }
            if showsSource {
                SourceEditor(text: Binding(get: { source }, set: { model.setSource($0, of: example) }),
                             engine: example.engine, failure: failure)
                    .frame(minHeight: 140, idealHeight: 240, maxHeight: 360)
                    .clipShape(.rect(cornerRadius: 18))
                    .glassEffect(.regular, in: .rect(cornerRadius: 18))
                    .padding([.horizontal, .bottom], 16)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .background { AuroraBackground(tint: example.engine.tint).ignoresSafeArea() }
        .animation(.smooth, value: showsSource)
        .navigationTitle(example.title)
        .navigationSubtitle(example.summary)
        .toolbar {
            ToolbarItem(placement: .status) {
                if let drawing {
                    Text("\(drawing.milliseconds, format: .number.precision(.fractionLength(0))) ms")
                        .font(.callout.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .help("Drawn on \(Device.this) by \(example.engine.package)")
                }
            }
            ToolbarItemGroup(placement: showsOneColumn ? .secondaryAction : .primaryAction) {
                if edited {
                    Button("Reset", systemImage: "arrow.uturn.backward") {
                        withAnimation(.smooth) { model.setSource(example.source, of: example) }
                    }
                    .help("Restore the original example")
                }
                Button("Open in Playground", systemImage: "pencil.and.scribble") {
                    model.openInPlayground(source, engine: example.engine)
                }
                .help("Continue with this example in the playground")
                ThemeMenu(model: model, engine: example.engine)
                RequestButton(request: GalleryRenderer.request(example.engine, source: key.source, dark: key.dark,
                                                               hints: key.hints, look: key.look))
            }
            ToolbarSpacer(.fixed, placement: .primaryAction)
            ToolbarItemGroup(placement: .primaryAction) {
                DrawingActions(drawing: drawing, source: source, engine: example.engine, name: example.title.fileName)
            }
            ToolbarSpacer(.fixed, placement: .primaryAction)
            ToolbarItem(placement: .primaryAction) {
                Toggle(isOn: $showsSource.animation(.smooth)) {
                    Label("Source", systemImage: "chevron.left.forwardslash.chevron.right")
                }
                .help("Show or hide the source")
            }
        }
        .task(id: source) {
            if settled != nil { try? await Task.sleep(for: .milliseconds(300)) }
            guard !Task.isCancelled else { return }
            settled = source
        }
    }

    /// The example's tier and the features it demonstrates, as glass chips.
    private var features: some View {
        ScrollView(.horizontal) {
            GlassEffectContainer(spacing: 6) {
                HStack(spacing: 6) {
                    if let tier = example.tier { TierBadge(tier: tier) }
                    if let type = model.type(of: example) {
                        Button(type.name, systemImage: "square.stack.3d.up") { model.show(type) }
                            .font(.caption.weight(.medium))
                            .buttonStyle(.glass)
                            .controlSize(.small)
                            .help("Show this diagram type with every engine that draws it")
                    } else {
                        Text(example.section)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                    ForEach(example.features, id: \.self) { feature in
                        Text(feature)
                            .font(.caption)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .glassEffect(.regular, in: .capsule)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
            }
        }
        .scrollIndicators(.hidden)
    }
}
