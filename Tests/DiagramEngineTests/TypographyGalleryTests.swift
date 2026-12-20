// SPDX-License-Identifier: Apache-2.0
// Typography Integration Wave 1 (#10): the four shared gallery requests through the standard
// registry and runtime, drawn by TypographyDiagrams with the native Swift-Typography provider.
// Runs wherever the adapter is linked (macOS, iOS, Linux); PDF only on Apple platforms.
import DiagramEngines
import DiagramProjection
import DiagramRuntime
import Diagrams
import Foundation
import Testing
#if canImport(TypographyDiagrams)
import TypographyDiagrams
import TypographyGraphics
#endif

@MainActor
@Suite(.serialized)
struct TypographyGalleryTests {
    static let language = DiagramLanguage(id: "typography")!
    static let sourceSans = "08df266400933d3178d081a45f94a08814c3e55b4b7dd2e0ff69cb1329f13ab6"
    static let cascadia = "7498d9174e5d41203ed3025415ee5a19069f4bb87b06828596991e4c8ced67d1"

    /// The gallery's copies of Swift-Typography-Graphics `Examples/Galleries` (see SOURCE.json there).
    static var examples: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Apps/DiagramGallery/Sources/DiagramGallery/Resources/Examples/typography")
    }

    /// Expected per cell: profile, face hash, page size in points (from the snapshot reference run).
    static let cells: [(file: String, profile: String, sha: String, width: Double, height: Double)] = [
        ("cascadia-mono-anatomy.typography.json", "typography.geometry.glyph-anatomy", cascadia, 560, 554.875),
        ("cascadia-mono-grid.typography.json", "typography.repertoire.glyph-grid", cascadia, 480, 389.609),
        ("source-sans-3-anatomy.typography.json", "typography.geometry.glyph-anatomy", sourceSans, 560, 607.32),
        ("source-sans-3-grid.typography.json", "typography.repertoire.glyph-grid", sourceSans, 480, 388.256),
    ]

    var linked: Bool { DiagramRegistry.standard().descriptor(for: Self.language) != nil }

    @Test func routesTheTypographyLanguage() throws {
        let capability = try #require(DiagramRegistry.standardCapabilities.first { $0.language == Self.language })
        guard capability.isLinked() else { return }
        let registry = DiagramRegistry.standard()
        #expect(registry.language(forFence: "typography") == Self.language)
        #expect(registry.language(forFileName: "source-sans-3-grid.typography.json") == Self.language)
        #expect(registry.language(forFileName: "chart.json") != Self.language, "plain JSON is not claimed")
        let descriptor = try #require(registry.descriptor(for: Self.language))
        #expect(descriptor.upstreamVersion == DiagramRegistry.typographyProviderVersion)
        #expect(descriptor.package == "Swift-Typography-Graphics")
    }

    @Test func drawsTheFourSharedSpecimensNatively() async throws {
        guard linked else { return }
        let runtime = DiagramRuntime.standard()
        for cell in Self.cells {
            let source = try String(contentsOf: Self.examples.appendingPathComponent(cell.file), encoding: .utf8)
            let language = try #require(runtime.registry.language(forFileName: cell.file))
            let request = DiagramRequest(language: language, source: source)
            #if canImport(Darwin)
            let artwork = try await runtime.render(request)
            #expect(artwork.pdf.starts(with: Data("%PDF".utf8)), "\(cell.file)")
            #expect(artwork.width == cell.width && artwork.height == cell.height, "\(cell.file)")
            let svg = try #require(artwork.svg)
            #expect(artwork.engineVersion.contains(DiagramRegistry.typographyProviderVersion) ||
                    runtime.registry.descriptor(for: language)?.upstreamVersion == DiagramRegistry.typographyProviderVersion)
            Evidence.record("typography \(cell.file)", artwork)
            #else
            // Linux: the adapter draws SVG; the artwork (with PDF) is an Apple capability.
            do {
                _ = try await runtime.render(request)
                Issue.record("\(cell.file): a PDF artwork on Linux")
            } catch {}
            let svg = try #require(try? Self.linuxSVG(source))
            #endif
            #expect(svg.contains("<svg"), "\(cell.file)")
            #expect(svg.contains("<path"), "\(cell.file): glyph outlines drawn")
        }
    }

    @Test func aWrongFaceHashIsNeverSubstituted() async throws {
        guard linked else { return }
        let source = try String(contentsOf: Self.examples.appendingPathComponent("source-sans-3-anatomy.typography.json"),
                                encoding: .utf8).replacingOccurrences(of: Self.sourceSans, with: Self.cascadia)
        #if canImport(Darwin)
        await #expect(throws: (any Error).self) {
            try await DiagramRegistry.standard().render(DiagramRequest(language: Self.language, source: source))
        }
        #elseif canImport(TypographyDiagrams)
        #expect(throws: DiagramError.self) { try Self.linuxSVG(source) }
        #expect(throws: Never.self) { try Self.linuxSVG(source.replacingOccurrences(of: Self.cascadia, with: Self.sourceSans)) }
        #endif
    }

    @Test func aDocumentStyleIsRejectedNotIgnored() async throws {
        guard linked else { return }
        let source = try String(contentsOf: Self.examples.appendingPathComponent("cascadia-mono-grid.typography.json"),
                                encoding: .utf8)
        let request = DiagramRequest(language: Self.language, source: source, style: DiagramStyle())
        #if canImport(Darwin)
        await #expect(throws: DiagramError.self) { try await DiagramRegistry.standard().render(request) }
        #elseif canImport(TypographyDiagrams)
        let options = TypographyDiagramOptions(provider: try NativeFontProvider.bundled(),
                                               providerVersion: DiagramRegistry.typographyProviderVersion)
        #expect(throws: DiagramError.self) { try TypographyDiagramEngine.drawing(for: request, options: options) }
        #endif
    }

    /// `ThemeReach.none`: switching the design-token theme leaves the four
    /// specimens unchanged, from the request (face, scalars, `emSize`,
    /// appearance) to the drawing.
    @Test func aThemeSwitchDoesNotChangeTheSpecimen() async throws {
        #expect(ThemedSource.reach(of: Self.language) == .none)
        let projector = try Projector.bundled()
        let themes = projector.resolver.modifiers["theme"] ?? []
        #expect(themes.count >= 2, "at least two themes to switch between")
        for cell in Self.cells {
            let source = try String(contentsOf: Self.examples.appendingPathComponent(cell.file), encoding: .utf8)
            let plain = DiagramRequest(language: Self.language, source: source)
            var drawings: Set<String> = []
            for theme in themes {
                let themed = try projector.themedRequest(plain, theme: ["theme": theme])
                #expect(themed == plain, "\(cell.file) in \(theme)")
                guard linked else { continue }
                #if canImport(Darwin)
                let artwork = try await DiagramRegistry.standard().render(themed)
                #expect(artwork.width == cell.width && artwork.height == cell.height, "\(cell.file) in \(theme)")
                drawings.insert(try #require(artwork.svg))
                #elseif canImport(TypographyDiagrams)
                drawings.insert(try Self.linuxSVG(themed.source))
                #endif
            }
            if linked { #expect(drawings.count == 1, "\(cell.file): one drawing in every theme") }
        }
    }

    #if !canImport(Darwin) && canImport(TypographyDiagrams)
    /// The SVG path on Linux: the same engine and provider as the registration, without PDF.
    static func linuxSVG(_ source: String) throws -> String {
        let options = TypographyDiagramOptions(provider: try NativeFontProvider.bundled(),
                                               providerVersion: DiagramRegistry.typographyProviderVersion)
        return try TypographyDiagramEngine.drawing(for: DiagramRequest(language: language, source: source), options: options).svg
    }
    #endif
}
