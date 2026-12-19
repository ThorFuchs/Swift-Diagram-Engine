# Starting work on Swift Diagram Engine

Read [ADR 0001](Docs/Architecture.md). For an implementation assignment, own the integration here. Keep upstream providers independently buildable. Plan changes locally and keep moving when a provider or optional platform is unavailable.

## First working client

1. Inspect the repository, open changes and [source package](https://github.com/ThorFuchs/Swift-Diagrams/blob/8a766534ba3a009bad378cebc789ea5b3deeacd0/Package.swift). Pin and record the actual revisions. When the root manifest is absent, migrate the four existing products, tests, resources and notices on a branch with traceable provenance. Preserve history where possible. Do not copy upstream workflows. Compare old and candidate package identities in separate client builds.
2. Run `swift --version`, `swift package dump-package`, `swift package show-dependencies --format json` and `swift test` on the baseline and the candidate. Verify a client importing only `Diagrams` and one using the standard registry. Check actual test counts and resource loading outside the source checkout.
3. Render a Mermaid flowchart from `flowchart LR` followed by `  A --> B` on a new line. On a supported platform also exercise PlantUML with `@startuml`, `Alice -> Bob: Light` and `@enduml` on separate lines. Remove one registration in a test. Expect a capability diagnostic and preserved source.
4. Reuse [ProjectionRenderingTests](https://github.com/ThorFuchs/Swift-Diagrams/blob/8a766534ba3a009bad378cebc789ea5b3deeacd0/Tests/DiagramEnginesTests/ProjectionRenderingTests.swift) for `keyed-measures/bar/grouped-column`. Start with one available backend and `editorial`. Check the projected request and pass it directly through the same registry. Compare dimensions, nonempty PDF, SVG labels and palette on the backends that produce SVG. Expand to `midnight`, Vega-Lite, ECharts and Plot as supported. Verify exact inputs separately using the ADR cases.
5. Demonstrate a cache hit on repeated input, a miss on a relevant theme change, cancellation of one of two subscribers, and rejection of an obsolete result. Use an external client to exercise the runtime without SwiftUI. Make a thin CLI and optional native view use this same path. Preserve the existing standalone renderer packages.

## One architecture checkpoint

Once the raw and projected paths run in a client, include one **as-built** note in the relevant PR or a versioned design note. Show the real target graph, one trace per input, resolved revisions, actual capability matrix, evidence commands, observed gaps and any shared contract decision needed. Return a permalink. Distinguish unsupported platforms from untested ones. Keep private consumer information out of public work.

Continue independently with projection fidelity, rendering policies, native views and compatibility tests. Revisit the note only when a boundary changes. Leave releases, downstream pin changes, old-package retirement and cross-repository writes to their owners.
