// SPDX-License-Identifier: Apache-2.0
import Diagrams

/// A platform a backend can be linked on.
public enum DiagramPlatform: String, Hashable, Sendable, Codable, CaseIterable, CustomStringConvertible {
    case macOS, iOS, visionOS, linux

    /// The platform this build runs on.
    public static var current: DiagramPlatform {
        #if os(macOS)
        .macOS
        #elseif os(iOS)
        .iOS
        #elseif os(visionOS)
        .visionOS
        #else
        .linux
        #endif
    }

    public var description: String { rawValue }
}

/// A format a backend delivers. Every backend delivers a PDF page; SVG only
/// where the engine draws one.
public enum DiagramOutput: String, Hashable, Sendable, Codable, CaseIterable {
    case pdf, svg
}

/// What a composition knows about one backend, whether or not this build
/// links it: where it can be linked, what it delivers and what it
/// approximates. The registry only knows the backends it holds; a capability
/// also names the ones this platform leaves out, so a host can tell an
/// unavailable backend from invalid input.
public struct BackendCapability: Hashable, Sendable, Codable {
    /// The language the backend draws.
    public var language: DiagramLanguage
    /// The language's name for people.
    public var displayName: String
    /// The Swift package that provides the backend.
    public var package: String
    /// The platforms where the composition links the backend.
    public var platforms: [DiagramPlatform]
    /// The formats the backend delivers.
    public var outputs: [DiagramOutput]
    /// Whether the backend draws for a dark background itself.
    public var supportsDarkAppearance: Bool
    /// Whether the backend reads its own text language or JSON.
    public var sourceFormat: DiagramSourceFormat
    /// What the backend approximates or leaves out, in plain words.
    public var limitations: [String]

    public init(language: DiagramLanguage, displayName: String, package: String, platforms: [DiagramPlatform],
                outputs: [DiagramOutput], supportsDarkAppearance: Bool, sourceFormat: DiagramSourceFormat,
                limitations: [String] = []) {
        self.language = language
        self.displayName = displayName
        self.package = package
        self.platforms = platforms
        self.outputs = outputs
        self.supportsDarkAppearance = supportsDarkAppearance
        self.sourceFormat = sourceFormat
        self.limitations = limitations
    }

    /// Whether the composition links the backend on `platform`.
    public func isLinked(on platform: DiagramPlatform = .current) -> Bool { platforms.contains(platform) }
}

/// Why no backend draws a language.
public enum DiagramUnavailability: Hashable, Sendable, CustomStringConvertible {
    /// No registration and no capability names the language.
    case notRegistered
    /// The composition knows the backend but doesn't link it on this
    /// platform.
    case unsupportedPlatform(current: DiagramPlatform, supported: [DiagramPlatform])
    /// A capability names the backend for this platform, but the injected
    /// registry holds no registration for it.
    case notLinked(package: String)

    public var description: String {
        switch self {
        case .notRegistered: "no backend is registered for this language"
        case .unsupportedPlatform(let current, let supported):
            "the backend is not available on \(current); it is linked on \(supported.map(\.description).joined(separator: ", "))"
        case .notLinked(let package): "\(package) is not registered in this runtime"
        }
    }
}

/// Whether a language can be drawn, and by what.
public enum BackendAvailability: Hashable, Sendable {
    case available(DiagramEngineDescriptor)
    case unavailable(DiagramUnavailability)
}
