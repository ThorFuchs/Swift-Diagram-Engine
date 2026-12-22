// SPDX-License-Identifier: Apache-2.0
// Typography Integration Wave 1 (#10): the four shared gallery requests through the standard
// registry and runtime, drawn by TypographyDiagrams with the native Swift-Typography provider.
// On Apple platforms through the runtime. On Linux the runtime reports the language as unavailable (#26) and
// the tests draw the SVG with the adapter itself.
import DiagramCatalog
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

    /// The gallery's copies of Swift-Typography-Graphics `Examples/Catalog` (see SOURCE.json there).
    static var examples: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Apps/DiagramGallery/Sources/DiagramGallery/Resources/Examples/typography")
    }

    /// Expected per cell: profile, face hash, page size in points (from the snapshot reference run).
    static let cells: [(file: String, profile: String, sha: String, width: Double, height: Double)] = [
        ("glyph-anatomy/advanced-cascadia-mono-g.typography.json", "typography.geometry.glyph-anatomy", cascadia, 560, 554.875),
        ("glyph-grid/variation-cascadia-mono-latin-greek-digits.typography.json", "typography.repertoire.glyph-grid", cascadia, 480, 389.609),
        ("glyph-anatomy/simple-source-sans-g.typography.json", "typography.geometry.glyph-anatomy", sourceSans, 560, 607.32),
        ("glyph-grid/simple-source-sans-latin-greek-digits.typography.json", "typography.repertoire.glyph-grid", sourceSans, 480, 388.256),
    ]

    /// Whether this build can draw the specimens at all: through the registry, or as SVG with the adapter.
    var drawable: Bool {
        #if !canImport(Darwin) && canImport(TypographyDiagrams)
        true
        #else
        DiagramRegistry.standard().descriptor(for: Self.language) != nil
        #endif
    }

    @Test func routesTheTypographyLanguage() throws {
        let capability = try #require(DiagramRegistry.standardCapabilities.first { $0.language == Self.language })
        guard capability.isLinked() else { return }
        let registry = DiagramRegistry.standard()
        #expect(registry.language(forFence: "typography") == Self.language)
        #expect(registry.language(forFileName: "glyph-grid/simple-source-sans-latin-greek-digits.typography.json") == Self.language)
        #expect(registry.language(forFileName: "chart.json") != Self.language, "plain JSON is not claimed")
        let descriptor = try #require(registry.descriptor(for: Self.language))
        #expect(descriptor.upstreamVersion == DiagramRegistry.typographyProviderVersion)
        #expect(descriptor.package == "Swift-Typography-Graphics")
    }

    @Test func drawsTheFourSharedSpecimensNatively() async throws {
        guard drawable else { return }
        let runtime = DiagramRuntime.standard()
        for cell in Self.cells {
            let source = try String(contentsOf: Self.examples.appendingPathComponent(cell.file), encoding: .utf8)
            #if canImport(Darwin)
            let language = try #require(runtime.registry.language(forFileName: cell.file))
            let request = DiagramRequest(language: language, source: source)
            let artwork = try await runtime.render(request)
            #expect(artwork.pdf.starts(with: Data("%PDF".utf8)), "\(cell.file)")
            #expect(artwork.width == cell.width && artwork.height == cell.height, "\(cell.file)")
            let svg = try #require(artwork.svg)
            #expect(artwork.engineVersion.contains(DiagramRegistry.typographyProviderVersion) ||
                    runtime.registry.descriptor(for: language)?.upstreamVersion == DiagramRegistry.typographyProviderVersion)
            Evidence.record("typography \(cell.file)", artwork)
            #else
            // Linux: the adapter draws SVG, but an artwork needs a PDF. The runtime says so up front.
            let request = DiagramRequest(language: Self.language, source: source)
            let reason = DiagramUnavailability.unsupportedPlatform(current: .linux, supported: [.macOS, .iOS])
            #expect(runtime.availability(of: Self.language) == .unavailable(reason))
            await #expect(throws: DiagramRenderError(request: request, failure: .unavailable(Self.language, reason))) {
                try await runtime.render(request)
            }
            let svg = try #require(try? Self.linuxSVG(source))
            #endif
            #expect(svg.contains("<svg"), "\(cell.file)")
            #expect(svg.contains("<path"), "\(cell.file): glyph outlines drawn")
        }
    }

    @Test func aWrongFaceHashIsNeverSubstituted() async throws {
        guard drawable else { return }
        let source = try String(contentsOf: Self.examples.appendingPathComponent("glyph-anatomy/simple-source-sans-g.typography.json"),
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
        guard drawable else { return }
        let source = try String(contentsOf: Self.examples.appendingPathComponent("glyph-grid/variation-cascadia-mono-latin-greek-digits.typography.json"),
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
                guard drawable else { continue }
                #if canImport(Darwin)
                let artwork = try await DiagramRegistry.standard().render(themed)
                #expect(artwork.width == cell.width && artwork.height == cell.height, "\(cell.file) in \(theme)")
                drawings.insert(try #require(artwork.svg))
                #elseif canImport(TypographyDiagrams)
                drawings.insert(try Self.linuxSVG(themed.source))
                #endif
            }
            if drawable { #expect(drawings.count == 1, "\(cell.file): one drawing in every theme") }
        }
    }

    // MARK: - Catalogue projection (P1)

    /// The catalogue engine whose recipes write typography requests.
    static let engine = "typography-graphics"

    /// A gallery request as projector input: the profile selects the catalogue
    /// specimen, data and properties go in unchanged.
    static func input(_ raw: JSONValue, theme: String = "editorial", projector: Projector) throws -> ProjectionInput {
        let profile = try #require(raw["profile"]?.stringValue)
        let selector = try #require(projector.catalog.selectors(forProfileID: profile).first)
        return ProjectionInput(selector: selector, data: try #require(raw["data"]),
                               parameters: raw["properties"], theme: ["theme": theme])
    }

    static func raw(_ file: String) throws -> (source: String, json: JSONValue) {
        let source = try String(contentsOf: examples.appendingPathComponent(file), encoding: .utf8)
        return (source, try JSONValue(json: source))
    }

    /// Cells that show no glyph for a requested scalar. A valid SVG with an
    /// expected scalar unmapped is a failure, not a drawing.
    static func missingGlyphCells(_ svg: String) -> Int {
        [">Unmapped</text>", ">Not inspected</text>"].map { svg.components(separatedBy: $0).count - 1 }.reduce(0, +)
    }

    /// One request through the standard registration: on Apple the artwork
    /// (PDF, SVG and page size), on Linux the adapter's SVG drawing.
    static func draw(_ request: DiagramRequest) async throws -> (svg: String, width: Double?, height: Double?) {
        #if canImport(Darwin)
        let artwork = try await DiagramRegistry.standard().render(request)
        #expect(artwork.pdf.starts(with: Data("%PDF".utf8)))
        return (try #require(artwork.svg), artwork.width, artwork.height)
        #elseif canImport(TypographyDiagrams)
        return (try linuxSVG(request: request), nil, nil)
        #else
        throw DiagramError.unsupportedLanguage(request.language)
        #endif
    }

    /// Raw and projected: each of the four shared requests, projected from its
    /// data and properties through the catalogue, is the same request (JSON-equal
    /// source, same language, no style, default appearance) and draws the same.
    @Test func projectedRequestsEqualTheRawGalleryRequests() async throws {
        let projector = try Projector.bundled()
        let registry = DiagramRegistry.standard()
        for cell in Self.cells {
            let (source, json) = try Self.raw(cell.file)
            let projection = try await projector.project(Self.input(json, projector: projector), engine: Self.engine)
            #expect(projection.specimen == cell.profile && projection.engine == Self.engine, "\(cell.file)")
            #expect(try JSONValue(json: projection.request.source) == json, "\(cell.file): projected source")
            let raw = DiagramRequest(language: registry.language(forFileName: cell.file) ?? Self.language, source: source)
            var expected = raw
            expected.source = projection.request.source
            #expect(projection.request == expected, "\(cell.file): language, appearance, size and style as raw")
            guard drawable else { continue }
            let drawnRaw = try await Self.draw(raw)
            let drawnProjected = try await Self.draw(projection.request)
            #expect(drawnRaw.svg == drawnProjected.svg, "\(cell.file): identical drawing")
            #expect(drawnRaw.width == drawnProjected.width && drawnRaw.height == drawnProjected.height, "\(cell.file)")
            #if canImport(Darwin)
            #expect(drawnProjected.width == cell.width && drawnProjected.height == cell.height, "\(cell.file)")
            #endif
            #expect(drawnProjected.svg.contains("<path"), "\(cell.file): glyph outlines drawn")
            #expect(Self.missingGlyphCells(drawnProjected.svg) == 0, "\(cell.file): every expected scalar mapped")

            // An explicit style on the projected request is still diagnosed by the adapter.
            var styled = projection.request
            styled.style = DiagramStyle()
            await #expect(throws: (any Error).self, "\(cell.file): explicit style") { _ = try await Self.draw(styled) }
        }
    }

    /// Under every theme the projected typography request is the raw one.
    @Test func projectionUnderEveryThemeLeavesTheSourceAlone() async throws {
        let projector = try Projector.bundled()
        let themes = projector.resolver.modifiers["theme"] ?? []
        #expect(themes.count >= 2)
        for cell in Self.cells {
            let (_, json) = try Self.raw(cell.file)
            var requests: Set<DiagramRequest> = []
            for theme in themes {
                let projection = try await projector.project(Self.input(json, theme: theme, projector: projector),
                                                             engine: Self.engine)
                #expect(try JSONValue(json: projection.request.source) == json, "\(cell.file) in \(theme)")
                requests.insert(projection.request)
            }
            #expect(requests.count == 1, "\(cell.file): one request in every theme")
        }
    }

    /// The catalogue rejects a malformed face hash and missing scalars before
    /// any request exists.
    @Test func invalidTypographyPayloadsAreNotProjected() async throws {
        let projector = try Projector.bundled()
        for cell in Self.cells {
            let (_, json) = try Self.raw(cell.file)
            let input = try Self.input(json, projector: projector)
            let font = try #require(input.data["font"]?.objectValue)
            let key = cell.profile.hasSuffix("glyph-grid") ? "scalars" : "glyph"
            var cases: [(String, JSONValue)] = []
            for hash in [cell.sha.uppercased(), String(cell.sha.dropLast()), cell.sha + "0", "sha256:" + cell.sha] {
                var data = try #require(input.data.objectValue)
                var bad = font
                bad["sha256"] = .string(hash)
                data["font"] = .object(bad)
                cases.append(("sha256 \(hash.prefix(12))…", .object(data)))
            }
            var missing = try #require(input.data.objectValue)
            missing[key] = nil
            cases.append(("missing \(key)", .object(missing)))
            for (name, data) in cases {
                var bad = input
                bad.data = data
                do {
                    _ = try await projector.project(bad, engine: Self.engine)
                    Issue.record("\(cell.file): \(name) was projected")
                } catch ProjectionError.invalidPayload(let violations) {
                    #expect(!violations.isEmpty, "\(cell.file): \(name)")
                } catch {
                    Issue.record("\(cell.file): \(name): \(error)")
                }
            }
            var properties = input
            properties.parameters = .object((input.parameters?.objectValue ?? [:]).merging(["style": .object([:])]) { $1 })
            await #expect(throws: ProjectionError.self, "\(cell.file): style is no property") {
                try await projector.project(properties, engine: Self.engine)
            }
        }
    }

    /// A well-formed hash of the other face projects, and drawing fails: the
    /// provider never substitutes a face.
    @Test func theOtherFacesHashFailsToDrawAfterProjection() async throws {
        let projector = try Projector.bundled()
        for cell in Self.cells {
            let (_, json) = try Self.raw(cell.file)
            var input = try Self.input(json, projector: projector)
            var data = try #require(input.data.objectValue)
            var font = try #require(data["font"]?.objectValue)
            font["sha256"] = .string(cell.sha == Self.sourceSans ? Self.cascadia : Self.sourceSans)
            data["font"] = .object(font)
            input.data = .object(data)
            let projection = try await projector.project(input, engine: Self.engine)
            guard drawable else { continue }
            await #expect(throws: (any Error).self, "\(cell.file): no substitution") {
                _ = try await Self.draw(projection.request)
            }
        }
    }

    /// A scalar the face does not map: the anatomy fails to draw, and the grid
    /// draws a valid SVG with an "Unmapped" cell, which this suite counts as a failure.
    @Test func anUnmappedExpectedScalarIsAFailure() async throws {
        let projector = try Projector.bundled()
        let absent = "U+0915" // DEVANAGARI LETTER KA: in neither face
        for cell in Self.cells {
            let (_, json) = try Self.raw(cell.file)
            var input = try Self.input(json, projector: projector)
            var data = try #require(input.data.objectValue)
            let grid = cell.profile.hasSuffix("glyph-grid")
            if grid {
                data["scalars"] = .array((data["scalars"]?.arrayValue ?? []) + [.string(absent)])
            } else {
                data["glyph"] = .string(absent)
            }
            input.data = .object(data)
            let projection = try await projector.project(input, engine: Self.engine)
            guard drawable else { continue }
            if grid {
                let drawn = try await Self.draw(projection.request)
                #expect(drawn.svg.contains("<svg"), "\(cell.file): a valid SVG")
                #expect(Self.missingGlyphCells(drawn.svg) == 1, "\(cell.file): the unmapped scalar is detected")
            } else {
                await #expect(throws: (any Error).self, "\(cell.file): missing glyph") {
                    _ = try await Self.draw(projection.request)
                }
            }
        }
    }

    #if !canImport(Darwin) && canImport(TypographyDiagrams)
    /// The SVG path on Linux: the same engine and provider as the registration, without PDF.
    static func linuxSVG(_ source: String) throws -> String {
        try linuxSVG(request: DiagramRequest(language: language, source: source))
    }

    /// The Linux SVG for a whole request, style and appearance included.
    static func linuxSVG(request: DiagramRequest) throws -> String {
        let options = TypographyDiagramOptions(provider: try NativeFontProvider.bundled(),
                                               providerVersion: DiagramRegistry.typographyProviderVersion)
        return try TypographyDiagramEngine.drawing(for: request, options: options).svg
    }
    #endif
}
