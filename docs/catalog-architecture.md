# From a diagram type to a drawing

How the catalogue, a document, the recipes and the engines fit together. The
architecture of the whole package is [ADR 0001](../Docs/Architecture.md).

```
 DiagramDocument (JSON, names no engine)
   source        columns, dimensions, measures, units, order, rows
   projection    type (model/family/profile), roles, options
   presentation  size, legend, grid
   style         theme
        │
        ▼
 DiagramCatalog      classification, contracts (JSON Schema), field roles,
                     options and presentation settings, rules
        │  validated input
        ▼
 DiagramProjection   recipe per contract and engine (Swift-Liquid),
                     design tokens (Swift-Style-Engine)
        │  DiagramRequest: language + source + style
        ▼
 DiagramRuntime  →  registered engine  →  PDF, and SVG where the engine has it
```

## Three levels, many engines

- **Model**: the kind of relation, such as `keyed-measures`.
- **Family**: one way to show it, such as `bar`.
- **Profile**: one member of the family, such as `grouped-column`. The three
  together are the diagram type, `keyed-measures/bar/grouped-column`.

Some models are not about data (`accounting-lane`): they file techniques and
sources that are out of scope, and are not diagram types.

The same type can be drawn by several engines. The catalogue never picks one. It
says how each draws the type today (`Catalog.realizations(of:)`):

| Route | Meaning |
| --- | --- |
| `recipe` | A document of the type becomes the engine's source. |
| `native` | The engine draws the type from its own typed input. |
| `example` | The gallery has hand-written source for it. |
| `unreleased` | A package without a release draws it; nothing links it yet. |

[type-coverage.md](type-coverage.md) lists every type with its engines. The build
derives it from the recipes, the gallery's examples and
`catalog/realizations/`, so it can't promise more than exists.
`Profile.historicalEngines` and `candidateEngines` are older proposals.

## Where the sources are

| Folder | Content |
| --- | --- |
| `catalog/unified-x06/` | the frozen base classification |
| `catalog/typography-w1/`, `catalog/portfolio/` | overlays: type design, composition, engines added since |
| [Swift-Diagram-Catalog](https://github.com/ThorFuchs/Swift-Diagram-Catalog) | the contracts: schemas, rules, roles and an example per type |
| `catalog/specimens/` | the drafts of the first census, kept as they were recorded; only their origin and engine notes are read |
| `catalog/judgements/` | the conditions of a contract that no rule here can check |
| `catalog/examples/` | which type each gallery example shows |
| `catalog/realizations/` | what engines draw from a contract as it is, and what packages without a release draw |

`python3 tools/build_swift_resources.py` writes the resources of `DiagramCatalog`
and the coverage page; `--check` fails when they are stale.

## Adding to it

- **A gallery example**: sync it, then add its line to
  `catalog/examples/example-types.tsv`. The build fails for an example without one.
- **A recipe**: add it to `DiagramProjection`; the route changes by itself.
- **A contract, new or changed**: write it in Swift-Diagram-Catalog and release
  that package. `Catalog.bundled()` joins it with the records here. When a change
  here needs it, raise the lower bound in `Package.swift`. The build fails for a
  file in `catalog/portfolio/` that holds a part of a contract.
- **A type**: write its contract and card in Swift-Diagram-Catalog first. Then add
  the type to an overlay here, never to the frozen base, with a specimen that says
  what draws it.
- **A released package**: link its adapter, give it a language in
  `Engine+DiagramLanguage.swift` and remove its lines from
  `catalog/realizations/unreleased.tsv`; if it takes the contracts as they are, add
  them to `adapters.tsv`.
