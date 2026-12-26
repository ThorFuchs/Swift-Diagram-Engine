import SwiftUI

/// A diagram type's drawing in a look: the gallery's own, or a given one.
struct TypeDrawing: View {
    let model: GalleryModel
    let type: DiagramTypes.Kind
    var theme: String?
    var isClassic: Bool?

    private var key: TypeDrawingKey {
        TypeDrawingKey(type: type.id, theme: theme ?? model.documentTheme, isClassic: isClassic ?? model.isClassic)
    }

    var body: some View {
        let key = self.key
        let paper = model.projections.look(key.theme, isClassic: key.isClassic)?.background ?? .white
        ZStack {
            RoundedRectangle(cornerRadius: 12).fill(paper)
            switch model.typeDrawings.states[key] {
            case .drawn(let drawing):
                PDFThumbnail(pdf: drawing.pdf)
                    .padding(8)
                    .transition(.opacity)
            case .failed(let failure):
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(.secondary)
                    .help(failure.message)
                    .accessibilityLabel("Doesn't draw: \(failure.message)")
            case nil:
                ProgressView().controlSize(.small)
            }
        }
        .task(id: key) { await model.typeDrawings.load(key, of: type, in: model.projections) }
    }
}

/// A diagram type as a tile: its drawing, its name and what it is for.
struct TypeTile: View {
    let model: GalleryModel
    let type: DiagramTypes.Kind
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                TypeDrawing(model: model, type: type)
                    .frame(height: 150)
                VStack(alignment: .leading, spacing: 2) {
                    Text(type.name)
                        .font(.headline)
                        .lineLimit(1)
                    Text(type.purpose)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                        .lineLimit(2, reservesSpace: true)
                }
                .padding(.horizontal, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .contentShape(.rect(cornerRadius: 18))
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 18))
        }
        .buttonStyle(.plain)
        .help(type.purpose)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(type.name)
        .accessibilityHint(type.purpose)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, action)
    }
}

/// A type opened on the catalogue or advisor page, with the way back.
struct OpenedType: View {
    let model: GalleryModel
    let item: SidebarItem
    let type: DiagramTypes.Kind
    let back: String

    var body: some View {
        TypeDetail(model: model, type: type)
            .id(type.id)
            .toolbar {
                ToolbarItem(placement: .navigation) {
                    Button(back, systemImage: "chevron.backward") {
                        withAnimation(.smooth) { model.select(nil, in: item) }
                    }
                    .help("Back to \(back)")
                }
            }
    }
}
