import SwiftUI
import Diagrams
import DiagramRuntime

/// The middle column of the Engine Room: what the gallery's runtime has done
/// since launch, live, and what the catalogue holds.
struct RuntimePanel: View {
    @Bindable var model: GalleryModel
    @State private var cleared = 0

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let runtime = GalleryRenderer.runtime
            let statistics = runtime.statistics
            let usage = runtime.cacheUsage
            let requests = statistics.renders + statistics.cacheHits + statistics.joins
            List {
                Section {
                    Metric(title: "Requests", value: requests, symbol: "arrow.down.circle")
                    Metric(title: "Renders", value: statistics.renders, symbol: "paintbrush")
                    Metric(title: "From the cache", value: statistics.cacheHits, symbol: "tray.full")
                    Metric(title: "Joined a render in flight", value: statistics.joins, symbol: "arrow.triangle.merge")
                    Metric(title: "Callers that left early", value: statistics.cancelledSubscribers, symbol: "xmark.circle")
                    Metric(title: "Renders stopped", value: statistics.cancelledRenders, symbol: "stop.circle")
                    Metric(title: "No backend here", value: statistics.unavailable, symbol: "nosign")
                } header: {
                    Text("Since launch")
                } footer: {
                    Text("Every drawing in the gallery goes through one DiagramRuntime: equal requests share one render, finished artwork is cached, and a view that scrolls away cancels only its own wait.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Section("Artwork cache") {
                    LabeledContent("Entries", value: "\(usage.count) of \(ArtworkCache.Limits.standard.count)")
                    LabeledContent("Size", value: ByteCountFormatter.string(fromByteCount: Int64(usage.cost), countStyle: .memory))
                    if requests > 0 {
                        LabeledContent("Hit rate", value: (Double(statistics.cacheHits + statistics.joins) / Double(requests))
                            .formatted(.percent.precision(.fractionLength(0))))
                    }
                    LabeledContent("Renders at once", value: "\(runtime.maximumConcurrentRenders)")
                    Button("Clear Cache", systemImage: "trash") {
                        runtime.removeCachedArtwork()
                        cleared += 1
                    }
                    .help("Forget the runtime's cached artwork; the next drawings render again")
                }
                Section("Catalogue") {
                    LabeledContent("Examples", value: "\(model.catalogue.allExamples.count)")
                    LabeledContent("Specimens with recipes", value: "\(model.projections.entries.count)")
                    LabeledContent("Recipes", value: "\(model.projections.entries.reduce(0) { $0 + $1.engines.count })")
                    LabeledContent("Design-token themes", value: "\(model.projections.looks.count)")
                }
            }
            .id(cleared)
        }
        .navigationTitle("Engine Room")
        .navigationSubtitle("\(model.engines.count) engines linked")
    }
}

/// One counter of the runtime.
private struct Metric: View {
    let title: String
    let value: Int
    let symbol: String

    var body: some View {
        LabeledContent {
            Text(value, format: .number)
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(value)))
                .animation(.smooth, value: value)
        } label: {
            Label(title, systemImage: symbol)
        }
    }
}

/// The Engine Room: every backend the engine knows, with where it runs,
/// what it delivers, its versions and what it approximates.
struct EngineRoomDetail: View {
    @Bindable var model: GalleryModel

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 340), spacing: 16)], alignment: .leading, spacing: 16) {
                ForEach(GalleryRenderer.runtime.capabilities, id: \.language) { capability in
                    CapabilityCard(capability: capability) { engine in
                        model.search = ""
                        model.selection = .engine(engine)
                    }
                }
            }
            .padding(20)
        }
        .background { AuroraBackground(tint: .gray).ignoresSafeArea() }
        .navigationTitle("Engine Room")
        .navigationSubtitle("What every backend of Swift-Diagram-Engine does on \(DiagramPlatform.current.description)")
    }
}

/// One backend: availability, versions, platforms, outputs, appearance,
/// document style and limitations.
struct CapabilityCard: View {
    let capability: BackendCapability
    /// Shows the engine's examples, where the gallery has them.
    var show: ((GalleryEngine) -> Void)?

