import SwiftUI
import DiagramProfiles

/// A type's card from Swift-Diagram-Catalog: what the diagram says, how to
/// read it, what it hides, and which type serves another need better.
struct ProfileCard: View {
    let model: GalleryModel
    let card: DiagramCard
    let preparation: Preparation?

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Label("What It Says", systemImage: "text.book.closed").font(.headline)
                ForEach(card.answers, id: \.self) { Text($0).font(.title3) }
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 24, alignment: .topLeading)],
                      alignment: .leading, spacing: 18) {
                part("How to read it", symbol: "eyeglasses", [card.reading])
                part("Shows well", symbol: "eye", card.emphasizes)
                part("Hides", symbol: "eye.slash", card.hides)
                part("Can mislead by", symbol: "exclamationmark.triangle", card.misuse)
                part("Typical use", symbol: "lightbulb", [card.example])
                part("Caption to fill in", symbol: "text.below.photo", [card.caption])
                if let line = Self.line(preparation) {
                    part("Before drawing", symbol: "function", [line])
                }
            }
            if !card.notFor.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Take another type to", systemImage: "arrow.triangle.branch").font(.subheadline.weight(.semibold))
                    ForEach(card.notFor, id: \.self) { mismatch in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(mismatch.need).font(.callout)
                            if let type = mismatch.instead.flatMap({ model.types.type($0.description) }) {
                                TypeLink(model: model, type: type)
                            }
                        }
                    }
                }
            }
            let related = card.related.compactMap { model.types.type($0.description) }
            if !related.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Related", systemImage: "link").font(.subheadline.weight(.semibold))
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 8, alignment: .leading)],
                              alignment: .leading, spacing: 8) {
                        ForEach(related) { TypeLink(model: model, type: $0) }
                    }
                }
            }
        }
        .textSelection(.enabled)
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 18))
    }

    private func part(_ title: String, symbol: String, _ lines: [String]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: symbol).font(.subheadline.weight(.semibold))
            ForEach(lines, id: \.self) { line in
                Text(line)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// What has to be computed and who does it; nil where there is nothing to compute.
    static func line(_ preparation: Preparation?) -> String? {
        guard let preparation, let by = preparation.by else { return nil }
        let work = preparation.operations.isEmpty ? (preparation.note ?? "\(preparation.kind.rawValue.capitalized) work")
            : preparation.operations.formatted(.list(type: .and))
        let title = work.prefix(1).uppercased() + work.dropFirst()
        return switch by {
        case .caller: "\(title): your rows hold the result already."
        case .drawing: "\(title): the drawing does it from raw rows."
        }
    }
}

/// The name of a type that opens it.
struct TypeLink: View {
    let model: GalleryModel
    let type: DiagramTypes.Kind

    var body: some View {
        Button(type.name, systemImage: "arrow.right.circle") {
            withAnimation(.smooth) { model.open(type) }
        }
        .buttonStyle(.glass)
        .controlSize(.small)
        .help(type.purpose)
    }
}

/// The same diagram in every look. Choosing one sets it for the whole gallery.
struct LookStrip: View {
    @Bindable var model: GalleryModel
    let type: DiagramTypes.Kind

    private struct Choice: Identifiable {
        let look: DocumentLook
        let isClassic: Bool
        var id: String { "\(look.theme) \(isClassic)" }
        var title: String { "\(look.title), \(isClassic ? "classic" : "rounded")" }
    }

    private var choices: [Choice] {
        [false, true].flatMap { classic in
            model.projections.themes.compactMap { theme in
                model.projections.look(theme, isClassic: classic).map { Choice(look: $0, isClassic: classic) }
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Styles", systemImage: "paintpalette").font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 12)], spacing: 12) {
                ForEach(choices) { choice in
                    let chosen = model.documentTheme == choice.look.theme && model.isClassic == choice.isClassic
                    Button {
                        withAnimation(.smooth) {
                            model.theme = choice.look.theme
                            model.isClassic = choice.isClassic
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            TypeDrawing(model: model, type: type, theme: choice.look.theme, isClassic: choice.isClassic)
                                .frame(height: 110)
                                .overlay {
                                    RoundedRectangle(cornerRadius: 12)
                                        .strokeBorder(chosen ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary), lineWidth: chosen ? 3 : 1)
                                }
                            Text(choice.title).font(.callout.weight(chosen ? .semibold : .regular))
                            PaletteStrip(colors: choice.look.palette, height: 8)
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(choice.title)
                    .accessibilityAddTraits(chosen ? .isSelected : [])
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 18))
    }
}
