// SPDX-License-Identifier: Apache-2.0
import Diagrams
import Foundation
import Testing
@testable import DiagramProjection

private let shared = Result { try Projector.bundled(profile: .v1) }

@Suite struct ThemedSourceTests {
    let roles: StyleRoles

    init() throws {
        let object: [String: Any] = [
            "background": "#222D36", "labelColor": "#E6EDF3", "stroke": "#8B98A5", "strokeWidth": 1,
            "areaFill": "#2E3B47", "fontFamily": "Literata", "fontSize": 12.5, "fontWeight": 400,
            "palette": ["#ACD2BD", "#B5D2F0"], "isDark": true,
        ]
        roles = try JSONDecoder().decode(StyleRoles.self, from: JSONSerialization.data(withJSONObject: object))
    }

    func json(_ text: String) throws -> [String: Any] {
        try #require(try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
    }

    @Test func everyLanguageHasAReach() {
        for language in DiagramLanguage.known {
            #expect(ThemedSource.reach(of: language) == .documentStyle)
        }
        #expect(ThemedSource.reach(of: DiagramLanguage(id: "observable-plot")!) == .source)
        #expect(ThemedSource.reach(of: DiagramLanguage(id: "temporal")!) == .source)
        for id in ["composition", "widget", "graph", "map", "color", "typography"] {
            #expect(ThemedSource.reach(of: DiagramLanguage(id: id)!) == .documentStyle)
        }
        #expect(ThemedSource.reach(of: DiagramLanguage(id: "another")!) == .none)
    }

    /// A typography specimen carries its face and scalars as data; a theme
    /// changes only the style and the appearance.
    @Test func aThemeLeavesTheDataOfATypeSpecimenAlone() throws {
        let source = #"{"profile": "typography.repertoire.glyph-grid", "font": {"sha256": "7498d9174e5d41203ed3025415ee5a19069f4bb87b06828596991e4c8ced67d1", "faceIndex": 0}, "scalars": [65, 97], "properties": {"emSize": 48}}"#
        let language = DiagramLanguage(id: "typography")!
        let plain = DiagramRequest(language: language, source: source)
        let themed = ThemedSource.request(plain, roles: roles, themeName: "midnight")
        #expect(themed.source == source)
        #expect(themed.style == DiagramStyle(roles: roles) && themed.appearance == .dark)
    }

    @Test func aLanguageWithoutThemesKeepsItsRequest() {
        let request = DiagramRequest(language: DiagramLanguage(id: "another")!, source: "{}", style: DiagramStyle())
        #expect(ThemedSource.request(request, roles: roles, themeName: "midnight") == request)
    }

    @Test func plotGetsStyleAndPaletteOnTheFirstLine() throws {
        let source = "{\n  \"marks\": [{\"mark\": \"dot\", \"data\": [1, 2]}]\n}"
        let themed = try #require(ThemedSource.plotSource(source, roles: roles))
        #expect(themed.split(separator: "\n").count == source.split(separator: "\n").count)
        let object = try json(themed)
        let style = try #require(object["style"] as? [String: Any])
        #expect(style["background"] as? String == "#222D36")
        #expect(style["color"] as? String == "#E6EDF3")
        #expect(style["fontFamily"] as? String == "Literata")
        #expect(style["fontSize"] as? String == "12.5px")
        #expect((object["color"] as? [String: Any])?["range"] as? [String] == ["#ACD2BD", "#B5D2F0"])
        #expect(object["marks"] != nil)
    }

