# Swift-Styles as the token provider

Swift-Styles has been called [Swift-Style-Engine](https://github.com/ThorFuchs/Swift-Style-Engine) since 2.0. This note keeps the
name and the versions of the move it describes.

As built · 2026-12-22 · [Issue 35](https://github.com/ThorFuchs/Swift-Diagram-Engine/issues/35) · follows [ADR 0001](Architecture.md)

`DiagramCatalog` re-exports the module `DesignTokens`. That module now comes
from Swift-Styles 0.1.x with the trait `FontResolution` instead of
Swift-DesignTokens 0.3.x. Clients keep writing `import DiagramCatalog` and use
`Theme`, `TokenValue` and `DTCGResolver.resolve(context:)` as before. No
public declaration, recipe or drawing changes.

## Package graph

```mermaid
flowchart LR
    F["Swift-Fonts 0.3.1"] --> T["Swift-Typography 0.3.1"]
    T -->|FontResolution| S["Swift-Styles 0.1.0<br/>DesignTokens"]
    C["Swift-Color 0.2.0"] --> S
    S --> DC["DiagramCatalog"]
    S --> CG["Swift-Composition-Graphics 0.2.0"]
    K["Swift-DiagramKit 0.3.2<br/>no dependencies"] --> E["11 renderer packages"]
    K --> CG
    K --> D["Diagrams"]
    D --> DC
    E --> DE["DiagramEngines"]
    CG --> DE
    DC --> P["DiagramProjection"]
```

The engine and 22 dependencies, 23 packages as before: Swift-Styles takes the
place of Swift-DesignTokens. `Scripts/CI/check-package-graph.py` fails when
Swift-DesignTokens returns or a package resolves twice.

Two versions decide whether the graph resolves:

| Package | Before | Now | Why |
|---|---|---|---|
| Swift-DiagramKit | 0.3.1 | from 0.3.2 | 0.3.1 depends on Swift-DesignTokens without using it |
| Swift-Composition-Graphics | 0.1.0 | from 0.2.0 | 0.1.0 reads its widget tokens from Swift-DesignTokens |

With either older version SwiftPM stops: *multiple packages
('swift-designtokens', 'swift-styles') declare targets with a conflicting name:
'DesignTokens'*. DiagramKit stays below 0.4.0 because the renderer packages
require 0.3.x.

A host that also links Swift-DesignTokens, directly or through Swift-Diagrams,
cannot resolve this version. It moves to Swift-Styles in the same change.

## One theme through both inputs

| Step | Mermaid source | Grouped column through Vega-Lite |
|---|---|---|
| Input | `DiagramRequest(.mermaid, …)` | `ProjectionInput`, theme `midnight` |
| Tokens | `DTCGResolver.candidate().resolve(context:)`, then `StyleRoles`: label 16 CSS px | the same |
| Source | unchanged | recipe writes `labelFontSize: 16`, `background: #222D36` and the palette |
| Style | `DiagramStyle(roles:)`: 16 × 72/96 = 12 pt | the same value |
| Request | `Projector.themedRequest`, appearance dark | `Projector.project`, appearance dark |
| Runtime | one registry; request, engine version and resources are the cache key | the same |
| Adapter | Mermaid takes CSS px: 12 pt is written as 16 px | the style fills what the specification leaves open; the `config` of a projected specification has the same colours |

`DiagramStyle(roles:)` is the only place that converts pixels to points. A
`DiagramStyle` that a host sets itself is in points and is not converted.

## Checks

- `Examples/CatalogClient` imports only `DiagramCatalog`. It decodes values
  stored with Swift-DesignTokens 0.3.0, one per `TokenValue` case, encodes them
  to the same bytes, and compares both stored themes with what resolves now.
- `Examples/CoreClient` has a second client that imports only `Diagrams`.
- `DocumentThemeTests` covers the conversion, the cache key, contrast and, on
  Apple platforms, the drawn labels, colours and source overrides.
- `Scripts/CI/compare-baseline.sh` runs the same clients on an earlier release and
  on the checkout, and compares text, SVG and the PDF drawn to PNG byte for byte.
  Up to 0.8.0 that release was 0.5.0 (`0c1e411`), the last one before the
  migration. Since the rounded look became the default it is 0.8.0, and the
  checkout draws the classic look in the font of 0.8.0.

## Going back

Revert the change to `Package.swift`: Swift-DesignTokens 0.3.x and
Swift-Composition-Graphics 0.1.x again. Swift-DiagramKit can stay at 0.3.2. No
stored data changes form, so nothing has to be migrated back.
