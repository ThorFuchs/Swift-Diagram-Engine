// SPDX-License-Identifier: Apache-2.0
import Diagrams

/// Why a request didn't draw, in three kinds a host treats differently.
public enum DiagramFailure: Error, Equatable, Sendable, CustomStringConvertible {
    /// No backend draws the language here. The input may be fine; show the
    /// source and say which backend is missing.
    case unavailable(DiagramLanguage, DiagramUnavailability)
    /// The backend rejected the input: ``DiagramError/parse(_:)``,
    /// ``DiagramError/tooLong(limit:)`` or ``DiagramError/invalidOptions(_:)``.
    /// Depends on the request alone, so it is cached.
    case invalidInput(DiagramError)
    /// The backend failed or timed out. Transient: never cached.
    case backendFailure(String)

    /// Maps a registry error.
    public init(_ error: DiagramError) {
        switch error {
        case .unsupportedLanguage(let language): self = .unavailable(language, .notRegistered)
        case .engine(let message): self = .backendFailure(message)
        case .parse, .tooLong, .invalidOptions: self = .invalidInput(error)
        }
    }

    /// Whether the same request can succeed later.
    public var isTransient: Bool {
        if case .backendFailure = self { true } else { false }
    }

    public var description: String {
        switch self {
        case .unavailable(let language, let reason): "No backend draws \(language) diagrams: \(reason)."
        case .invalidInput(let error): error.description
        case .backendFailure(let message): "The diagram backend failed: \(message)"
        }
    }
}

/// A failed render with the request that caused it, so a host can keep
/// showing the original source next to the diagnostic.
public struct DiagramRenderError: Error, Equatable, Sendable, CustomStringConvertible {
    /// The request exactly as it was passed in.
    public let request: DiagramRequest
    public let failure: DiagramFailure

    public init(request: DiagramRequest, failure: DiagramFailure) {
        self.request = request
        self.failure = failure
    }

    /// The source position of a parse error, when the backend names one.
    public var diagnostic: DiagramDiagnostic? {
        if case .invalidInput(.parse(let diagnostic)) = failure { diagnostic } else { nil }
    }

    public var description: String { failure.description }
}
