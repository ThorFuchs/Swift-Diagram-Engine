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
                Button("Catalogue") { model?.search = ""; model?.selection = .catalogue }
                    .keyboardShortcut("l", modifiers: [.command, .shift])
                Button("Advisor") { model?.search = ""; model?.selection = .advisor }
                    .keyboardShortcut("a", modifiers: [.command, .shift])
                Button("Playground") { model?.search = ""; model?.selection = .playground }
                    .keyboardShortcut("p", modifiers: [.command, .shift])
                Button("Your Data") { model?.search = ""; model?.selection = .dataset }
                    .keyboardShortcut("d", modifiers: [.command, .shift])
                Button("Diagram Types") { model?.search = ""; model?.enter(.types) }
                    .keyboardShortcut("k", modifiers: [.command, .shift])
                Button("Styles") { model?.search = ""; model?.selection = .styles }
                    .keyboardShortcut("y", modifiers: [.command, .shift])
                Button("Engine Room") { model?.search = ""; model?.selection = .engineRoom }
                    .keyboardShortcut("e", modifiers: [.command, .shift])
                Menu("Theme") {
                    Button {
                        model?.theme = nil
                    } label: {
                        if model?.theme == nil { Label("Engine Defaults", systemImage: "checkmark") } else { Text("Engine Defaults") }
                    }
                    .keyboardShortcut("0", modifiers: [.command, .option])
                    ForEach(Array((model?.projections.looks ?? []).enumerated()), id: \.element.theme) { index, look in
                        Button {
                            model?.theme = look.theme
                        } label: {
                            if model?.theme == look.theme { Label(look.title, systemImage: "checkmark") } else { Text(look.title) }
                        }
                        .keyboardShortcut(KeyEquivalent(Character(String(min(index + 1, 9)))), modifiers: [.command, .option])
                    }
                    if let model {
                        Divider()
                        ShapePicker(model: model)
                            .pickerStyle(.inline)
                    }
                }
                Button(model?.showsCards == false ? "Show Cards" : "Hide Cards") { model?.showsCards.toggle() }
                    .keyboardShortcut("i", modifiers: [.command, .option])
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
