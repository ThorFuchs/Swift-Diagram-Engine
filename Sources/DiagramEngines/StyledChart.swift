// SPDX-License-Identifier: Apache-2.0
import Diagrams

/// A request for a chart engine that has no setting for gradients, patterns, corners and gaps.
struct StyledChart {
    /// The request to draw. Without fills and marks in its style it is the original one.
    private(set) var request: DiagramRequest
    /// What to put into the finished SVG.
    let fills: DocumentFills?
    /// Whether the source differs from the original one, so that positions in it say nothing.
    private(set) var isChanged = false

    init(_ original: DiagramRequest) {
        request = original
        guard let style = original.style, !style.fills.isEmpty || !style.marks.isEmpty else {
            fills = nil
            return
        }
        fills = DocumentFills(style, appearance: original.appearance, source: original.source, prefix: original.idPrefix)
        var source = original.source
        if original.language == MarkShaping.plot { source = style.plotSource(for: source) ?? source }
        if let fills {
            request.style = fills.style
            source = CategoryColors.source(source, language: original.language, palette: style.palette, replacing: fills.standIns) ?? source
        }
        let marks = style.marks
        // The notebook look hatches plain colours only, so a gradient would keep an area from it.
        source = MarkShaping.source(source, language: original.language, shape: MarkShape(
            radius: marks.radius ?? 0, gap: marks.gap ?? 0, lift: style.look == .notebook ? 0 : marks.lift ?? 0,
            palette: (fills?.style ?? style).palette.map(\.hex), background: style.paper(for: original.appearance).hex,
            filled: Set(fills?.entries.map(\.standIn) ?? []))) ?? source
        isChanged = source != original.source
        request.source = source
    }
}
