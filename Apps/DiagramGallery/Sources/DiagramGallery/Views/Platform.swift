import SwiftUI

extension EnvironmentValues {
    /// Whether the window is as narrow as on an iPhone and shows one column at a time. A column of a
    /// wide split view can report a compact size class of its own, so ``GalleryView`` sets this once.
    @Entry var showsOneColumn = false
}

extension CGFloat {
    /// The least width of a wide tile. The smallest iPhone leaves less room than a Mac window.
    #if os(macOS)
    static let wideTile: CGFloat = 360
    #else
    static let wideTile: CGFloat = 320
    #endif
}

extension View {
    /// The size of a popover. On an iPhone it becomes a sheet and takes the width of the screen.
    @ViewBuilder func popoverSize(width: CGFloat, height: CGFloat? = nil) -> some View {
        #if os(macOS)
        frame(width: width, height: height)
        #else
        frame(idealWidth: width, maxWidth: .infinity, idealHeight: height, maxHeight: height == nil ? nil : .infinity)
            .presentationDetents([.medium, .large])
        #endif
    }

    /// A picker as segments, or as a menu where a toolbar has no room for them.
    @ViewBuilder func toolbarPicker(asMenu: Bool) -> some View {
        if asMenu { pickerStyle(.menu) } else { pickerStyle(.segmented) }
    }
}

extension GalleryModel {
    /// The selection of a list in the middle column.
    ///
    /// A single column goes on to the page as soon as its list has a selected row, and clears the selection on
    /// the way back. So the list shows none there, keeps the last choice, and every tap opens the page.
    func rowSelection<Row: Hashable>(inOneColumn: Bool, get: @escaping @MainActor () -> Row?,
                                     set: @escaping @MainActor (Row?) -> Void) -> Binding<Row?> {
        guard inOneColumn else { return Binding(get: get, set: set) }
        return Binding(get: { nil }, set: { row in
            guard let row else { return }
            set(row)
            self.leaveControls()
        })
    }
}

/// What a file dialog is open for.
enum FileKind {
    /// A diagram source, for the playground.
    case diagram
    /// A JSON file of rows, for Your Data.
    case data
}

/// The gallery's one Open dialog, and what goes wrong when a file is read.
struct FileOpening: ViewModifier {
    @Bindable var model: GalleryModel
    @State private var problem: String?

    func body(content: Content) -> some View {
        content
            .fileImporter(isPresented: $model.opensFile,
                          allowedContentTypes: model.fileKind == .data ? [.json] : GalleryEngine.openableTypes) { result in
                do {
                    let url = try result.get()
                    switch model.fileKind {
                    case .diagram: try model.open(url)
                    case .data: try model.workbench.open(url)
                    }
                } catch {
                    problem = (error as? DrawingFailure)?.message ?? error.localizedDescription
                }
            }
            .fileDialogMessage(model.fileKind == .data
                ? "A JSON array of rows; a context.json next to it is read too"
                : "Mermaid, PlantUML, DOT, or a Vega-Lite, ECharts or G2 JSON file")
            .alert("The file could not be opened", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
                Button("OK") {}
            } message: {
                Text(problem ?? "")
            }
    }
}
