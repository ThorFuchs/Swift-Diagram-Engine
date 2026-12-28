import SwiftUI
import DiagramAdvisor
#if os(iOS)
import VectorKit
#endif

/// The front page of Swift-Diagram-Engine's showcase: the engine's banner, a
/// diagram from each engine on Liquid Glass, the numbers of the gallery, and a
/// tile per engine. It stands on the system background in the engine's green, so
/// that the drawings are the only other colour.
struct HomeView: View {
    @Bindable var model: GalleryModel
    @State private var index = 0
    @State private var width: CGFloat = 0
    @Environment(\.showsOneColumn) private var showsOneColumn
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
            VStack(spacing: 24) {
                masthead
                if !featured.isEmpty { hero }
                stats
                tiles
            }
            .padding(.horizontal, showsOneColumn ? 16 : 28)
            .padding(.vertical, 32)
            .frame(maxWidth: 1080)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .frame(maxWidth: .infinity)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .tint(accent)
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

    /// The green of the banner and the documentation site: `--accent` in Docs/Site/site.css.
    private var accent: Color {
        colorScheme == .dark ? Color(red: 129 / 255, green: 228 / 255, blue: 192 / 255)
                             : Color(red: 8 / 255, green: 101 / 255, blue: 80 / 255)
    }

    /// The links lie on the free lower edge of the banner while it is tall enough for them.
    private var linksOnBanner: Bool { width >= 860 }

    private var masthead: some View {
        VStack(spacing: 18) {
            Banner(dark: colorScheme == .dark)
                .overlay(alignment: .bottomLeading) {
                    if linksOnBanner { links.padding(.leading, 46).padding(.bottom, 26) }
                }
            Text("\(model.engines.count) engines behind one Swift runtime: diagram languages, JSON charts and catalogue specimens, drawn as vector PDF on the device.")
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 640)
            if !linksOnBanner { links }
        }
    }

    private var links: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 12) {
                if let site = URL(string: "https://thorfuchs.github.io/Swift-Diagram-Engine/") {
                    Link(destination: site) { Label("Documentation", systemImage: "book") }
                }
                if let repository = URL(string: "https://github.com/ThorFuchs/Swift-Diagram-Engine") {
                    Link(destination: repository) { Label("GitHub", systemImage: "arrow.up.right.square") }
                }
            }
            .buttonStyle(.glass)
            .controlSize(.large)
        }
        .tint(nil) // A tint fills glass buttons with its colour.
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
            if linksOnBanner {
                HStack(spacing: 14) {
                    caption(of: example)
                    Spacer()
                    controls(for: example)
                }
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    caption(of: example)
                    controls(for: example).frame(maxWidth: .infinity)
                }
            }
        }
        .padding(24)
        .glassEffect(.regular, in: .rect(cornerRadius: 32))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Featured diagram \(index % featured.count + 1) of \(featured.count)")
    }

    private func caption(of example: GalleryExample) -> some View {
        HStack(spacing: 14) {
            Image(systemName: example.engine.symbol)
                .font(.title2)
                .foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(example.title).font(.headline)
                Text("\(example.engine.title) · \(example.summary)")
                    .font(.callout)
                    .foregroundStyle(Color.onGlass)
                    .lineLimit(1)
            }
            .contentTransition(.opacity)
        }
    }

    /// Only Show carries the accent; a tint would fill the other glass buttons too.
    private func controls(for example: GalleryExample) -> some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 8) {
                Button("Previous", systemImage: "chevron.backward") { advance(-1) }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .tint(nil)
                Button("Show", systemImage: "arrow.up.right") { model.show(example) }
                    .buttonStyle(.glassProminent)
                Button("Surprise Me", systemImage: "dice") {
                    if let example = model.surprise() { model.show(example) }
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.glass)
                .tint(nil)
                .help("Open a showcase example of any engine at random")
                Button("Next", systemImage: "chevron.forward") { advance(1) }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .tint(nil)
            }
            .fixedSize()
        }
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
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 14)], spacing: 14) {
            Stat(value: "\(model.engines.count)", label: "engines on \(Device.this)", symbol: "cpu")
            Stat(value: "\(model.catalogue.allExamples.count)", label: "examples to explore", symbol: "square.grid.2x2")
            Stat(value: "\(model.types.all.count)", label: drawnTypes == model.types.all.count ? "diagram types, all drawn here" : "diagram types, \(drawnTypes) of them drawn here", symbol: "square.stack.3d.up")
            Stat(value: "\(model.projections.looks.count)", label: "design-token themes, one switch for \(themed.count) engines", symbol: "paintpalette")
            Stat(value: "0", label: "network requests to draw", symbol: "wifi.slash")
        }
    }

    private var tiles: some View {
        GlassEffectContainer(spacing: 16) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), spacing: 16)], spacing: 16) {
                Tile(title: "Catalogue", symbol: "square.grid.3x3",
                     text: "All \(model.types.all.count) diagram types as drawings. Search them in your own words, filter by question, data or engine, and see them in every style.") {
                    model.selection = .catalogue
                }
                Tile(title: "Advisor", symbol: "sparkle.magnifyingglass",
                     text: "Say what you want to show. Apple's foundation models read the cards of the catalogue and recommend the diagrams that suit it.") {
                    model.selection = .advisor
                }
                Tile(title: "Playground", symbol: "pencil.and.scribble",
                     text: "Write in any engine's language and watch it drawn as you type, with errors marked in the source.") {
                    model.selection = .playground
                }
                Tile(title: "Diagram Types", symbol: "square.stack.3d.up",
                     text: "Start from what you want to show: \(model.types.models.count) kinds of relation, their families and every type, with the examples of all engines side by side and the data each needs.") {
                    model.enter(.types)
                    model.selection = model.types.models.first.map { .model($0.id) }
                }
                Tile(title: "Your Data", symbol: "tablecells",
                     text: "Start from your own rows instead of an example: the catalogue says which specimens fit, and two views draw the data side by side.") {
                    model.selection = .dataset
                }
                Tile(title: "Styles", symbol: "paintpalette",
                     text: "Pick a design-token theme and watch \(themed.count) engines take it on, all over the gallery.") {
                    model.selection = .styles
                }
                Tile(title: "Engine Room", symbol: "gauge.with.dots.needle.67percent",
                     text: "Every backend with its versions, platforms, outputs and limits, and the runtime's renders, joins and cache hits, live.") {
                    model.selection = .engineRoom
                }
                ForEach(model.engines) { engine in
                    Tile(title: engine.title, symbol: engine.symbol,
                         text: "\(engine.tagline) \(model.catalogue.examples(of: engine).count) examples.") {
                        model.selection = .engine(engine)
                    }
                }
            }
        }
    }
}

