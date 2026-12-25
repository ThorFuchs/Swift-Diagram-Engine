import Foundation
import Observation
import DiagramProjection

/// A type's drawing in one look.
struct TypeDrawingKey: Hashable, Sendable {
    let type: String
    let theme: String
    let isClassic: Bool
}

/// The catalogue's example of each type, drawn for tiles. A type is drawn by
/// the first engine that manages it here. The oldest drawings are forgotten first.
@MainActor @Observable final class TypeDrawings {
    private(set) var states: [TypeDrawingKey: DrawingState] = [:]
    @ObservationIgnored private var order: [TypeDrawingKey] = []
    @ObservationIgnored private let capacity = 500

    func load(_ key: TypeDrawingKey, of type: DiagramTypes.Kind, in projections: ProjectionShowcase) async {
        guard states[key] == nil, let specimen = type.specimen,
              let document = projections.example(of: specimen, theme: key.theme, isClassic: key.isClassic) else { return }
        var failure = DrawingFailure("No engine draws this type here.")
        for engine in type.recipeEngines where projections.galleryEngine(engine)?.isAvailable == true {
            do {
                let projection = try await projections.project(document, engine: engine)
                let drawing = try await GalleryRenderer.draw(projection.request)
                guard !Task.isCancelled else { return }
                return store(.drawn(drawing), for: key)
            } catch let error as DrawingFailure {
                failure = error
            } catch let error as ProjectionFailure {
                failure = DrawingFailure(error.message)
            } catch {
                failure = DrawingFailure(String(describing: error))
            }
            // A tile that scrolled away is drawn when it comes back.
            guard !Task.isCancelled else { return }
        }
        store(.failed(failure), for: key)
    }

    private func store(_ state: DrawingState, for key: TypeDrawingKey) {
        if states.updateValue(state, forKey: key) == nil { order.append(key) }
        if order.count > capacity { states[order.removeFirst()] = nil }
    }
}
