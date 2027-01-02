// SPDX-License-Identifier: Apache-2.0
#if canImport(ChartGraphicsScene)
import ChartGraphicsCore
import ChartGraphicsScene
import ChartGraphicsStyles
import DesignTokensCore
import Diagrams
import Fonts
import Foundation
import Synchronization
import Typography
#if canImport(CoreText)
import CoreText
#endif
#if canImport(VectorKit)
import VectorKit
#endif

extension ChartGraphicsSource {
    /// The size of a chart without `DiagramRequest.chartSize`, in points.
    public static let defaultSize = DiagramSize(width: 640, height: 400)
    /// The longest side of a chart, in points.
    public static let largestSide = 8192.0

    /// The chart as the shared scene, on every platform. `svg()` writes it, and a `DiagramSceneView` shows it with selection.
    ///
    /// Text is measured with the fonts of Swift-Fonts. Who shows the scene needs the same ones: for a view,
    /// `SceneFonts.catalogue` has them.
    ///
    /// - Parameter size: The size in points. Without it a chart has ``defaultSize``, or more if its data table needs that.
    /// - Throws: `DiagramError`, with the size that a data table needs if it has no room in the chosen one.
    public func scene(size: DiagramSize? = nil) throws -> DiagramScene { try drawing(size: size).scene }

    /// The scene and the fonts that measured it.
    func drawing(size chosen: DiagramSize?) throws -> (scene: DiagramScene, fonts: ChartFonts.Look) {
        let size = chosen ?? Self.defaultSize
        guard size.width <= Self.largestSide, size.height <= Self.largestSide else {
            throw DiagramError.invalidOptions("a chart is at most \(Int(Self.largestSide)) points wide and high")
        }
        do {
            let look = try ChartFonts.shared.look(ChartFonts.Key(profile: profile, theme: theme, style: style))
            let typefaces = try look.typefaces(), pictures = try ScenePicture.pictures(in: request)
            func lay(_ size: DiagramSize) throws -> DiagramScene {
                try DiagramScene(plan, theme: look.theme, typefaces: typefaces, size: .init(width: size.width, height: size.height), pictures: pictures)
            }
            var scene: DiagramScene
            do { scene = try lay(size) } catch ChartSceneError.dataTableNeeds(let needed) {
                let larger = try fitting(needed, from: size, lay)
                guard chosen == nil, let larger else { throw Self.missingTable(in: size, fits: larger.map { DiagramSize(width: $0.size.width, height: $0.size.height) }) }
                scene = larger
            }
            look.nameFallbacks(in: &scene)
            return (scene, look)
        } catch let error as CancellationError {
            throw error
        } catch ChartSceneError.missingPicture(let name) {
            throw DiagramError(chart: ChartThemeError.missingAsset(name))
        } catch ChartSceneError.invalidSize {
            throw DiagramError.invalidOptions("a chart is at least one point wide and high")
        } catch ChartSceneError.unsupported(let reason) {
            throw DiagramError.parse(DiagramDiagnostic(message: reason))
        } catch {
            throw DiagramError(chart: error)
        }
    }

    /// The chart in a size that has room for its table. Titles and names break differently in a larger chart, so it is tried.
    private func fitting(_ needed: SceneSize, from size: DiagramSize, _ lay: (DiagramSize) throws -> DiagramScene) throws -> DiagramScene? {
        var next = Self.size(for: needed, from: size)
        for _ in 0..<4 {
            try Task.checkCancellation()
            guard let larger = next else { return nil }
            do { return try lay(larger) } catch ChartSceneError.dataTableNeeds(let more) { next = Self.size(for: more, from: larger) }
        }
        return nil
    }

    private static func missingTable(in size: DiagramSize, fits: DiagramSize?) -> DiagramError {
        func text(_ size: DiagramSize) -> String { String(format: "%g × %g", size.width, size.height) }
        guard let fits else { return .invalidOptions("the data table has no room in a chart of \(text(size)) points; draw fewer marks, or leave out the table") }
        return .invalidOptions("the data table has no room in a chart of \(text(size)) points; it fits \(text(fits)). Make the chart larger, or leave out the table")
    }

    /// `needed` in whole points. A side that is long enough stays. Nil if no chart is that large.
    private static func size(for needed: SceneSize, from size: DiagramSize) -> DiagramSize? {
        let width = max(size.width, needed.width.rounded(.up)), height = max(size.height, needed.height.rounded(.up))
        guard width <= largestSide, height <= largestSide, width > size.width || height > size.height else { return nil }
        return DiagramSize(width: width, height: height)
    }
}

/// Themes and fonts of charts. Both take a moment to load, so they stay for the next chart.
final class ChartFonts: Sendable {
    static let shared = ChartFonts()

    struct Key: Hashable {
        let profile: DiagramProfile, theme: ChartTheme.Context
        var style: ChartStyle?
    }

    /// A theme with the fonts it names.
    struct Look: Sendable {
        let theme: ChartTheme
        let fonts: ChartFonts
    }

