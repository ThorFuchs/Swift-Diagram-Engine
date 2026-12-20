import Foundation
import Testing
import DiagramCatalog
import DiagramProjection
@testable import DiagramGallery

@Suite("Your Data")
@MainActor
struct DatasetWorkbenchTests {
    @Test func startsEmptyWithoutSampleValues() {
        let workbench = DatasetWorkbench()
        #expect(workbench.isEmpty)
        #expect(workbench.dataText.isEmpty && workbench.contextText.isEmpty)
        #expect(workbench.origin == nil)
    }

    @Test func theSampleFitsGroupedAndAsksAboutTheStack() throws {
        let workbench = DatasetWorkbench()
        workbench.loadSample()
        #expect(!workbench.dataText.isEmpty && !workbench.contextText.isEmpty)
        let projector = try Projector.bundled()
        let selection = try #require(workbench.selection(projector: projector))
        let grouped = try #require(selection.candidate(ProfileSelector("keyed-measures/bar/grouped-column")!))
        let stacked = try #require(selection.candidate(ProfileSelector("keyed-measures/bar/stacked-absolute-column")!))
        #expect(grouped.suitability == .suitable)
        #expect(stacked.suitability == .needsInformation)

        workbench.additivity = .additive
        let confirmed = try #require(workbench.selection(projector: projector))
        #expect(confirmed.candidate(stacked.selector)?.suitability == .suitable)
    }

    @Test func aThemeSwitchLeavesTheDataAlone() throws {
        let workbench = DatasetWorkbench()
        workbench.loadSample()
        let data = workbench.dataText, context = workbench.contextText
        workbench.theme = "midnight"
        #expect(workbench.dataText == data && workbench.contextText == context)
    }

    @Test func unreadableDataIsReportedNotReplaced() {
        let workbench = DatasetWorkbench()
        workbench.dataText = "[{"
        guard case .failure = workbench.dataset else {
            Issue.record("broken JSON was accepted")
            return
        }
        #expect(workbench.dataText == "[{")
    }
}