/// The banner of the engine's README, light or dark.
struct Banner: View {
    let dark: Bool

    var body: some View {
        if let image = dark ? Self.darkImage : Self.lightImage {
            image
                .aspectRatio(1600 / 540, contentMode: .fit)
                .clipShape(.rect(cornerRadius: 28, style: .continuous))
                .accessibilityLabel("Swift Diagram Engine")
                .accessibilityAddTraits(.isHeader)
        }
    }

    static let lightImage = image("light")
    static let darkImage = image("dark")

    /// A copy of the file of the same name in Docs/Identity/compact.
    nonisolated static func url(_ name: String) -> URL? {
        Bundle.module.url(forResource: name, withExtension: "svg", subdirectory: "Banner")
    }

    #if os(macOS)
    private static func image(_ name: String) -> VectorPicture? {
        url(name).flatMap(NSImage.init(contentsOf:)).map(VectorPicture.init)
    }
    #else
    private static func image(_ name: String) -> VectorPicture? {
        guard let url = url(name), let svg = try? String(contentsOf: url, encoding: .utf8),
              let pdf = try? VectorRenderer().pdf(from: svg) else { return nil }
        return VectorPicture(pdf: pdf.data)
    }
    #endif
}

private extension Color {
    /// Secondary text on glass, where the system's secondary style falls below a contrast of 4.5 to 1.
    static let onGlass = Color.primary.opacity(0.72)
}

/// One number. It does nothing when clicked, so it isn't on glass.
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
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}

/// A way into the gallery: an interactive glass card.
private struct Tile: View {
    let title: String
    let symbol: String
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
                    .foregroundStyle(.tint)
                    .symbolEffect(.bounce, value: bounce)
                Text(title).font(.title3.weight(.semibold))
                Text(text)
                    .font(.callout)
                    .foregroundStyle(Color.onGlass)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
            .padding(20)
            .contentShape(.rect(cornerRadius: 26))
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 26))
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
