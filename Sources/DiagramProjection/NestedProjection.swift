// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import Diagrams
import Foundation

/// The diagrams in a message figure are projected with the figure, each with a recipe of its own type and as wide as
/// it will be shown, so that its text is as large as the words beside it. Three diagrams side by side are drawn a little
/// wider and made smaller.
extension Projector {
    /// The requests of the diagrams in a payload by asset ID, as recipes read them.
    func nestedRequests(of input: ProjectionInput, specimen: Specimen, parameters: JSONValue) async throws -> JSONValue {
        let diagrams = catalog.nestedDiagrams(in: input.data, for: specimen)
        guard !diagrams.isEmpty else { return .object([:]) }
        let widths = Self.nestedWidths(count: diagrams.count, hasWords: diagrams.count < input.data.arrayValue?.count ?? 0,
                                       arrangement: parameters["arrangement"]?.stringValue, isFirstLarger: parameters["emphasis"]?.stringValue == "first")
        var requests: [String: JSONValue] = [:]
        for (diagram, shown) in zip(diagrams, widths) {
            let width = Self.drawnWidth(shown)
            // Validation has named every diagram without one.
            guard let own = catalog.specimen(of: diagram) else { throw ProjectionError.unknownSelector(diagram.type) }
            guard let engine = nestedEngines.first(where: { recipes.recipe(specimen: own.id, engine: $0) != nil }) else {
                throw ProjectionError.noRecipe(specimen: own.id, engine: nestedEngines.joined(separator: ", "))
            }
            let (sized, height) = Self.sized(diagram.parameters, schema: own.parameters.schema, width: width)
            var request = try await project(ProjectionInput(selector: own.selector, data: diagram.data, context: diagram.context, parameters: sized,
                                                            theme: input.theme, qualifications: input.qualifications), engine: engine).request
            if request.chartSize == nil { request.chartSize = DiagramSize(width: width, height: height) }
            request.source = Self.narrowed(request, to: width)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            requests["diagram-\(diagram.row + 1)"] = try JSONDecoder().decode(JSONValue.self, from: encoder.encode(request))
        }
        return .object(requests)
    }

    /// The width of the figure's content: its recipe's frame without the padding.
    static let figureWidth = 648.0

    /// How wide each diagram is shown. This is `MessageFigure.diagramWidths(in:)` of Swift-Composition-Graphics, which
    /// this module doesn't link; a test compares the two.
    static func nestedWidths(count: Int, hasWords: Bool, arrangement: String?, isFirstLarger: Bool) -> [Double] {
        let width = figureWidth, gap = 20.0
        let beside = width - gap - min(280, ((width - gap) * 0.34).rounded())
        switch arrangement ?? (count == 1 && hasWords ? "beside" : "below") {
        case "beside" where hasWords: return Array(repeating: beside, count: count)
        case "rows": return Array(repeating: width, count: count)
        default:
            if count > 1, isFirstLarger {
                let main = ((width - gap) * 0.6).rounded()
                return [main] + Array(repeating: width - gap - main, count: count - 1)
            }
            let columns = Double(count == 4 ? 2 : count)
            return Array(repeating: (width - (columns - 1) * gap) / columns, count: count)
        }
    }

    /// The width a diagram is drawn at to be shown at `width`: whole points, as many contracts ask for, and at least
    /// 280. Below that, most types have no room for their words, so the drawing is made smaller instead.
    static func drawnWidth(_ width: Double) -> Double { max(280, width.rounded(.down)) }

    /// The parameters with the width at which the diagram is shown and a height in the proportions of the type's
    /// defaults, unless the caller gave them. A size that somebody chose stays, and the drawing is made smaller.
    static func sized(_ parameters: JSONValue?, schema: JSONValue, width: Double) -> (parameters: JSONValue?, height: Double) {
        let properties = schema["properties"]
        let usual = (width: properties?["width"]?["default"]?.numberValue ?? 640, height: properties?["height"]?["default"]?.numberValue ?? 360)
        // Low charts have no room for their scale.
        let height = max((width * usual.height / usual.width).rounded(), min(200, width))
        var members = parameters?.objectValue ?? [:]
        guard members["width"] == nil, let own = properties?["width"] else { return (parameters, height) }
        members["width"] = .number(max(width, own["minimum"]?.numberValue ?? 0))
        if members["height"] == nil, properties?["height"] != nil { members["height"] = .number(height) }
        return (.object(members), height)
    }

    /// A composition with a wider frame gets one of `width`, so that its words wrap there and keep their size.
    /// It needs no margin of its own, because the figure has one. A card does: its border runs around the margin.
    static func narrowed(_ request: DiagramRequest, to width: Double) -> String {
        guard request.language.id == "composition", var edit = JSONTextEdit(request.source), let frame = edit.root["frame"] else { return request.source }
        if let own = frame["width"], let number = edit.number(own), number > width { edit.replace(own, with: width) }
        if edit.root["profile"] == nil, let padding = frame["padding"] { edit.replace(padding, with: 0) }
        return edit.result ?? request.source
    }
}
