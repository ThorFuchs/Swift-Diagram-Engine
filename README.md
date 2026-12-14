# Swift-Diagrams

One Swift API for the diagram engines of the Swift diagram family. Swift-Diagrams
routes a diagram's source to the engine for its language and returns the same
artwork for all of them: one vector PDF page, the engine's SVG, the size in
points and the engine version.

| Language | Fence | Files | Engine package | Status |
| --- | --- | --- | --- | --- |
| Mermaid | `mermaid` | `.mmd`, `.mermaid` | [Swift-Mermaid](https://github.com/ThorFuchs/Swift-Mermaid) | linked |
| Vega-Lite | `vega-lite` | `.vl.json` | [Swift-Vega-Lite](https://github.com/ThorFuchs/Swift-Vega-Lite) | linked (revision pin) |
| ECharts | `echarts` | `.echarts.json` | [Swift-ECharts](https://github.com/ThorFuchs/Swift-ECharts) | linked |
| AntV G2 | `g2` | `.g2.json` | [Swift-AntV](https://github.com/ThorFuchs/Swift-AntV) | linked on macOS and iOS (revision pin) |
| Graphviz | `dot`, `graphviz` | `.dot`, `.gv` | [Swift-GraphViz](https://github.com/ThorFuchs/Swift-GraphViz) | adapter ready, waits for the first release |
| PlantUML | `plantuml` | `.puml`, `.plantuml`, … | [Swift-PlantUML](https://github.com/ThorFuchs/Swift-PlantUML) | adapter ready, waits for Swift-GraphViz |

Every engine runs locally and offline; see each package for its host,
security model and limits.

## Products

- **`Diagrams`**: the engine-free core. `DiagramLanguage`, `DiagramRequest`,
  `DiagramArtwork`, `DiagramError`, the `DiagramEngine` protocol and the
  `DiagramRegistry`. Packages that only route diagrams depend on this alone.
- **`DiagramEngines`**: the adapters for the engine packages and
  `DiagramRegistry.standard()`. Apps depend on this.

## Usage

```swift
import Diagrams
import DiagramEngines

let registry = DiagramRegistry.standard()   // creates no engine yet

// A fenced code block: the whole info string must name the language exactly.
if let language = registry.language(forFence: info) {
    let request = DiagramRequest(language: language, source: code, appearance: .dark)
    if let result = registry.cached(request) {
        show(result)                          // drawn before: no progress state
    } else {
        do {
            show(.success(try await registry.render(request)))
        } catch let error as DiagramError {
            show(.failure(error))             // keep the source; .parse has a position
        }
    }
}
```

- **Lazy engines.** A registry holds registrations. It creates an engine when
  the first diagram of its language is drawn or prewarmed, so a document
  without diagrams loads nothing. `unload()` releases them under memory
  pressure.
- **Requests are cache keys.** Equal requests to the same `engineVersion` draw
  identical artwork. `cached(_:)` answers from the engines' caches without
  drawing; artwork and parse errors are cached, engine failures aren't
  (`DiagramError.isTransient`).
- **Errors.** One `DiagramError` for every engine: `parse` with a 1-based line
  and column and a UTF-16 offset into the caller's source, `tooLong`,
  `invalidOptions`, `engine` (transient) and `unsupportedLanguage`.
  Cancellation is always `CancellationError`.
- **Appearance.** `.light` or `.dark`. Engines without a dark theme
  (`supportsDarkAppearance == false`, Graphviz) draw for a light background.
- **Charts.** ECharts and G2 charts have no intrinsic size; `chartSize` sets
  it when the source doesn't (default 640 × 400 points).
- **Your own engine.** Conform a class to `DiagramEngine` and add a
  `DiagramRegistry.Registration` with its descriptor.

## Requirements

macOS 15, iOS 18 or visionOS 2, Swift 6.4. AntV G2, Graphviz and PlantUML link
Swift-VectorKit's Rust bridge and are macOS and iOS only.

## Releasing

A versioned package can't depend on a revision. Before Swift-Diagrams 0.1.0
is tagged, Swift-Vega-Lite and Swift-AntV need releases and their pins in
`Package.swift` become `from:` requirements.

## Licence

Apache License 2.0. The engine packages bundle third-party engines under their
own licences (among them elkjs under EPL-2.0 in Swift-Mermaid); each package's
`Licenses/` folder lists them, and apps must ship those notices.
