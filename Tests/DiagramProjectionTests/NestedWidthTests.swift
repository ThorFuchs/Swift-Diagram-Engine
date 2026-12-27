// SPDX-License-Identifier: Apache-2.0
import CompositionCore
import CompositionTemplates
import Foundation
import Testing
@testable import DiagramProjection

/// The projection doesn't link the drawing, but has to know how wide it shows each diagram.
@Suite struct NestedWidthTests {
    @Test(arguments: 1...4, [nil, "beside", "below", "rows"])
    func theProjectionKnowsTheWidthsOfTheDrawing(count: Int, arrangement: String?) throws {
        let frame = try JSONDecoder().decode(CompositionFrame.self, from: Data(#"{"width": 680, "height": 400, "unit": "pt", "padding": 16}"#.utf8))
        for hasWords in [false, true] {
            for isFirstLarger in [false, true] {
                let items = (1...count).map { #"{"kind": "diagram", "asset": "d\#($0)", "alt": "a"}"# } + (hasWords ? [#"{"kind": "point", "text": "t"}"#] : [])
                let layout = #""layout": {"emphasis": "\#(isFirstLarger ? "first" : "none")"\#(arrangement.map { #", "prefer": "\#($0)""# } ?? "")}"#
                let wire = try CompositionJSON.decode(Data(#"{"message": "m", \#(layout), "items": [\#(items.joined(separator: ","))]}"#.utf8))
                #expect(try Projector.nestedWidths(count: count, hasWords: hasWords, arrangement: arrangement, isFirstLarger: isFirstLarger)
                    == MessageFigure(wire: wire).diagramWidths(in: frame), "words \(hasWords), first \(isFirstLarger)")
            }
        }
    }
}
