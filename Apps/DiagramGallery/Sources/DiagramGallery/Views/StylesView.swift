import SwiftUI
import Diagrams

/// The middle column of Styles: each engine's own look, and the
/// design-token themes the engine resolves into a document style.
struct StyleList: View {
    @Bindable var model: GalleryModel
    @Environment(\.showsOneColumn) private var showsOneColumn

    var body: some View {
        List(selection: model.rowSelection(inOneColumn: showsOneColumn, get: { model.theme ?? StyleList.ownLook },
                                           set: { choice in
                                               withAnimation(.smooth) { model.theme = choice == StyleList.ownLook ? nil : choice }
                                           })) {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Engine Defaults").font(.headline)
                    Text("Every engine draws in its own look and follows the appearance of the system.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
                .tag(StyleList.ownLook)
                ForEach(model.projections.looks) { look in
                    ThemeRow(look: look)
                        .tag(look.theme)
                }
            } header: {
                Text("Document style")
            } footer: {
                Text("A theme from Swift-Styles, resolved by the engine into one document style. Every request of the gallery carries it, so the examples, the playground and the home page draw with it too.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Styles")
        .navigationSubtitle(model.look?.title ?? "Engine defaults")
    }

    /// The tag of the row without a theme.
    static let ownLook = "\u{0}own"
}

/// A theme in the list: its name, its type and its palette.
private struct ThemeRow: View {
    let look: DocumentLook

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(look.title).font(.headline)
                Spacer()
                Image(systemName: look.isDark ? "moon.fill" : "sun.max.fill")
                    .foregroundStyle(.secondary)
                    .help(look.isDark ? "A dark theme" : "A light theme")
            }
            Text("\(look.roles.fontFamily) · \(look.roles.fontSize, format: .number.precision(.fractionLength(0...1))) px")
                .font(.caption)
                .foregroundStyle(.secondary)
            PaletteStrip(colors: look.palette, height: 12)
        }
        .padding(.vertical, 4)
    }
}

/// The palette of a theme as joined swatches.
struct PaletteStrip: View {
    let colors: [Color]
    var height: CGFloat = 18

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(colors.enumerated()), id: \.offset) { _, color in
                Rectangle().fill(color)
            }
        }
        .frame(height: height)
        .clipShape(.rect(cornerRadius: height / 3))
        .accessibilityHidden(true)
    }
}

/// Styles: the chosen theme's tokens, and every engine's starter drawn with
/// them side by side. Engines that apply the document style take on the
/// theme; the others keep their own look, and say so.
struct StyleDetail: View {
    @Bindable var model: GalleryModel
    @Environment(\.showsOneColumn) private var showsOneColumn

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let look = model.look {
                    TokenCard(look: look)
                } else {
                    intro
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 16)], spacing: 16) {
                    ForEach(model.engines) { engine in
                        StyledTile(model: model, engine: engine)
                    }
                }
            }
            .padding(20)
        }
        .background { AuroraBackground(tint: model.look?.palette.first ?? .purple).ignoresSafeArea() }
        .navigationTitle(model.look.map { "\($0.title) Theme" } ?? "Engine Defaults")
        .navigationSubtitle("\(model.engines.filter(\.takesThemes).count) of \(model.engines.count) engines take on a theme")
        .toolbar {
            if showsOneColumn {
                ToolbarItem(placement: .primaryAction) { ThemeMenu(model: model) }
            } else {
                ToolbarItem(placement: .primaryAction) {
                    ThemePicker(model: model)
                }
                ToolbarItem(placement: .primaryAction) {
                    ShapePicker(model: model)
                        .pickerStyle(.segmented)
                        .disabled(model.look == nil)
                }
            }
        }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("One theme for every engine", systemImage: "paintbrush.pointed")
                .font(.title2.weight(.semibold))
            Text("Choose a theme and the engine turns its design tokens into fonts, ink, lines, background and a palette. Mermaid, PlantUML, Graphviz, Vega-Lite, ECharts and G2 apply it as a document style, the engine writes it into Plot and temporal sources, and composition draws the matching look of its own, in this page and everywhere else in the gallery.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
    }
}

/// The theme picker of the toolbar: engine defaults or one of the themes.
struct ThemePicker: View {
    @Bindable var model: GalleryModel

    var body: some View {
        Picker("Theme", selection: $model.theme.animation(.smooth)) {
            Text("Engine Defaults").tag(String?.none)
            ForEach(model.projections.looks) { look in
                Text(look.title).tag(String?.some(look.theme))
            }
        }
        .pickerStyle(.segmented)
        .help("The design-token theme the whole gallery draws with")
    }
}

/// Rounded marks with small gaps and light gradients, or the classic look with square corners.
struct ShapePicker: View {
    @Bindable var model: GalleryModel

