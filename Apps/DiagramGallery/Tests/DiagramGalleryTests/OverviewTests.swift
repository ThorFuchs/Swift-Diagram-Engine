import CoreGraphics
import Foundation
import Testing
@testable import DiagramGallery

@Suite("Overview")
@MainActor struct OverviewTests {
    @Test func aSheetHasAFieldForEveryExample() throws {
        #expect([14, 49, 129].map(Overview.columns(for:)) == [4, 6, 9])
        let tile = Overview.Tile(caption: "a", pdf: try page())
        let one = try #require(Overview.sheet(title: "One", tiles: [tile]))
        let row = try #require(Overview.sheet(title: "Row", tiles: Array(repeating: tile, count: 4)))
        let two = try #require(Overview.sheet(title: "Two rows", tiles: Array(repeating: tile, count: 5)))
        #expect(one.width == Overview.width && one.height == row.height)
        #expect(two.height > row.height)
    }

    @Test func aDrawingFillsItsField() throws {
        #expect(redPixels(try #require(Overview.sheet(title: "Red", tiles: [.init(caption: "a", pdf: try page())]))) > 100_000)
        #expect(redPixels(try #require(Overview.sheet(title: "None", tiles: [.init(caption: "a", pdf: nil)]))) == 0)
    }

    @Test func captionsNameTheTypeAndTheExample() throws {
        let example = try #require(Catalogue.load().examples(of: .plot).first { $0.file.hasSuffix(".plot.json") })
        let caption = Overview.caption(of: example)
        #expect(example.file == caption + ".plot.json")
    }

    /// A red page of 200 by 160 points.
    private func page() throws -> Data {
        let data = NSMutableData()
        var box = CGRect(x: 0, y: 0, width: 200, height: 160)
        let consumer = try #require(CGDataConsumer(data: data))
        let context = try #require(CGContext(consumer: consumer, mediaBox: &box, nil))
        context.beginPDFPage(nil)
        context.setFillColor(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1))
        context.fill(box)
        context.endPDFPage()
        context.closePDF()
        return data as Data
    }

    private func redPixels(_ image: CGImage) -> Int {
        guard let bytes = image.dataProvider?.data as Data? else { return 0 }
        return bytes.withUnsafeBytes { raw in
            stride(from: 0, to: raw.count - 3, by: 4).count { raw[$0] > 200 && raw[$0 + 1] < 60 && raw[$0 + 2] < 60 }
        }
    }
}
