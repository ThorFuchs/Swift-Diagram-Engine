// SPDX-License-Identifier: Apache-2.0
import DesignTokens
import Diagrams
import Foundation

/// How far a design-token theme reaches into a backend's drawing.
public enum ThemeReach: String, Hashable, Sendable, CaseIterable {
    /// The adapter applies the request's `DiagramStyle`: Mermaid,
    /// PlantUML, Graphviz, Vega-Lite, ECharts, G2, native graphs, maps,
    /// composition requests, widget markup, colours and typefaces. A document style has no
    /// shape of marks, so the rounded profile also writes corners, gaps and
    /// gradients into the source of Vega-Lite, ECharts and G2.
    case documentStyle
    /// The backend ignores the document style, so the theme is written into
    /// the source: Observable Plot gets `style` and a colour range, temporal
    /// graphics and native charts get their `theme`. Tokens of your own have no theme name there:
    /// their document style goes along, for the versions that take one.
    case source
    /// Only the theme's light or dark appearance reaches the backend. No
    /// bundled engine is limited to it any more.
    case appearance
    /// The backend draws the same in every theme. This is so for languages that
    /// the package doesn't know.
    case none
}

extension Projector {
    /// A raw request in a design-token theme, as far as its backend takes one.
    ///
    /// The request gets the theme's `DiagramStyle` and appearance. Plot and
    /// temporal sources get the theme written in; see ``ThemedSource``.
    ///
    /// - Parameters:
    ///   - request: a request with your own source.
    ///   - theme: DTCG modifier contexts, as in ``ProjectionInput/theme``.
    /// - Throws: ``ProjectionError/missingStyleRole(_:)`` when the theme does
    ///   not define a role.
    public func themedRequest(_ request: DiagramRequest, theme: [String: String]) throws -> DiagramRequest {
        let roles = try roles(theme: theme)
        return ThemedSource.request(request, roles: roles, themeName: theme["theme"])
    }
}

/// Puts raw sources into a design-token theme, for backends whose adapters
/// do not apply `DiagramRequest.style` themselves.
///
/// What the source already says wins: a Plot specification that sets its own
/// `style`, or a colour scale with a `range`, `scheme` or `interpolate`,
/// keeps them, and a temporal document with a `theme` keeps it. The theme is
/// inserted on the first line of the source, so diagnostics keep their line
/// numbers. A source that is not a JSON object is left as it is, so the
/// backend reports its own error.
public enum ThemedSource {
    /// The themes Swift-Temporal-Graphics draws (its `ThemeName`).
    public static let temporalThemes: Set<String> = ["editorial", "modernist", "botanical", "midnight", "monochrome",
                                                     "rounded", "rounded-midnight"]

    static let observablePlot = DiagramLanguage(id: "observable-plot")!
    static let temporal = DiagramLanguage(id: "temporal")!
    static let composition = DiagramLanguage(id: "composition")!
    static let widget = DiagramLanguage(id: "widget")!
    static let swiftCharts = DiagramLanguage(id: "swift-charts")!
    static let graph = DiagramLanguage(id: "graph")!
    static let map = DiagramLanguage(id: "map")!
    static let color = DiagramLanguage(id: "color")!
    static let typography = DiagramLanguage(id: "typography")!

    /// The themes Swift-Chart-Graphics draws (its `ChartTheme.Context`).
    static let chartThemes: Set<String> = ["standard", "editorial", "midnight"]

    /// How far a theme reaches into drawings of `language`.
    public static func reach(of language: DiagramLanguage) -> ThemeReach {
        if DiagramLanguage.known.contains(language) { return .documentStyle }
        switch language {
        case observablePlot, temporal, swiftCharts: return .source
        case graph, map, composition, widget, color, typography: return .documentStyle
        default: return .none
        }
    }

