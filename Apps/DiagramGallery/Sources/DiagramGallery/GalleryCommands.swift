import SwiftUI
import AppKit

/// The gallery's menus: Open, the playground, the home page and one
/// shortcut per engine.
public struct GalleryCommands: Commands {
    @FocusedValue(\.galleryModel) private var model

    public init() {}

    public var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Open…") { open() }
                .keyboardShortcut("o", modifiers: .command)
                .disabled(model == nil)
        }
        CommandGroup(after: .sidebar) {
            Group {
                Button("Home") { model?.search = ""; model?.selection = .home }
                    .keyboardShortcut("h", modifiers: [.command, .shift])
                Button("Playground") { model?.search = ""; model?.selection = .playground }
                    .keyboardShortcut("p", modifiers: [.command, .shift])
                Button("Projections") { model?.search = ""; model?.selection = .projections }
                    .keyboardShortcut("k", modifiers: [.command, .shift])
                Divider()
                // ⌘1 to ⌘9 go to the first nine engines; the rest have no shortcut.
                ForEach(Array(GalleryEngine.available.enumerated()), id: \.element) { index, engine in
                    if index < 9 {
                        Button(engine.title) { model?.search = ""; model?.selection = .engine(engine) }
                            .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: .command)
                    } else {
                        Button(engine.title) { model?.search = ""; model?.selection = .engine(engine) }
                    }
                }
            }
            .disabled(model == nil)
        }
    }

    @MainActor private func open() {
        guard let model, let url = Export.chooseFile() else { return }
        do { try model.open(url) } catch { NSAlert(error: error).runModal() }
    }
}
