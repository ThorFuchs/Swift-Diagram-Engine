import SwiftUI
import Diagrams
import DiagramProjection

/// A design-token theme as the whole gallery draws with it.
///
/// The engine resolves the theme (`editorial`, `midnight`, …) from
/// Swift-DesignTokens into style roles and turns them into the document
/// style of Swift-DiagramKit (``DiagramStyle``). A request that carries that
/// style restyles raw Mermaid, PlantUML, Graphviz, Vega-Lite, ECharts and G2
/// sources, the same way a projected catalogue specimen takes on the theme.
struct DocumentLook: Hashable, Sendable, Identifiable {
    /// The theme context, such as `editorial`.
    let theme: String
    /// The resolved roles: fonts, colours, stroke and palette.
    let roles: StyleRoles
    /// The document style the requests carry.
    let style: DiagramStyle

    var id: String { theme }
    var title: String { theme.capitalized }
    /// Whether the theme's background is dark, so engines draw their dark chrome.
    var isDark: Bool { roles.isDark }

    init(theme: String, roles: StyleRoles) {
        self.theme = theme
        self.roles = roles
        style = DiagramStyle(roles: roles)
    }

    /// Resolves `theme` with the projector's design tokens.
    init?(theme: String, projector: Projector) {
        guard let resolved = try? projector.resolver.resolve(context: ["theme": theme]),
              let roles = try? StyleRoles(theme: resolved, bindings: projector.bindings) else { return nil }
        self.init(theme: theme, roles: roles)
    }

    /// The theme's background, for the page under a styled drawing.
    var background: Color { style.background.map(Color.init(diagram:)) ?? .white }

    /// The palette as colours, for swatches.
    var palette: [Color] { style.palette.map(Color.init(diagram:)) }
}

extension Color {
    /// A DiagramKit colour.
    init(diagram color: DiagramColor) {
        self.init(.sRGB, red: Double(color.red) / 255, green: Double(color.green) / 255,
                  blue: Double(color.blue) / 255, opacity: Double(color.alpha) / 255)
    }
}
