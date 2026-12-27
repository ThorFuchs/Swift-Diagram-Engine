import Foundation
import Observation
import Diagrams
import DiagramCatalog
import DiagramPreparation
import DiagramProjection
import JSON

/// The engine's documents as the gallery edits them: one per diagram type
/// with a contract, drawn by every engine that has a recipe for it.
@MainActor @Observable final class ProjectionShowcase {
    let projector: Result<Projector, ProjectionFailure>
    /// The theme contexts the design tokens offer, such as `editorial` and `midnight`.
    let themes: [String]
    /// Whether themes draw in the classic look, with square corners, instead of the rounded one.
    var isClassic = false
    /// Every theme resolved into a document style in the chosen look, in the order of ``themes``.
    var looks: [DocumentLook] { isClassic ? classicLooks : roundedLooks }
    private let roundedLooks: [DocumentLook]
    private let classicLooks: [DocumentLook]
    /// The catalogue's engine IDs and the gallery engines that draw them.
    let catalogueEngines: [String: GalleryEngine]
    /// Edited documents, by diagram type. Edits live only in the running app.
    private var edits: [String: DiagramDocument] = [:]

    init() {
        do {
            let projector = try Projector.bundled()
            self.projector = .success(projector)
            themes = projector.resolver.modifiers["theme"] ?? []
            roundedLooks = themes.compactMap { DocumentLook(theme: $0, projector: projector) }
            classicLooks = themes.compactMap { DocumentLook(theme: $0, isClassic: true, projector: projector) }
            catalogueEngines = Dictionary(projector.catalog.engines.compactMap { engine in
                engine.language.flatMap(GalleryEngine.init(language:)).map { (engine.id, $0) }
            }, uniquingKeysWith: { first, _ in first })
        } catch {
            projector = .failure(ProjectionFailure(String(describing: error)))
            themes = []
            roundedLooks = []
            classicLooks = []
            catalogueEngines = [:]
        }
    }

    var catalog: Catalog? { try? projector.get().catalog }

    /// How many recipes the engine has.
    var recipeCount: Int { (try? projector.get().recipes.recipes.count) ?? 0 }

    /// A theme, resolved into a document style.
    func look(_ theme: String) -> DocumentLook? { looks.first { $0.theme == theme } }

    /// The gallery engine for a catalogue engine ID, such as `antv-g2`.
    func galleryEngine(_ catalogueID: String) -> GalleryEngine? { catalogueEngines[catalogueID] }

    /// A catalogue engine ID as the gallery names it.
    func title(_ catalogueID: String) -> String { galleryEngine(catalogueID)?.title ?? catalogueID }

    // MARK: Documents

    /// The type's document as it is now, in a theme: the catalogue's example,
    /// or the person's edit.
    func document(of specimen: Specimen, theme: String) -> DiagramDocument? {
        var document = edits[specimen.selector.description] ?? original(of: specimen)
        for (key, value) in DocumentLook.context(theme: theme, isClassic: isClassic) { document?.style[key] = value }
        return document
    }

    /// The catalogue's example of the type in any look, whatever the person edits.
    func example(of specimen: Specimen, theme: String, isClassic: Bool) -> DiagramDocument? {
        var document = original(of: specimen)
        for (key, value) in DocumentLook.context(theme: theme, isClassic: isClassic) { document?.style[key] = value }
        return document
    }

    /// A theme in the rounded or the classic look, whichever the gallery draws with.
    func look(_ theme: String, isClassic: Bool) -> DocumentLook? {
        (isClassic ? classicLooks : roundedLooks).first { $0.theme == theme }
    }

    func setDocument(_ document: DiagramDocument, of specimen: Specimen) {
        edits[specimen.selector.description] = document
    }

    func isEdited(_ specimen: Specimen) -> Bool {
        guard let edited = edits[specimen.selector.description], let original = original(of: specimen) else { return false }
        return edited.source != original.source || edited.projection != original.projection
            || edited.presentation != original.presentation
    }

    func reset(_ specimen: Specimen) { edits[specimen.selector.description] = nil }

    private func original(of specimen: Specimen) -> DiagramDocument? {
        try? DiagramDocument(example: specimen)
    }

    /// What keeps the document from being drawn, and what it says that this
    /// type doesn't use. Reads the structure only; projecting checks the values.
    func findings(in document: DiagramDocument) -> (problems: [SelectionFinding], unused: [SelectionFinding]) {
        guard case .success(let projector) = projector else { return ([], []) }
        do {
            return ([], try projector.resolve(projector.prepare(document).document).unused)
        } catch let error as DiagramDocumentError {
            return (error.findings, [])
        } catch {
            return ([], [])
        }
    }

    /// Projects a document onto one engine.
    func project(_ document: DiagramDocument, engine: String) async throws(ProjectionFailure) -> Projection {
        let projector: Projector
        switch self.projector {
        case .success(let value): projector = value
        case .failure(let failure): throw failure
        }
        do {
            return try await projector.project(projector.prepare(document).document, engine: engine)
        } catch let error as ProjectionError {
            throw ProjectionFailure(error)
        } catch let error as DiagramDocumentError {
            throw ProjectionFailure("The document doesn't fit the diagram type:\n"
                + error.findings.map { "• \($0.message) \($0.suggestion)" }.joined(separator: "\n"))
        } catch {
            throw ProjectionFailure(String(describing: error))
        }
    }
}

/// Why a document didn't project.
struct ProjectionFailure: Error, Hashable, Sendable {
    let message: String

    init(_ message: String) { self.message = message }

    init(_ error: ProjectionError) {
        switch error {
        case .invalidPayload(let violations):
            message = "The data doesn't fit the type's schema:\n"
                + violations.map { "• " + String(describing: $0) }.joined(separator: "\n")
        case .semanticViolations(let found):
            message = "The data contradicts the diagram type:\n"
                + found.map { "• \($0.path): \($0.message) \($0.suggestion)" }.joined(separator: "\n")
        case .optionsNotDrawn(let found):
            message = "This engine can't draw everything in the data:\n"
                + found.map { "• \($0.path): \($0.message) \($0.suggestion)" }.joined(separator: "\n")
        case .noRecipe(let specimen, let engine): message = "No \(engine) recipe for \(specimen)."
        case .unknownSelector(let selector): message = "No contract for \(selector)."
        case .engineHasNoLanguage(let engine): message = "The catalogue engine \(engine) has no diagram language."
        case .additionNotAccepted(let addition, let specimen): message = "\(specimen) takes no \(addition)."
        case .additionNotDrawn(let addition, let engine, let engines):
            message = "\(engine) can't draw \(addition). " + (engines.isEmpty ? "No engine draws it for this type yet." : "Use \(engines.joined(separator: " or ")).")
        case .missingStyleRole(let role): message = "The theme has no style role \(role)."
        case .unknownProfile(let name): message = "Swift-Styles has no profile \(name)."
        case .unknownLook(let name): message = "There is no look \(name), only normal and notebook."
        case .missingResource(let resource): message = "Missing resource \(resource)."
        case .template(let detail): message = "The recipe failed: \(detail)"
        }
    }
}
