// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Diagrams
import Foundation
import Testing
@testable import DiagramProjection

private let shared = Result { try Projector.bundled() }

@Suite struct DocumentStyleTests {
    let projector: Projector

    init() throws {
        projector = try shared.get()
    }

    func roles(_ overrides: [String: Any] = [:]) throws -> StyleRoles {
        var object: [String: Any] = [
            "background": "#222D36", "labelColor": "#E6EDF3", "stroke": "#8B98A5", "strokeWidth": 1,
            "areaFill": "#2E3B47", "fontFamily": "Literata", "fontSize": 12, "fontWeight": 400,
            "palette": ["#ACD2BD", "#B5D2F0", "#E9C382"], "isDark": true,
        ]
        object.merge(overrides) { $1 }
        return try JSONDecoder().decode(StyleRoles.self, from: JSONSerialization.data(withJSONObject: object))
    }

    @Test func mapsEveryRole() throws {
        let style = DiagramStyle(roles: try roles())
        #expect(style.fontFamily == "Literata")
        #expect(style.fontSize == 9, "12 CSS pixels at 96 px per inch are 9 points")
        #expect(style.ink?.hex == "#E6EDF3")
        #expect(style.background?.hex == "#222D36")
        #expect(style.lineColor?.hex == "#8B98A5")
        #expect(style.accent?.hex == "#ACD2BD", "the first series")
        #expect(style.palette.map(\.hex) == ["#ACD2BD", "#B5D2F0", "#E9C382"])
        try style.validate()
    }

    @Test func convertsCSSPixelsBeforeValidatingThePointSize() throws {
        var label = try roles()
        for (pixels, points) in [(16.0, 12.0), (14, 10.5), (12.5, 9.375), (96, 72), (240, 180), (800.0 / 3, 200)] {
            label.fontSize = pixels
            let style = DiagramStyle(roles: label)
            #expect(style.fontSize == points)
            try style.validate()
        }
        for pixels in [-1.0, 0, 267, .infinity, -.infinity, .nan] {
            label.fontSize = pixels
            let style = DiagramStyle(roles: label)
            #expect(style.fontSize == nil)
            try style.validate()
        }
    }

    @Test func leavesOutWhatEnginesCannotQuote() throws {
        let style = DiagramStyle(roles: try roles([
            "fontFamily": "Evil\"; }", "fontSize": 0, "palette": ["#112233"],
        ]))
        #expect(style.fontFamily == nil)
        #expect(style.fontSize == nil)
        #expect(style.palette.isEmpty, "one color is no palette")
        #expect(style.accent?.hex == "#112233")
        try style.validate()
    }

    @Test func capsThePaletteAtSixteen() throws {
        let colors = (0..<20).map { String(format: "#%02X0000", $0 * 10) }
        let style = DiagramStyle(roles: try roles(["palette": colors]))
        #expect(style.palette.count == 16)
        #expect(style.palette.first?.hex == "#000000")
        try style.validate()
    }

    @Test func themesBecomeValidDocumentStyles() throws {
        for theme in ["editorial", "midnight"] {
            let style = try projector.documentStyle(theme: ["theme": theme])
            let roles = try StyleRoles(theme: projector.resolver.resolve(context: ["theme": theme]),
                                       bindings: projector.bindings)
            #expect(style == DiagramStyle(roles: roles))
            #expect(style.background?.hex == roles.background)
            #expect(style.palette.map(\.hex) == roles.palette)
            #expect(style.fontFamily == roles.fontFamily)
            #expect(style.fontSize == roles.fontSize * 0.75)
            try style.validate()
        }
    }

    @Test func projectedRequestsCarryTheThemeStyle() async throws {
        let selector = ProfileSelector("keyed-measures/bar/grouped-column")!
        let specimen = try #require(projector.catalog.specimens(for: selector).first)
        for theme in ["editorial", "midnight"] {
            let input = ProjectionInput(selector: selector, data: specimen.example.data,
                                        context: specimen.example.context, parameters: specimen.example.parameters,
                                        theme: ["theme": theme])
            let projection = try await projector.project(input, engine: "vega-lite")
            #expect(projection.request.style == DiagramStyle(roles: projection.style))
            #expect(projection.request.style == (try projector.documentStyle(theme: ["theme": theme])),
                    "a raw source next to it takes on the same style")
        }
    }
}
