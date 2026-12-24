# ADR 0001 · Two diagram inputs, one rendering contract

Accepted target · 2026-12-19 · [Implementation brief](../AGENTS.md)

A document can contain a Mermaid diagram or ask for a chart of measured values. Both clients need the same renderer selection, error handling and artwork. Only the data-driven path needs schema validation, profile selection and recipe projection.

```mermaid
flowchart TD
    A["Raw source + language"] --> Q["DiagramKit request"]
    B["Typed data + context + parameters"] --> C["Catalog and schema"]
    C --> P["Recipe and style projection"]
    P --> Q
    Q --> R["Runtime and DiagramKit registry"]
    R --> E["Selected language renderer"]
    E --> X["Artwork or typed diagnostic"]
    X --> H["API, CLI and optional native views"]
```

Arrows represent runtime flow. Each renderer depends on the independent DiagramKit contract. Registration happens at the composition boundary. Renderers must remain usable without this package.

## Preserve the public surface

Start from [Swift-Diagrams](https://github.com/ThorFuchs/Swift-Diagrams/blob/8a766534ba3a009bad378cebc789ea5b3deeacd0/Package.swift). Keep the four existing products importable independently. Assemble the runtime, a CLI using the same API, documentation, examples and optional SwiftUI views here.

| Product | Responsibility | Keep outside |
|---|---|---|
| [Diagrams](https://github.com/ThorFuchs/Swift-Diagrams/blob/8a766534ba3a009bad378cebc789ea5b3deeacd0/Sources/Diagrams/Diagrams.swift) | Lightweight access to [DiagramKit requests](https://github.com/ThorFuchs/Swift-DiagramKit/blob/7ea94f9776be2a2f4d5bfcfc119bc9c83c0b0b75/Sources/DiagramKit/DiagramRequest.swift), [artwork](https://github.com/ThorFuchs/Swift-DiagramKit/blob/7ea94f9776be2a2f4d5bfcfc119bc9c83c0b0b75/Sources/DiagramKit/DiagramArtwork.swift) and [registry](https://github.com/ThorFuchs/Swift-DiagramKit/blob/7ea94f9776be2a2f4d5bfcfc119bc9c83c0b0b75/Sources/DiagramKit/DiagramRegistry.swift) | Catalog data, Liquid and backend registration |
| DiagramCatalog | Families, selectors, specimens and validation rules. The schemas come from [Swift-Diagram-Catalog](https://github.com/ThorFuchs/Swift-Diagram-Catalog) | Renderer implementations and application state |
| [DiagramProjection](https://github.com/ThorFuchs/Swift-Diagrams/blob/8a766534ba3a009bad378cebc789ea5b3deeacd0/Sources/DiagramProjection/Projector.swift) | Map valid input, parameters and semantic styles to a renderer request using a recipe | Rendering, file IO and document-specific behavior |
| [DiagramEngines](https://github.com/ThorFuchs/Swift-Diagrams/blob/8a766534ba3a009bad378cebc789ea5b3deeacd0/Sources/DiagramEngines/StandardEngines.swift) | Adapters and explicit registrations for the linked backends | Grammar ownership and UI navigation |

Keep the runtime usable with an injected registry. Place default registrations in the full product. Separate target dependencies from the SwiftPM resolution graph and measure both before claiming a minimal client. Preserve actor isolation of each provider. A host should be able to request artwork without a view or app lifecycle.

## Contracts to prove

- Raw sources retain language and text. Mermaid and PlantUML require no template. Expose linked capabilities by platform and version, including widget and composition where present. Report an unavailable backend distinctly from invalid input. Keep the original request available to diagnostics.
- Structured input distinguishes missing, null, empty string and exact numbers. The current projection uses an encoder and Liquid conversion. Probe numeric and Unicode fidelity before replacing it. Evaluate a Swift-JSON value path for data, context and parameters. Keep layout numbers and style tokens separate. Test schema dialect, defaults, format treatment and error locations against existing catalog behavior.
- Preserve identifier `9007199254740993` and decimal `0.10000000000000000001` through the stages that promise exact data. Use schema-directed text for identifiers. Convert to floating point only where an explicit geometry or backend policy permits it. Report the field path on loss. Verify generated specifications before rendering. Test distinct UTF-8 keys as well as equivalent visual labels.
- Reuse design tokens, color, typography and font providers through narrow contracts. Translate roles to supported paint and text capabilities. A backend must disclose approximation or unsupported features. Keep the original PDF and optional SVG and dimensions. Require a real conversion path before claiming another format.
- Share work for equal resolved requests. Include the backend and version, effective style, appearance, font and resource identity, size and output requirements where they affect the result. Bound work and cache cost. Cancel a subscriber without starving other users of the same request. The host rejects obsolete completions. Markdown block IDs remain with the host.

## Independent extensions

Track [typed style capabilities](https://github.com/ThorFuchs/Swift-Diagrams/issues/8) and [typography registration](https://github.com/ThorFuchs/Swift-Diagrams/issues/16) at their existing discussion points. Qualify the [graphics adapter](https://github.com/ThorFuchs/Swift-Typography-Graphics/issues/6) and [specimens](https://github.com/ThorFuchs/Swift-Typography-Graphics/issues/7) before registration. Reuse the typography renderer. Add no glyph parser here.

The projection manifest starts at Liquid 4.0.2, the first version that accepts Swift-JSON 2, and at Swift-JSON 2.0.0. Liquid 4 reads a JSON number without fraction or exponent as `Int64` and reports the JSON Pointer of one that does not fit. Test the actual dependency resolution of a combined client before adopting a new Liquid API or changing constraints. Keep raw rendering independent of that experiment.
