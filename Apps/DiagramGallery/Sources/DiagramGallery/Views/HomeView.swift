import SwiftUI

/// The front page of Swift-Diagram-Engine's showcase: a diagram from each
/// engine on Liquid Glass over a slowly moving gradient, the numbers of the
/// gallery, and a tile per engine.
struct HomeView: View {
    @Bindable var model: GalleryModel
    @State private var index = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    /// The first showcase example of every engine.
    private var featured: [GalleryExample] {
        model.engines.compactMap { engine in
            let examples = model.catalogue.examples(of: engine)
            return examples.first { $0.tier == .showcase } ?? examples.first
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                header
                if !featured.isEmpty { hero }
                stats
                tiles
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 32)
            .frame(maxWidth: 1080)
            .frame(maxWidth: .infinity)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .background { AuroraBackground(tint: featured.isEmpty ? .blue : featured[index % featured.count].engine.tint).ignoresSafeArea() }
        .navigationTitle("Swift Diagram Engine")
        .task(id: reduceMotion) {
            guard !reduceMotion else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(7))
                guard !Task.isCancelled else { return }
                advance(1)
            }
        }
    }

    private var header: some View {
        VStack(spacing: 8) {
            Text("Diagrams, drawn natively.")
                .font(.system(size: 46, weight: .bold, design: .rounded))
                .multilineTextAlignment(.center)
            Text("\(model.engines.count) engines behind one Swift runtime: diagram languages, JSON charts and catalogue specimens, drawn as vector PDF on the device.")
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var hero: some View {
        let example = featured[index % featured.count]
        let key = model.key(for: example, darkAppearance: colorScheme == .dark)
        return VStack(spacing: 16) {
            DrawingView(key: key, store: model.store) { drawing in
                Page(paper: key.paper(darkAppearance: colorScheme == .dark), color: key.paperColor) {
                    PDFThumbnail(pdf: drawing.pdf)
                }
            }
            .frame(height: 360)
            .id(example.id)
            .transition(.blurReplace)
            HStack(spacing: 14) {
                Image(systemName: example.engine.symbol)
                    .font(.title2)
                    .foregroundStyle(example.engine.tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text(example.title).font(.headline)
                    Text("\(example.engine.title) · \(example.summary)")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .contentTransition(.opacity)
                Spacer()
                GlassEffectContainer(spacing: 8) {
                    HStack(spacing: 8) {
                        Button("Previous", systemImage: "chevron.backward") { advance(-1) }
                            .labelStyle(.iconOnly)
                            .buttonStyle(.glass)
                        Button("Show", systemImage: "arrow.up.right") { model.show(example) }
                            .buttonStyle(.glassProminent)
                        Button("Surprise Me", systemImage: "dice") {
                            if let example = model.surprise() { model.show(example) }
                        }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.glass)
                        .help("Open a showcase example of any engine at random")
                        Button("Next", systemImage: "chevron.forward") { advance(1) }
                            .labelStyle(.iconOnly)
                            .buttonStyle(.glass)
                    }
                }
            }
        }
        .padding(24)
        .glassEffect(.regular, in: .rect(cornerRadius: 32))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Featured diagram \(index % featured.count + 1) of \(featured.count)")
    }

    private func advance(_ step: Int) {
        guard !featured.isEmpty else { return }
        withAnimation(.smooth(duration: 0.7)) {
            index = (index + step + featured.count) % featured.count
        }
    }

    /// The engines a theme changes, as far as it reaches each.
    private var themed: [GalleryEngine] { model.engines.filter(\.takesThemes) }

    /// The types an engine of the gallery draws, from data or from its own source.
    private var drawnTypes: Int { model.types.all.count { $0.status == .document || $0.status == .source } }

    private var stats: some View {
        GlassEffectContainer(spacing: 14) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 14)], spacing: 14) {
                Stat(value: "\(model.engines.count)", label: "engines on this Mac", symbol: "cpu")
                Stat(value: "\(model.catalogue.allExamples.count)", label: "examples to explore", symbol: "square.grid.2x2")
                Stat(value: "\(model.types.all.count)", label: "diagram types, \(drawnTypes) of them drawn here", symbol: "square.stack.3d.up")
                Stat(value: "\(model.projections.looks.count)", label: "design-token themes, one switch for \(themed.count) engines", symbol: "paintpalette")
                Stat(value: "0", label: "network requests to draw", symbol: "wifi.slash")
            }
        }
    }

    private var tiles: some View {
        GlassEffectContainer(spacing: 16) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), spacing: 16)], spacing: 16) {
                Tile(title: "Catalogue", symbol: "square.grid.3x3", tint: .blue,
                     text: "All \(model.types.all.count) diagram types as drawings. Search them in your own words, filter by question, data or engine, and see them in every style.") {
                    model.selection = .catalogue
                }
                Tile(title: "Advisor", symbol: "sparkle.magnifyingglass", tint: .indigo,
                     text: "Say what you want to show. Apple's foundation models read the cards of the catalogue and recommend the diagrams that suit it.") {
                    model.selection = .advisor
                }
                Tile(title: "Playground", symbol: "pencil.and.scribble", tint: .orange,
                     text: "Write in any engine's language and watch it drawn as you type, with errors marked in the source.") {
                    model.selection = .playground
                }
                Tile(title: "Diagram Types", symbol: "square.stack.3d.up", tint: .cyan,
                     text: "Start from what you want to show: \(model.types.models.count) kinds of relation, their families and every type, with the examples of all engines side by side and the data each needs.") {
                    model.enter(.types)
                    model.selection = model.types.models.first.map { .model($0.id) }
                }
                Tile(title: "Your Data", symbol: "tablecells", tint: .green,
                     text: "Start from your own rows instead of an example: the catalogue says which specimens fit, and two views draw the data side by side.") {
                    model.selection = .dataset
                }
                Tile(title: "Styles", symbol: "paintpalette", tint: .purple,
                     text: "Pick a design-token theme and watch \(themed.count) engines take it on, all over the gallery: \(themed.map(\.title).formatted(.list(type: .and))).") {
                    model.selection = .styles
                }
                Tile(title: "Engine Room", symbol: "gauge.with.dots.needle.67percent", tint: .gray,
                     text: "Every backend with its versions, platforms, outputs and limits, and the runtime's renders, joins and cache hits, live.") {
                    model.selection = .engineRoom
                }
                ForEach(model.engines) { engine in
                    Tile(title: engine.title, symbol: engine.symbol, tint: engine.tint,
                         text: "\(engine.tagline) \(model.catalogue.examples(of: engine).count) examples.") {
                        model.selection = .engine(engine)
                    }
                }
            }
        }
    }
}

