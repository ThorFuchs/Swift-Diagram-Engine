import Foundation
import Observation
import DiagramAdvisor
import DiagramProfiles

/// The advisor as the gallery uses it: the question, the model that answers,
/// and how far the answer is.
@MainActor @Observable final class AdvisorDesk {
    enum Phase: Hashable {
        case idle
        case working(DiagramAdvisor.Step?)
        case answered(Advice)
        case failed(String)
    }

    var request = ""
    /// The person's choice; nil takes Private Cloud Compute where it is ready, or else the model on the device.
    var preferred: AppleModel?
    private(set) var phase: Phase = .idle
    /// Why another model answered than the one asked first.
    private(set) var note: String?
    /// The answers since launch, the latest first.
    private(set) var history: [Advice] = []
    @ObservationIgnored private var task: Task<Void, Never>?

    static let samples = [
        "How has our revenue developed over the last five years, by product line?",
        "Which steps does an order go through, and which department does each?",
        "Wie verteilen sich die Lieferzeiten unserer drei Lager?",
        "Where do our customers move from and to when they change plans?",
        "Woraus setzt sich unser Budget zusammen, mit allen Unterposten?",
    ]

    /// The models to ask, in this order: the second only if the first fails for its own reasons.
    func models(status: (AppleModel) -> AppleModel.Status = \.status) -> [AppleModel] {
        (preferred.map { [$0] } ?? AppleModel.allCases).filter { status($0).isReady }
    }

    var isWorking: Bool { if case .working = phase { true } else { false } }

    var canAsk: Bool { !request.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !models().isEmpty }

    func ask(_ knowledge: CatalogueKnowledge) {
        ask(knowledge, models: models().compactMap(\.advisorModel))
    }

    func ask(_ knowledge: CatalogueKnowledge, models: [any AdvisorModel]) {
        let request = request.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !request.isEmpty else { return }
        task?.cancel()
        note = nil
        phase = .working(nil)
        task = Task { await answer(request, advisor: DiagramAdvisor(catalogue: knowledge.catalogue), models: models) }
    }

    func stop() {
        task?.cancel()
        phase = .idle
    }

    func show(_ advice: Advice) {
        task?.cancel()
        note = nil
        request = advice.request
        phase = .answered(advice)
    }

    /// Waits for the answer in progress.
    func finish() async { await task?.value }

    private func answer(_ request: String, advisor: DiagramAdvisor, models: [any AdvisorModel]) async {
        var message = "No Apple foundation model is ready on \(Device.this)."
        for (index, model) in models.enumerated() {
            do {
                let advice = try await advisor.advise(on: request, with: model) { [weak self] step in
                    await self?.report(step)
                }
                guard !Task.isCancelled else { return }
                history.removeAll { $0.request == advice.request }
                history.insert(advice, at: 0)
                phase = .answered(advice)
                return
            } catch {
                guard !Task.isCancelled else { return }
                message = Self.message(error)
                // Another model can only help if this one couldn't be used.
                guard case AdvisorError.unavailable(let reason) = error, index + 1 < models.count else { break }
                note = "\(model.name) didn't answer: \(reason)"
            }
        }
        phase = .failed(message)
    }

    private func report(_ step: DiagramAdvisor.Step) {
        guard !Task.isCancelled else { return }
        phase = .working(step)
    }

    static func message(_ error: any Error) -> String {
        switch error {
        case AdvisorError.tooLong: "The question is too long for this model. Shorten it, or use a model that reads more."
        case AdvisorError.refused: "The model declined to answer this question. Try other words."
        case AdvisorError.unsupportedLanguage: "The model doesn't know the language of the question."
        case AdvisorError.unavailable(let reason): reason
        case AdvisorError.nothingFound: "The model found no diagram type for this. Say what your data holds and what a reader should see."
        default: error.localizedDescription
        }
    }
}