    private var engine: GalleryEngine? { GalleryEngine(language: capability.language) }

    var body: some View {
        let availability = GalleryRenderer.runtime.availability(of: capability.language)
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: engine?.symbol ?? "square.on.square.dashed")
                    .font(.title)
                    .foregroundStyle(engine?.tint ?? .secondary)
                    .frame(width: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(capability.displayName).font(.title3.weight(.semibold))
                    Text("\(capability.package) · language \(capability.language.id)")
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                }
                Spacer()
                AvailabilityBadge(availability: availability)
            }
            if case .available(let descriptor) = availability {
                HStack(spacing: 14) {
                    LabeledContent("Engine", value: descriptor.engineVersion)
                    LabeledContent("Upstream", value: descriptor.upstreamVersion)
                }
                .font(.callout)
                .lineLimit(1)
            }
            FlowChips(chips: chips)
            if !capability.limitations.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(capability.limitations, id: \.self) { limitation in
                        Label(limitation, systemImage: "info.circle")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            if let engine, let show {
                Button("Show Examples", systemImage: "arrow.up.right") { show(engine) }
                    .buttonStyle(.glass)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular.tint((engine?.tint ?? .gray).opacity(0.08)), in: .rect(cornerRadius: 22))
    }

    private var chips: [Chip] {
        var chips = DiagramPlatform.allCases.filter { capability.platforms.contains($0) }.map { platform in
            Chip(text: platform.description, symbol: platform == .current ? "checkmark.circle.fill" : "circle",
                 highlighted: platform == .current)
        }
        chips += capability.outputs.map { Chip(text: $0.rawValue.uppercased(), symbol: "doc", highlighted: false) }
        chips.append(Chip(text: capability.sourceFormat == .json ? "JSON source" : "Text source",
                          symbol: capability.sourceFormat == .json ? "curlybraces" : "text.alignleft", highlighted: false))
        chips.append(Chip(text: capability.supportsDarkAppearance ? "Dark mode" : "Light only",
                          symbol: capability.supportsDarkAppearance ? "moon.fill" : "sun.max", highlighted: false))
        if let engine {
            chips.append(Chip(text: engine.appliesDocumentStyle ? "Follows themes" : "Own look",
                              symbol: engine.appliesDocumentStyle ? "paintbrush.pointed.fill" : "paintbrush.pointed",
                              highlighted: false))
        }
        return chips
    }
}

/// A capability as a chip.
struct Chip: Hashable {
    let text: String
    let symbol: String
    let highlighted: Bool
}

/// Chips that wrap onto as many lines as they need.
private struct FlowChips: View {
    let chips: [Chip]

    var body: some View {
        FlowLayout(spacing: 6) {
            ForEach(chips, id: \.self) { chip in
                Label(chip.text, systemImage: chip.symbol)
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .foregroundStyle(chip.highlighted ? Color.accentColor : .primary)
                    .background((chip.highlighted ? Color.accentColor : .secondary).opacity(0.12), in: .capsule)
            }
        }
    }
}

/// Whether this build draws a backend, and if not, why.
private struct AvailabilityBadge: View {
    let availability: BackendAvailability

    var body: some View {
        switch availability {
        case .available:
            Label("Linked", systemImage: "checkmark.seal.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.green)
        case .unavailable(let reason):
            Label("Not here", systemImage: "xmark.seal")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .help(reason.description)
        }
    }
}

/// Lays out its subviews in rows, wrapping where the width ends.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(for: subviews, width: proposal.width ?? .infinity)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(for: subviews, width: bounds.width) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func rows(for subviews: Subviews, width: CGFloat) -> [Row] {
        var rows: [Row] = []
        var row = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let needed = row.indices.isEmpty ? size.width : row.width + spacing + size.width
            if needed > width, !row.indices.isEmpty {
                rows.append(row)
                row = Row()
            }
            row.width = row.indices.isEmpty ? size.width : row.width + spacing + size.width
            row.height = max(row.height, size.height)
            row.indices.append(index)
        }
        if !row.indices.isEmpty { rows.append(row) }
        return rows
    }
}
