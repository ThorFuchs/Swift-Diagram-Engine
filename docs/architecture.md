# VizDocs in the portfolio architecture

Status 2026-12-18. Describes where this repository sits; decisions marked
*open* are not taken yet.

```
 request: data JSON + selector (model/family/profile) + parameters + DTCG tokens
                │
                ▼
 ┌─────────────────────────────┐
 │ VizDocsCatalog (this repo)  │  taxonomy, specimens, JSON Schemas,
 │ engine-free                 │  validation, token resolution
 └─────────────┬───────────────┘
               │ validated request + resolved style roles
               ▼
 ┌─────────────────────────────┐
 │ recipes (Swift-Liquid)      │  one recipe per profile × engine   ← open: 0 authored
 └─────────────┬───────────────┘
               │ native source (Vega-Lite JSON, DOT, Mermaid, Plot JS, …)
               ▼
 ┌─────────────────────────────┐
 │ Swift-Diagrams              │  common API, engine dispatch, export
 └─────────────┬───────────────┘
               ▼
   engines: Swift-Plot · Swift-Vega-Lite · Swift-ECharts · Swift-AntV ·
   Swift-Mermaid · Swift-PlantUML · Swift-GraphViz · Swift-Temporal-Graphics ·
   Swift-Cartography · Swift-Color-Graphics   →  SVG → Swift-VectorKit (PDF/PNG)
```

## Clear now

- **Classification**: `model/family/profile` (X06) with 12 semantic models.
- **Input contract**: each specimen carries JSON Schemas for data, context and
  parameters; `Catalog.validate` checks a request against them.
- **Style contract**: DTCG 2025.10 tokens, primitive → semantic → component
  roles, resolved by `DesignTokenResolver`; protected data (swatches, data
  domains, civil dates, geography) is never restyled.
- **Many-to-many realization**: a profile lists historical and candidate
  engines; the catalogue never picks one.

## Missing

- Recipes: no profile × engine recipe exists; the Plot code in examples is
  illustrative only.
- A style mode on the Swift-Diagrams request, so engines accept resolved
  roles instead of their locked default theme (`lockTheme`).
- Specimens beyond Observable Plot: the 143 specimens all come from the Plot
  catalogue; the other engines have profile placements but no specimen files.
- Typography Graphics and Composition Graphics are not in the catalogue yet.
- 93 profiles still have an open individual contract
  (`unqualified-source-candidate`).
- Runtime admission: nothing has been rendered end to end through this path.
- *Open*: whether Swift-Liquid recipes live here, in Swift-Diagrams or in a
  separate package, and whether a shared Swift-DiagramKit core is split out.
