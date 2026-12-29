// SPDX-License-Identifier: Apache-2.0
import DiagramCatalog
import DiagramEngines
import DiagramPreparation
import DiagramProjection
import DiagramRuntime
import Diagrams
import JSON

extension Failure {
    /// Any error of the modules below as a status with its messages. `source` is the text that a place refers to.
    init(any error: any Error, in source: String? = nil) {
        switch error {
        case let error as Failure: self = error
        case let error as UsageError: self.init(.usage, "\(error); see \(contract.name) help")
        case is CancellationError: self.init(.cancelled, "cancelled")
        case let error as DiagramRenderError: self.init(error)
        case let error as DiagramDocumentError: self.init(error.findings)
        case let error as NoRendererError:
            self.init(.unavailable, "\(error)", suggestion: error.routes.isEmpty ? nil
                : "--engine <id> --source-only writes the source of one of them")
        case let error as ExactPayloadError:
            self.init(.negative, [Message(code: "precision", message: error.description, suggestion: "Allow it with --allow-rounding.")])
        case let error as ProjectionError: self.init(error)
        case let error as JSONFailure: self.init(error, in: source ?? "")
        default: self.init(.internalError, String(describing: error))
        }
    }

    private init(_ error: DiagramRenderError) {
        switch error.failure {
        case .invalidInput(.tooLong): self.init(.limit, error.description)
        case .invalidInput(.parse(let found)):
            self.init(.negative, [Message(code: ExitStatus.negative.code, message: found.message, line: found.line,
                                          column: found.line == nil ? nil : found.column)])
        case .invalidInput: self.init(.negative, error.description)
        case .unavailable: self.init(.unavailable, error.description)
        case .backendFailure: self.init(.backend, error.description)
        }
    }

    private init(_ error: JSONFailure, in source: String) {
        guard !error.isCancellation else { self.init(.cancelled, "cancelled"); return }
        let found = DiagramDiagnostic(json: error, in: source)
        self.init(error.code == .limitExceeded ? .limit : .negative,
                  [Message(code: error.code.rawValue, message: found.message, line: found.line, column: found.column)])
    }

    private init(_ error: ProjectionError) {
        switch error {
        case .semanticViolations(let found):
            self.init(.negative, found.map { Message(code: $0.kind.rawValue, path: $0.path, message: $0.message, suggestion: $0.suggestion) })
        case .optionsNotDrawn(let found):
            self.init(.negative, found.map { Message(code: "option", path: $0.path, message: $0.message, suggestion: $0.suggestion) })
        case .invalidPayload(let violations):
            self.init(.negative, violations.map { Message(code: "schema", path: $0.path, message: $0.message) })
        case .additionNotAccepted(let addition, let specimen):
            self.init(.negative, "\(specimen) takes no \(addition)")
        case .additionNotDrawn(let addition, let engine, let engines):
            self.init(.negative, "\(engine) can't draw \(addition)",
                      suggestion: engines.isEmpty ? nil : "use --engine \(engines.joined(separator: " or "))")
        case .unknownSelector(let type): self.init(.negative, "The catalogue has no diagram type \(type).")
        case .noRecipe(let specimen, let engine): self.init(.unavailable, "\(engine) has no recipe for \(specimen)")
        case .engineHasNoLanguage(let engine): self.init(.unavailable, "\(engine) draws no language of this engine")
        case .unknownProfile(let name): self.init(.negative, "There is no profile \(name).")
        case .unknownLook(let name): self.init(.negative, "There is no look \(name).")
        case .missingStyleRole, .missingResource, .template: self.init(.internalError, String(describing: error))
        }
    }
}