/// One number on glass.
private struct Stat: View {
    let value: String
    let label: String
    let symbol: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.title2)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.tint)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(value).font(.title2.weight(.semibold)).monospacedDigit()
                Text(label).font(.callout).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .glassEffect(.regular, in: .rect(cornerRadius: 22))
    }
}

/// A way into the gallery: an interactive glass card.
private struct Tile: View {
    let title: String
    let symbol: String
    let tint: Color
    let text: String
    let action: () -> Void
    @State private var bounce = false

    var body: some View {
        Button {
            bounce.toggle()
            withAnimation(.smooth) { action() }
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: symbol)
                    .font(.largeTitle)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(tint)
                    .symbolEffect(.bounce, value: bounce)
                Text(title).font(.title3.weight(.semibold))
                Text(text)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
            .padding(20)
            .contentShape(.rect(cornerRadius: 26))
            .glassEffect(.regular.tint(tint.opacity(0.12)).interactive(), in: .rect(cornerRadius: 26))
        }
        .buttonStyle(.plain)
    }
}

/// A slowly drifting mesh gradient in the engine's colour that gives the
/// glass something to refract.
struct AuroraBackground: View {
    var tint: Color = .blue
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { context in
            MeshGradient(width: 3, height: 3, points: Self.points(at: context.date), colors: colors)
        }
        .animation(.smooth(duration: 1.2), value: tint)
    }

    /// The corners stay put; the edges and the centre drift on slow, unrelated cycles.
    private static func points(at date: Date) -> [SIMD2<Float>] {
        let t = Float(date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600))
        let top = SIMD2<Float>(0.5 + 0.2 * sin(t * 0.23), 0)
        let left = SIMD2<Float>(0, 0.5 + 0.2 * cos(t * 0.19))
        let centre = SIMD2<Float>(0.5 + 0.18 * sin(t * 0.31), 0.5 + 0.18 * cos(t * 0.27))
        let right = SIMD2<Float>(1, 0.5 + 0.2 * sin(t * 0.21))
        let bottom = SIMD2<Float>(0.5 + 0.2 * cos(t * 0.17), 1)
        return [SIMD2(0, 0), top, SIMD2(1, 0), left, centre, right, SIMD2(0, 1), bottom, SIMD2(1, 1)]
    }

    private var colors: [Color] {
        let palette: [Color] = [tint, .indigo, .teal, .purple, tint, .cyan, .mint, .blue, tint]
        return palette.map { $0.opacity(colorScheme == .dark ? 0.45 : 0.28) }
    }
}
