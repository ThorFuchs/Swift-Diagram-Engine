import AppKit
import DiagramAdvisor
import Foundation
import SwiftUI
import Testing
@testable import DiagramGallery

/// Pictures of the gallery's pages, for a look at a change without a Mac at
/// hand: `DIAGRAM_GALLERY_PAGES=<folder> swift test --filter PagePictureTests`.
/// CI keeps them as the artifact `gallery-pages`.
@Suite("Page pictures", .enabled(if: ProcessInfo.processInfo.environment["DIAGRAM_GALLERY_PAGES"] != nil), .serialized)
@MainActor struct PagePictureTests {
    private struct SampleModel: AdvisorModel {
        let name = "Sample Answer"
        let contextSize = 32768

        func choose(_ prompt: AdvisorPrompt, count: ClosedRange<Int>) async throws -> [String] {
            ["treemap", "icicle", "tidy-tree", "stacked-absolute-column"]
        }

        func recommend(_ prompt: AdvisorPrompt) async throws -> AdvisorAnswer {
            AdvisorAnswer(choices: [
                .init(id: "treemap", reason: "The area of each rectangle shows how much of the budget an item takes, even with hundreds of items.",
                      data: "Each item with the item it belongs to, and the amount as the value.",
                      caution: "Similar amounts are hard to compare by area."),
                .init(id: "icicle", reason: "Shows the levels of the budget more clearly.",
                      data: "The same rows, with one level per row of the drawing.", caution: "Small items have no room for a name."),
            ], question: "How many levels does your budget have?")
        }
    }

    /// - Parameter drawings: how many drawings of types the page needs before the picture is taken.
    private func save(_ view: some View, as name: String, size: CGSize, drawings: Int = 0, in model: GalleryModel) async throws {
        let folder = URL(filePath: try #require(ProcessInfo.processInfo.environment["DIAGRAM_GALLERY_PAGES"]))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let host = NSHostingView(rootView: view.frame(width: size.width, height: size.height))
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: [.titled, .fullSizeContentView],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.orderFrontRegardless()
        defer { window.close() }
        let start = ContinuousClock.now
        while model.typeDrawings.states.count < drawings, start.duration(to: .now) < .seconds(240) {
            try await Task.sleep(for: .milliseconds(200))
        }
        print("\(name): \(model.typeDrawings.states.count) drawings after \(start.duration(to: .now))")
        #expect(model.typeDrawings.states.count >= drawings, "\(name)")
        // Whatever else the page draws, and the tiles' transition.
        try await Task.sleep(for: .seconds(8))
        host.layoutSubtreeIfNeeded()
        let picture = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: picture)
        try #require(picture.representation(using: .png, properties: [:])).write(to: folder.appending(path: "\(name).png"))
    }

    @Test func pages() async throws {
        let model = GalleryModel()
        await model.loadKnowledge()
        for scheme in [ColorScheme.light, .dark] {
            try await save(HomeView(model: model).environment(\.colorScheme, scheme), as: "home-\(scheme)", size: CGSize(width: 1100, height: 1500), in: model)
        }
        try await save(CatalogueWall(model: model), as: "catalogue", size: CGSize(width: 1100, height: 1000), drawings: 16, in: model)
        try await save(CatalogueFilters(model: model), as: "catalogue-filters", size: CGSize(width: 320, height: 1100), in: model)
        let type = try #require(model.types.type("trees/hierarchy-layout/treemap"))
        try await save(TypeDetail(model: model, type: type), as: "type", size: CGSize(width: 1100, height: 2300), drawings: model.typeDrawings.states.count + 4, in: model)
        model.advisor.request = "What does our budget consist of, with all items below?"
        model.advisor.ask(try #require(model.knowledge), models: [SampleModel()])
        await model.advisor.finish()
        try await save(AdvisorDetail(model: model, desk: model.advisor), as: "advisor", size: CGSize(width: 1100, height: 1100), in: model)
        try await save(AdvisorPanel(model: model, desk: model.advisor), as: "advisor-panel", size: CGSize(width: 340, height: 900), in: model)
    }
}
