import SwiftUI
import DiagramProjection

extension ThemeReach {
    /// A short label for the Styles page and the Engine Room.
    var title: String {
        switch self {
        case .documentStyle: "Follows the theme"
        case .source: "Theme in the source"
        case .appearance: "Light or dark only"
        case .none: "Own look"
        }
    }

    /// What the label means, for help tags.
    var explanation: String {
        switch self {
        case .documentStyle: "The engine's adapter applies the theme's document style: font, ink, lines, background and palette."
        case .source: "The engine ignores document styles, so Swift-Diagram-Engine writes the theme into the source; what the source sets itself wins."
        case .appearance: "The engine draws with its own tokens; the theme decides only between its light and dark look."
        case .none: "The engine draws the same in every theme."
        }
    }

    var symbol: String {
        switch self {
        case .documentStyle: "paintbrush.pointed.fill"
        case .source: "curlybraces"
        case .appearance: "circle.lefthalf.filled"
        case .none: "paintbrush.pointed"
        }
    }

    var tint: Color {
        switch self {
        case .documentStyle: .green
        case .source: .teal
        case .appearance: .orange
        case .none: .secondary
        }
    }
}

/// A capsule naming how far a theme reaches into an engine.
struct ReachBadge: View {
    let reach: ThemeReach

    var body: some View {
        Label(reach.title, systemImage: reach.symbol)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .foregroundStyle(reach.tint)
            .background(reach.tint.opacity(0.14), in: .capsule)
            .help(reach.explanation)
    }
}
