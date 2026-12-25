# ADR 0002 · The gallery is the engine's showcase, in this repository

Status: accepted, 2026-12-19. The entrance by diagram type was added on 2026-12-23.

## Context

Swift-Diagram-Gallery was a standalone macOS 27 app in its own repository. It
called the engine packages (Swift-Mermaid, Swift-ECharts, …) directly, followed
their unreleased `claude/example-catalog` branches, and carried KaTeX. Since
Swift-Diagram-Engine puts every engine behind one runtime, the gallery is the
place to show what the engine can do, not a separate product. The math engine
did the same with its gallery.

## Decision

- The gallery lives in this repository under `Apps/DiagramGallery`, merged with
  its history (Swift-Diagram-Gallery `095c59dd`). Its own workflow and community
  files stayed behind; CI runs it in the `gallery` and `gallery-examples` jobs.
- It is a separate package that depends on the engine by path (`../..`). The
  engine's root manifest stays free of app-only dependencies (Swift-Highlight)
  and keeps its platform floor (macOS 15, iOS 18, visionOS 2); the app needs
  macOS 27. Like `Examples/`, the app is a client, not a product of the engine.
- The app draws only through the engine's public surface: `DiagramRuntime`
  over `DiagramRegistry.standardRegistrations`, and `Projector` from
  `DiagramProjection` for the catalogue. One deviation: Mermaid lets the source
  choose its theme (`lockTheme: false`), because the showcase examples style
  themselves; the app owns its runtime, so no other host sees this.
- Engines shown are exactly those in the standard registry: Mermaid, PlantUML,
  Graphviz, Vega-Lite, ECharts, AntV G2, Observable Plot and Composition. The
  `widget` language has no examples yet. KaTeX left: TeX mathematics belongs to
  the math engine and its gallery.
- The gallery has two entrances to the same examples: by engine and by diagram
  type (model, family, type). They are a switch in the sidebar of one
  `NavigationSplitView`. A `TabView` with sidebar tabs would need a second split
  view inside it, which [Apple engineers advise against](https://developer.apple.com/forums/thread/762803).
- Above the models, that entrance lists the reader's questions of
  Swift-Diagram-Catalog, such as share or change. They are a second way to the
  same types, not a second classification: a type keeps its one place.
- A type's page edits the engine's `DiagramDocument`, with a card each for data,
  projection, presentation and style. Types, routes and the type of each example
  come from `DiagramCatalog`, so new recipes, contracts and examples need no app
  change. Types that nothing draws stay visible and say what is missing.
- Examples stay owned by the engine repositories and are copied with their
  commit in `SOURCE.json`.

## Consequences

- Every engine change is drawn by the gallery's tests (every example, every
  starter, every projection in every theme) on macOS CI.
- Examples copied from unreleased engine branches can need fixes that the
  engine's pinned releases don't have yet; those show up as failing examples in
  the `gallery` job and are fixed by a release and pin raise, not in the app.
- The Swift-Diagram-Gallery repository is superseded; archiving it is the
  owner's call.