    var body: some View {
        Picker("Look", selection: $model.isClassic.animation(.smooth)) {
            Text("Rounded").tag(false)
            Text("Classic").tag(true)
        }
        .help("The look of every theme: rounded corners, small gaps and light gradients, or square corners and flat colours")
    }
}

/// The theme as a compact toolbar menu; a page that draws one engine says how far the theme reaches it.
struct ThemeMenu: View {
    @Bindable var model: GalleryModel
    var engine: GalleryEngine?

    var body: some View {
        Menu("Theme", systemImage: model.look == nil ? "paintpalette" : "paintpalette.fill") {
            Picker("Theme", selection: $model.theme.animation(.smooth)) {
                Text("Engine Defaults").tag(String?.none)
                ForEach(model.projections.looks) { look in
                    Text(look.title).tag(String?.some(look.theme))
                }
            }
            .pickerStyle(.inline)
            Divider()
            ShapePicker(model: model)
                .pickerStyle(.inline)
                .disabled(model.look == nil && engine != nil)
            if let engine {
                Divider()
                Text("\(engine.title): \(engine.themeReach.title)")
            }
        }
        .help("The design-token theme the gallery draws with."
            + (engine.map { " \($0.title): \($0.themeReach.explanation)" } ?? ""))
    }
}

/// The resolved roles of a theme, as the engine hands them to every adapter.
private struct TokenCard: View {
    let look: DocumentLook

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(look.title)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                Text(look.isDark ? "Dark theme" : "Light theme")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            Text("Aa Bb 0123 — \(look.roles.fontFamily)")
                .font(.custom(look.roles.fontFamily, size: 20))
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .foregroundStyle(Color(hex: look.roles.labelColor) ?? Color.primary)
                .background(look.background, in: .rect(cornerRadius: 12))
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], alignment: .leading, spacing: 10) {
                Token(name: "Font", value: look.roles.fontFamily)
                Token(name: "Size", value: "\(Self.number(look.roles.fontSize)) px · \(Self.number(look.style.fontSize ?? 0)) pt")
                Token(name: "Weight", value: "\(look.roles.fontWeight)")
                Token(name: "Stroke", value: "\(Self.number(look.roles.strokeWidth)) px")
                Token(name: "Ink", value: look.roles.labelColor, swatch: Color(hex: look.roles.labelColor))
                Token(name: "Background", value: look.roles.background, swatch: Color(hex: look.roles.background))
                Token(name: "Lines", value: look.roles.stroke, swatch: Color(hex: look.roles.stroke))
                Token(name: "Area", value: look.roles.areaFill, swatch: Color(hex: look.roles.areaFill))
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Palette · \(look.palette.count) colours").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                PaletteStrip(colors: look.palette, height: 26)
            }
        }
        .padding(20)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
    }

    static func number(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)))
    }
}

/// One resolved role.
private struct Token: View {
    let name: String
    let value: String
    var swatch: Color?

    var body: some View {
        HStack(spacing: 8) {
            if let swatch {
                RoundedRectangle(cornerRadius: 5)
                    .fill(swatch)
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(.secondary.opacity(0.4)))
                    .frame(width: 22, height: 22)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(name).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                Text(value).font(.callout.monospaced()).lineLimit(1).truncationMode(.middle)
            }
        }
        .textSelection(.enabled)
    }
}

/// One engine's starter under the chosen theme.
private struct StyledTile: View {
    let model: GalleryModel
    let engine: GalleryEngine
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let key = DrawingKey(engine: engine, source: engine.starter, darkAppearance: colorScheme == .dark, look: model.look)
        let paper = key.paper(darkAppearance: colorScheme == .dark)
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(engine.title, systemImage: engine.symbol)
                    .font(.headline)
                    .foregroundStyle(engine.tint)
                Spacer()
                if model.look != nil {
                    ReachBadge(reach: engine.themeReach)
                }
            }
            DrawingView(key: key, store: model.store) { drawing in
                Page(paper: paper, color: key.paperColor) {
                    PDFThumbnail(pdf: drawing.pdf)
                }
            }
            .frame(height: 220)
            .frame(maxWidth: .infinity)
        }
        .padding(14)
        .glassEffect(.regular, in: .rect(cornerRadius: 18))
        .contextMenu {
            Button("Open in Playground", systemImage: "pencil.and.scribble") {
                model.openInPlayground(engine.starter, engine: engine)
            }
        }
    }
}

extension Color {
    /// A colour from `#rrggbb` or `#rrggbbaa`, as the design tokens write them.
    init?(hex: String) {
        guard let color = DiagramColor(hex: hex) else { return nil }
        self.init(diagram: color)
    }
}
