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
                     design tokens (Swift-Styles)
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
| `catalog/specimens/` | the contracts: schemas and an example per type |
| `catalog/input-roles/` | what each field and parameter means |
| `catalog/examples/` | which type each gallery example shows |
| `catalog/realizations/` | what engines draw from a contract as it is, and what packages without a release draw |

`python3 tools/build_swift_resources.py` writes the resources of `DiagramCatalog`
and the coverage page; `--check` fails when they are stale.

## Adding to it

- **A gallery example**: sync it, then add its line to
  `catalog/examples/example-types.tsv`. The build fails for an example without one.
- **A recipe**: add it to `DiagramProjection`; the route changes by itself.
- **A contract for a type that has only a draft**: put its `input`, `parameters`,
  `semantics` and `example` into `catalog/portfolio/contracts/<id>.yaml`. The
  draft in `catalog/specimens/` stays, because the frozen census records its bytes.
- **A type**: add it to an overlay, never to the frozen base.
- **A released package**: link its adapter, give it a language in
  `Engine+DiagramLanguage.swift` and remove its lines from
  `catalog/realizations/unreleased.tsv`; if it takes the contracts as they are, add
  them to `adapters.tsv`.