    private struct State {
        var looks: [Key: Look] = [:]
        var stacks: [SceneFont: FontStack] = [:]
    }

    let resolver = Result { try FaceResolver.bundled() }
    private let state = Mutex(State())

    func look(_ key: Key) throws -> Look {
        if let known = state.withLock({ $0.looks[key] }) { return known }
        let plain = try ChartTheme(profile: key.profile, context: key.theme)
        var look = Look(theme: key.style.map(plain.styled) ?? plain, fonts: self)
        // A family without the weights of the profile, or in a pack that is not linked, leaves the fonts of the profile.
        if var style = key.style, style.fontFamily != nil, (try? look.typefaces()) == nil {
            style.fontFamily = nil
            look = Look(theme: plain.styled(style), fonts: self)
        }
        state.withLock { state in
            // A host that lets people change a style would otherwise keep every step of it.
            if state.looks.count >= 16 { state.looks.removeAll() }
            state.looks[key] = look
        }
        return look
    }

    func stack(_ font: SceneFont) throws -> FontStack {
        var key = font
        key.fallbacks = nil
        if let known = state.withLock({ $0.stacks[key] }) { return known }
        let resolver = try resolver.get()
        guard let family = font.family, let query = resolver.query(familyNamed: family) else { throw DiagramError.engine("the font \(font.family ?? "") is missing") }
        let stack = try resolver.fontStack(FaceRequest(query, weight: font.weight, size: 12))
        state.withLock { state in
            if state.stacks.count >= 32 { state.stacks.removeAll() }
            state.stacks[key] = stack
        }
        return stack
    }

    func reset() { state.withLock { $0 = State() } }
}

extension ChartFonts.Look {
    /// What a chart measures its texts with.
    func typefaces() throws -> ChartTypefaces {
        try ChartTypefaces(theme) { font, size in
            let stack = try fonts.stack(font), metrics = stack.base.metrics, scale = size / Double(metrics.unitsPerEm)
            return ChartFontMetrics(ascent: metrics.ascender * scale, descent: -metrics.descender * scale) { Self.width(of: $0, in: stack, size: size) }
        }
    }

    /// The width of a line. Characters that no font of the catalogue has, such as an emoji, come from the system.
    private static func width(of text: String, in stack: FontStack, size: Double) -> Double {
        if let width = try? stack.width(of: text, size: size) { return width }
        return stack.runs(in: text).reduce(0) { sum, run in
            if let width = try? stack.width(of: run.text, size: size) { return sum + width }
            #if canImport(CoreText)
            if let font = try? run.face.coreTextFont(size: size) {
                let line = CTLineCreateWithAttributedString(NSAttributedString(string: run.text, attributes: [.init(kCTFontAttributeName as String): font]))
                return sum + CTLineGetTypographicBounds(line, nil, nil, nil)
            }
            #endif
            // Nobody knows the font of the viewer. Such characters are mostly as wide as they are high.
            return sum + run.text.reduce(0) { $0 + ((try? stack.width(of: String($1), size: size)) ?? size) }
        }
    }

    private func texts(of key: String, in scene: DiagramScene) -> [String] {
        scene.nodes.compactMap { if case .text(let text) = $0, text.font == key { text.string } else { nil } }
    }

    /// Names only the fallbacks that the texts need, so that the SVG doesn't list fonts nobody uses.
    func nameFallbacks(in scene: inout DiagramScene) {
        for (key, font) in scene.resources.fonts {
            guard let stack = try? fonts.stack(font) else { continue }
            let used = stack.faces(for: texts(of: key, in: scene)).dropFirst().compactMap(\.familyName)
            if !used.isEmpty { scene.resources.fonts[key]?.fallbacks = used }
        }
    }

    #if canImport(VectorKit)
    /// A renderer with the fonts of the scene, and with those of the system for characters that they lack.
    func renderer(for scene: DiagramScene) throws -> VectorRenderer {
        var files: [Data] = [], families: Set<String> = [], needsSystem = false
        for (key, font) in scene.resources.fonts {
            let stack = try fonts.stack(font), texts = texts(of: key, in: scene)
            guard !texts.isEmpty else { continue }
            for face in stack.faces(for: texts) {
                if !files.contains(face.fontData) { files.append(face.fontData) }
                if let name = face.familyName { families.insert(name) }
            }
            needsSystem = needsSystem || texts.contains { (try? stack.width(of: $0, size: 12)) == nil }
        }
        guard needsSystem else { return VectorRenderer(fonts: try VectorFontSet(fonts: files, sansSerif: files.isEmpty ? nil : 0)) }
        let catalog = try FontCatalog.bundled()
        for family in catalog.runtimeFamilies where families.contains(where: { name in catalog.entries.contains { $0.familyID == family.familyID && $0.displayName == name } }) {
            // Registering a file twice fails, which changes nothing.
            for face in family.faces { _ = CTFontManagerRegisterFontsForURL(try catalog.url(of: face) as CFURL, .process, nil) }
        }
        return VectorRenderer(fonts: .coreText(families: families.sorted()))
    }
    #endif
}
#endif