    @Test func plotKeepsWhatTheSourceSays() throws {
        let own = #"{"style": "font-size: 9px", "color": {"scheme": "blues"}, "marks": []}"#
        #expect(ThemedSource.plotSource(own, roles: roles) == nil)

        let legend = #"{"color": {"legend": true}, "marks": []}"#
        let themed = try json(try #require(ThemedSource.plotSource(legend, roles: roles)))
        let color = try #require(themed["color"] as? [String: Any])
        #expect(color["legend"] as? Bool == true)
        #expect(color["range"] as? [String] == ["#ACD2BD", "#B5D2F0"])

        let empty = try json(try #require(ThemedSource.plotSource(#"{"color": {}, "marks": []}"#, roles: roles)))
        #expect((empty["color"] as? [String: Any])?["range"] != nil)
    }

    @Test func plotScanIgnoresNestedAndQuotedKeys() throws {
        let source = #"{"title": "a \"color\": {", "marks": [{"options": {"color": {}}}], "color": {"type": "ordinal"}}"#
        let themed = try json(try #require(ThemedSource.plotSource(source, roles: roles)))
        #expect(themed["title"] as? String == "a \"color\": {")
        let color = try #require(themed["color"] as? [String: Any])
        #expect(color["type"] as? String == "ordinal")
        #expect(color["range"] != nil)
    }

    @Test func brokenAndNonObjectSourcesStayAsTheyAre() {
        #expect(ThemedSource.plotSource("{\"marks\": [", roles: roles) == nil)
        #expect(ThemedSource.plotSource("[1, 2]", roles: roles) == nil)
        #expect(ThemedSource.temporalSource("nope", themeName: "midnight") == nil)
    }

    @Test func temporalGetsAThemeItKnows() throws {
        let source = #"{"profile": "calendar.month-grid", "period": "2026-12"}"#
        let themed = try json(try #require(ThemedSource.temporalSource(source, themeName: "midnight")))
        #expect(themed["theme"] as? String == "midnight")
        #expect(themed["period"] as? String == "2026-12")
        #expect(ThemedSource.temporalSource(source, themeName: "neon") == nil)
        #expect(ThemedSource.temporalSource(#"{"theme": "botanical"}"#, themeName: "midnight") == nil)
        #expect(try json(try #require(ThemedSource.temporalSource("{}", themeName: "editorial")))["theme"] as? String == "editorial")
    }

    /// A theme name in the document would win over the style that carries the tokens of your own.
    @Test func ownTokensReachCalendarsAsDocumentStyle() throws {
        let bundled = try Projector.bundled()
        let own = Projector(catalog: bundled.catalog, recipes: bundled.recipes, resolver: bundled.resolver, bindings: bundled.bindings)
        #expect(own.profile == nil)
        let request = DiagramRequest(language: DiagramLanguage(id: "temporal")!, source: #"{"period": "2026-12"}"#)
        for (theme, appearance) in [("editorial", DiagramAppearance.light), ("midnight", .dark)] {
            let themed = try own.themedRequest(request, theme: ["theme": theme])
            #expect(themed.source == request.source)
            #expect(themed.appearance == appearance)
            #expect(themed.style == (try DiagramStyle(roles: own.roles(theme: ["theme": theme]))))
        }
    }

    /// The same for charts. A theme of the package is always named, so its style isn't applied on top of itself.
    @Test func ownTokensReachChartsAsDocumentStyle() throws {
        let bundled = try Projector.bundled()
        let own = Projector(catalog: bundled.catalog, recipes: bundled.recipes, resolver: bundled.resolver, bindings: bundled.bindings)
        let request = DiagramRequest(language: DiagramLanguage(id: "swift-charts")!, source: #"{"selector": "x"}"#)
        for theme in [[:], ["theme": "editorial"], ["theme": "midnight"]] {
            let themed = try own.themedRequest(request, theme: theme)
            #expect(themed.source == request.source)
            #expect(themed.style == (try DiagramStyle(roles: own.roles(theme: theme))))
            let named = try json(bundled.themedRequest(request, theme: theme).source)
            #expect(named["theme"] as? String == theme["theme"] ?? "standard")
            #expect(named["profile"] as? String == "diagram-rounded-v1")
        }
    }

    /// The classic profile keeps the calendar themes of the same name; the rounded one has its own.
    @Test func temporalDrawsRoundedInTheRoundedProfile() throws {
        let request = DiagramRequest(language: DiagramLanguage(id: "temporal")!, source: #"{"profile": "calendar.month-grid", "period": "2026-12"}"#)
        let own = DiagramRequest(language: DiagramLanguage(id: "temporal")!, source: #"{"theme": "botanical"}"#)
        let projector = try Projector.bundled()
        for (theme, rounded) in [("editorial", "rounded"), ("midnight", "rounded-midnight")] {
            #expect(try json(projector.themedRequest(request, theme: ["theme": theme]).source)["theme"] as? String == rounded)
            let classic = try projector.themedRequest(request, theme: ["theme": theme, "profile": "diagram-v1"])
            #expect(try json(classic.source)["theme"] as? String == theme)
            #expect(try projector.themedRequest(own, theme: ["theme": theme]).source == own.source)
        }
    }

    @Test func requestsTakeTheThemesAppearanceAndStyle() {
        let plot = DiagramRequest(language: DiagramLanguage(id: "observable-plot")!, source: #"{"marks": []}"#)
        let themed = ThemedSource.request(plot, roles: roles, themeName: "midnight")
        #expect(themed.appearance == .dark)
        #expect(themed.style == DiagramStyle(roles: roles))
        #expect(themed.source.contains("\"style\""))

        let color = DiagramRequest(language: DiagramLanguage(id: "color")!, source: "{}")
        let sheet = ThemedSource.request(color, roles: roles, themeName: "midnight")
        #expect(sheet.source == color.source && sheet.style == DiagramStyle(roles: roles))

        let mermaid = DiagramRequest(language: .mermaid, source: "flowchart LR\n  A --> B")
        let styled = ThemedSource.request(mermaid, roles: roles, themeName: "midnight")
        #expect(styled.source == mermaid.source)
        #expect(styled.style != nil && styled.appearance == .dark)
    }

    @Test func everyBundledThemeThemesARequest() throws {
        let projector = try shared.get()
        let themes = projector.resolver.modifiers["theme"] ?? []
        #expect(!themes.isEmpty)
        for theme in themes {
            #expect(ThemedSource.temporalThemes.contains(theme), "Temporal graphics have no theme \(theme)")
            let request = DiagramRequest(language: DiagramLanguage(id: "temporal")!, source: #"{"profile": "calendar.month-grid", "period": "2026-12"}"#)
            let themed = try projector.themedRequest(request, theme: ["theme": theme])
            #expect(themed.source.contains("\"theme\": \"\(theme)\""))
        }
    }
}