    /// `request` in the theme of `roles`: its style and appearance, and for
    /// Plot and temporal graphics its source. A backend the theme does not
    /// reach gets the request unchanged.
    ///
    /// - Parameters:
    ///   - request: a request with your own source.
    ///   - roles: the resolved theme.
    ///   - themeName: the theme context, such as `midnight`, which temporal
    ///     graphics draw by name.
    public static func request(_ request: DiagramRequest, roles: StyleRoles, themeName: String?) -> DiagramRequest {
        let reach = reach(of: request.language)
        guard reach != .none else { return request }
        var themed = request
        themed.appearance = roles.isDark ? .dark : .light
        themed.style = DiagramStyle(roles: roles)
        if request.language == graph { themed.style = themed.style?.borderlessNodes(roles) }
        if reach == .source {
            switch request.language {
            case observablePlot: themed.source = plotSource(request.source, roles: roles) ?? request.source
            case temporal, swiftCharts: themed.source = namedThemeSource(request.source, language: request.language, roles: roles, themeName: themeName) ?? request.source
            default: break
            }
        }
        themed.source = MarkShaping.source(themed.source, language: request.language, roles: roles) ?? themed.source
        return themed
    }

    /// A Plot specification with the theme's `style` (background, ink, font
    /// family and size in CSS pixels) and palette as the colour range, where
    /// the specification sets neither. Nil when nothing changes.
    public static func plotSource(_ source: String, roles: StyleRoles) -> String? {
        guard let members = TopLevelObject(source) else { return nil }
        var insertions: [(offset: String.Index, text: String)] = []
        var top: [(String, Any)] = []
        if members.values["style"] == nil {
            top.append(("style", ["background": roles.background, "color": roles.labelColor,
                                  "fontFamily": roles.fontFamily, "fontSize": cssPixels(roles.fontSize)] as [String: Any]))
        }
        if !roles.palette.isEmpty {
            switch members.values["color"] {
            case nil:
                top.append(("color", ["range": roles.palette]))
            case let scale as [String: Any] where scale["range"] == nil && scale["scheme"] == nil && scale["interpolate"] == nil:
                if let brace = members.valueStart["color"], let range = fragment([("range", roles.palette)]) {
                    insertions.append((source.index(after: brace), scale.isEmpty ? range : range + ", "))
                }
            default:
                break
            }
        }
        if !top.isEmpty, let text = fragment(top) {
            insertions.append((source.index(after: members.open), members.values.isEmpty ? text : text + ", "))
        }
        return insert(insertions, into: source)
    }

    /// A temporal document with `theme` set to `themeName`, where the
    /// document sets none and Swift-Temporal-Graphics knows the theme. Nil
    /// when nothing changes.
    public static func temporalSource(_ source: String, themeName: String?) -> String? {
        insertTheme(themeName, among: temporalThemes, into: source)
    }

    private static func insertTheme(_ themeName: String?, among themes: Set<String>, profile: String? = nil, into source: String) -> String? {
        guard let members = TopLevelObject(source) else { return nil }
        var new: [(String, Any)] = []
        if let themeName, themes.contains(themeName), members.values["theme"] == nil { new.append(("theme", themeName)) }
        if let profile, members.values["profile"] == nil { new.append(("profile", profile)) }
        guard !new.isEmpty, let text = fragment(new) else { return nil }
        return insert([(source.index(after: members.open), members.values.isEmpty ? text : text + ", ")], into: source)
    }

    /// The source of a backend that draws themes by name, with `theme` set
    /// where the source sets none and the backend knows it. Native charts also
    /// take the `profile`; calendars have a theme of their own for the rounded
    /// one. Neither has a theme for tokens of your own: those reach them as
    /// document style and appearance. Nil when nothing changes.
    static func namedThemeSource(_ source: String, language: DiagramLanguage, roles: StyleRoles, themeName: String?) -> String? {
        switch language {
        case temporal:
            // Tokens of your own have no profile. A theme in the document would win over their document style.
            switch roles.profile {
            case nil: nil
            case DiagramProfile.rounded.rawValue: temporalSource(source, themeName: roles.isDark ? "rounded-midnight" : "rounded")
            default: temporalSource(source, themeName: themeName)
            }
        case swiftCharts:
            // The same for charts. A profile always comes with its theme, so that the style made from it isn't applied twice.
            roles.profile.flatMap { insertTheme(themeName ?? "standard", among: chartThemes, profile: $0, into: source) }
        default: nil
        }
    }

