// SPDX-License-Identifier: Apache-2.0
import Diagrams

/// One place in a host that shows one diagram at a time, such as a block in
/// a document or a preview pane.
///
/// When the request of a place changes while an earlier render still runs,
/// the earlier result is obsolete: the slot rejects it, so the host never
/// shows an old diagram over a newer one. The host keeps its own block IDs;
/// it holds one slot per place.
@MainActor
public final class DiagramSlot {
    /// What a slot hands back for one render.
    public enum Outcome: Sendable {
        /// The result for the slot's latest request.
        case current(Result<DiagramArtwork, DiagramRenderError>)
        /// A newer request started, or the slot was invalidated, before this
        /// render finished. Show nothing from it.
        case obsolete
        /// The calling task was cancelled.
        case cancelled
    }

    public let runtime: DiagramRuntime
    /// Increases with every render and every ``invalidate()``.
    public private(set) var generation = 0
    /// How many finished results the slot rejected as obsolete.
    public private(set) var rejectedResults = 0

    public init(runtime: DiagramRuntime) {
        self.runtime = runtime
    }

    /// Makes every render that is still running obsolete.
    public func invalidate() {
        generation += 1
    }

    /// Draws `request` for this slot.
    public func render(_ request: DiagramRequest, resources: [String: String] = [:]) async -> Outcome {
        generation += 1
        let mine = generation
        let result: Result<DiagramArtwork, DiagramRenderError>
        do {
            result = .success(try await runtime.render(request, resources: resources))
        } catch let error as DiagramRenderError {
            result = .failure(error)
        } catch {
            return mine == generation ? .cancelled : .obsolete
        }
        guard mine == generation else {
            rejectedResults += 1
            return .obsolete
        }
        return .current(result)
    }
}