    // MARK: - JSON text

    /// `"key": value, …` for members, encoded as JSON with sorted keys.
    static func fragment(_ members: [(String, Any)]) -> String? {
        var parts: [String] = []
        for (key, value) in members {
            guard let keyData = try? JSONSerialization.data(withJSONObject: key, options: [.fragmentsAllowed]),
                  let valueData = try? JSONSerialization.data(withJSONObject: value,
                                                              options: [.fragmentsAllowed, .sortedKeys, .withoutEscapingSlashes])
            else { return nil }
            parts.append(String(decoding: keyData, as: UTF8.self) + ": " + String(decoding: valueData, as: UTF8.self))
        }
        return parts.joined(separator: ", ")
    }

    static func insert(_ insertions: [(offset: String.Index, text: String)], into source: String) -> String? {
        guard !insertions.isEmpty else { return nil }
        var result = source
        for insertion in insertions.sorted(by: { $0.offset > $1.offset }) {
            result.insert(contentsOf: insertion.text, at: insertion.offset)
        }
        return result
    }

    /// `12px`, or `12.5px`.
    static func cssPixels(_ value: Double) -> String {
        let number = value == value.rounded() && abs(value) < 1e15 ? String(Int(value)) : String(value)
        return number + "px"
    }

    /// A JSON object's members and where its top-level values start.
    struct TopLevelObject {
        /// The opening brace.
        let open: String.Index
        let values: [String: Any]
        /// Where each top-level member's value starts.
        let valueStart: [String: String.Index]

        init?(_ source: String) {
            guard let object = try? JSONSerialization.jsonObject(with: Data(source.utf8)) as? [String: Any],
                  let open = source.firstIndex(where: { !$0.isWhitespace }), source[open] == "{" else { return nil }
            self.open = open
            values = object
            valueStart = Self.scan(source, from: open)
        }

        /// Walks the object's text once: top-level keys and the start of their values.
        static func scan(_ source: String, from open: String.Index) -> [String: String.Index] {
            var starts: [String: String.Index] = [:]
            var depth = 0
            var index = open
            var expectingKey = false
            var pendingKey: String?
            var awaitingValue = false
            while index < source.endIndex {
                let character = source[index]
                if character == "\"" {
                    var end = source.index(after: index)
                    var text = ""
                    while end < source.endIndex, source[end] != "\"" {
                        if source[end] == "\\" {
                            end = source.index(after: end)
                            guard end < source.endIndex else { return starts }
                        }
                        text.append(source[end])
                        end = source.index(after: end)
                    }
                    if depth == 1 && expectingKey {
                        pendingKey = text
                        expectingKey = false
                    } else if depth == 1 && awaitingValue, let key = pendingKey {
                        starts[key] = index
                        awaitingValue = false
                        pendingKey = nil
                    }
                    index = end < source.endIndex ? source.index(after: end) : end
                    continue
                }
                switch character {
                case ":" where depth == 1:
                    awaitingValue = true
                case "," where depth == 1:
                    expectingKey = true
                case "{", "[":
                    if depth == 1 && awaitingValue, let key = pendingKey {
                        starts[key] = index
                        awaitingValue = false
                        pendingKey = nil
                    }
                    depth += 1
                    if depth == 1 { expectingKey = true }
                case "}", "]":
                    depth -= 1
                default:
                    if depth == 1 && awaitingValue && !character.isWhitespace, let key = pendingKey {
                        starts[key] = index
                        awaitingValue = false
                        pendingKey = nil
                    }
                }
                index = source.index(after: index)
            }
            return starts
        }
    }
}
