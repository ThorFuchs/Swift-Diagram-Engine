# X05 — Color Graphics: Color as the data

2026-12-16 · Conceptual candidate, not an implemented package, licensed catalog, color-managed renderer or frozen API. The user requested static color cards, swatch sets, palettes, wheels and named design-system color boards, particularly for authored documents and brand presentations. Gamut-volume diagrams are deliberately deferred.

## 1. Recover, do not reinvent

Rhoe Graphics COL1 already distinguishes Color as semantic payload from Color as chart/graphic qualification. Its source-pinned Appendix B specifies seven chart profiles plus one table profile. Appendix A separates catalogs and namespaces from the underlying Color identity; the COL1 value proposal separates opacity, color-space coordinates, interpolation and color identity. These are historical proposals, not admitted foundational Core contracts; see [X05 source lock](../catalog/unified-x05/source-lock.json) for exact repo, commit and blob identities. Reuse those eight profiles and extend with two design-system profiles. Do not fork or re-define the foundational Color domain. Current minimal projection uses explicitly supported digital color values; existing Core connection-profile/equality decisions remain open.

Primary selection: a Color-native diagram exhibits colors themselves. An already-colored matrix is a direct color grid; a numeric temperature matrix mapped to colors is a heatmap (indexed-grid/field contract elsewhere). A map whose countries are colored for legibility is geography, not a Color-native profile. A brand/design-system role board is Color-native because assignment of actual Color to a semantic role is the subject; the named schema is a constraint, not a generic board/story. A general infographic containing a color legend stays in its own semantic model.

## 2. Profile catalogue

| Family | Profile | Semantic input | Key properties | Origin |
| --- | --- | --- | --- | --- |
| swatch | color-swatch | Color + optional Swatch metadata | display shape/card, code, name, optional paint preview | Chart.Swatch |
| palette | color-palette | List<Color> / ordered/keyed Swatch records | layout, explicit ordering, groups, labels, size | Chart.Palette |
| color-gradient | color-gradient-bar | Gradient stops, interpolation and parameter domain | orientation, stop ticks, interpolation profile | Chart.GradientBar |
| color-gradient | color-gradient-samples | Gradient + sampling count and position rule | count, positions, labels | Chart.GradientSamples |
| color-grid | direct-color-grid | Matrix<Color> plus optional row/column keys | row/column labels, missing cells, cell layout | Chart.ColorGrid |
| color-tone-scale | color-tone-scale | ToneScale (family ID, ordered index/value records) | tone labels, order, absolute indices | Chart.ToneScale |
| color-hue-wheel | color-hue-wheel | HueWheel content, coordinate model, hue policy | HSL initially; radius policy, neutral locus, angle, optional relations | Chart.HueWheel |
| color-table | color-table | List<Swatch> / CatalogEntry records | column selection, explicit sort, pagination | Table.ColorTable |
| color-role-system | color-role-board | RoleSchema + RoleBindings + theme/mode | groups, labels, swatch pair examples, required roles, missing states | X05 extension |
| color-role-system | color-theme-matrix | RoleSchema + keyed mode-to-RoleBindings | mode order, role order, explicit gaps, alias/provenance | X05 extension |

Layouts such as square chips, strips, fan-like samples, card grids, editorial brand sheets, compact tables and circular rings are presentation choices unless semantic relation actually changes. One Swatch + labels is a color card; an ordered collection creates a palette. A ColorTable can present a catalog. A brand sheet may compose palette, tone scale and role board on one document page while retaining the child contracts; do not make a generic document-layout engine or classify all brand documents as a new data model. Hue-wheel relationships (complementary, analogous, triadic, split complementary, tetradic) are optional explicitly generated/input relations; a hue gesture is not itself a universal color harmony. Generation is distinct from rendering.

## 3. Digital color and catalog inputs

| Type | Candidate content / contract |
| --- | --- |
| Color | Shared explicitly profiled color value; first display baseline sRGB (three [0,1] channels), CSS hex as codec. Do not assert this is the canonical Rhoe Core identity. No untyped naked tuple. Wider-gamut/OKLCH source values remain tagged; preview conversion only with admitted policy, no silent clamp. |
| PaintPreview | Color + opacity + explicit backdrop, distinct from colorimetric identity. Show transparency explicitly. |
| Swatch | Stable ID, Color or exact qualified reference, optional name, catalog designation, original representation, annotations and provenance. Same Color can have different names/roles, same name in different namespaces may map differently. |
| ColorCatalog | Namespace, version, authority, entries, rights/availability and source metadata. Resolve catalog reference to immutable value + provenance, or typed missing/ambiguous/license result. Names never global identity. |
| Palette | List of swatch references, or keyed explicitly ordered mapping; optional group labels and scheme intent (qualitative/sequential/diverging/cyclic). Preserve repeats and order; no implicit scalar encoding. |
| Gradient | Ordered positions, Color stops, interpolation space/path and hue rule where applicable. Continuous bar and sampled discrete palette differ. A supplied gradient is not an interval of Color. |
| ToneScale | Family key, ordered tone/index keys and swatches, declared index meaning. Do not infer linear lightness from labels. |
| ColorGrid | Matrix of resolved swatches with optional axis keys and explicit missing state; cell-for-cell, no hidden scale. |
| RoleSchema | Schema ID/version/authority; typed role IDs/names, groups, required/optional, semantic description, optional explicit foreground/background relation. |
| RoleBindings | Schema reference plus theme/mode ID, map role IDs to literal Color or swatch/token aliases; explicit missing roles. Multiple themes with same roles enable theme matrix. Alias cycles, duplicates, unknown/incomplete roles diagnosed. |
| ColorSpec | Profile, input ref, optional frame/units, selected label fields, group/order, card/grid layout, swatch geometry, typography, output profile/backdrop and theme. |

A possible minimal native/wire surface uses a single ColorSpec with discriminated input types and profile presets (same pattern as Swift-Cartography). Data resolution happens before rendering; no network on render path. Output resolved primitives + metadata/diagnostics, SVG/native adapter. Preserve stable swatch/role IDs for semantic element annotations and downstream charts. 
Example: [color-example.json](../catalog/unified-x05/color-example.json) is a first original, fictional brand system with four swatches, four roles and light/dark bindings. It is not Material/Carbon's actual values, no claim of accessible theme. Valid JSON only, no executable schema yet.

For swatches expose selected name, identifier, hex (only sRGB preview where appropriate), formatted RGB or other qualified source coordinate text. CMYK percentages need process/profile conditions; do not invent conversion or imply exact reproduction from a screen preview. For proprietary spot references such as Pantone, separate catalog, edition, exact ID and substrate/process designation (e.g. C/U) from author-supplied approximate display Color. If no approved data/resolver, show identifier and unavailable color state; do not fabricate approximation. Visualize original user-entered name even without a commercial color library. No default licensed proprietary assets, no runtime entitlement bypass. Confirm actual license terms/rights for any future bundled datasets.

## 4. Established systems and source disposition

| System | What to represent | Admission approach |
| --- | --- | --- |
| CSS Color named colors | Fixed namespace of names and sRGB values, hex/RGB/HSL encodings. | First candidate for finite standard catalog; pin exact spec edition, generate tested table and notices. No universal dictionary of color names. |
| ColorBrewer | Qualitative, sequential, diverging palette collections by size. | Discrete named catalog, source/cardinality/rights audit; no claiming smooth interpolation is original palette. Statistical engines can consume resolved palette independently. |
| Tailwind CSS / Open Color | Named hue families and indexed tone sets. | Versioned palette catalogs; CSS sources may be OKLCH (Tailwind current docs), preserve actual encoding and report sRGB preview conversion. Audit license and exact revision; no need to bundle all systems. |
| Material Design 3 | Palette/tonal families and formal semantic role groups (primary, secondary, tertiary, error, surface, outline) with foreground/background and container relationships. | Versioned role-schema candidate; author can supply already-resolved colors, render grouped role boards. Optional separate licensed/version-pinned Material Color Utilities generation (HCT); not required to display role assignments, no hand-written approximate HCT generator mislabeled Material. |
| IBM Carbon | Stable semantic tokens with different values per theme. | Role schema and multi-theme matrix; pin version and use user-supplied or admitted values. Do not clone product UI or claim conformance. |
| DTCG Design Tokens 2025.10 | Interchange of typed color values and token references. | Candidate import/export adapter (Community Group report, not W3C Recommendation), resolve bounded aliases and support chosen color types; no conformance until fixtures pass. |
| Brand/project-local | Named swatches, role schema, explicit modes, optional source refs. | First-class input; no vendor dependency; enable one-click regenerated visual reference sheets from the data. |
| Pantone and similar proprietary systems (RAL etc.) | Named physical/process catalog reference and separately available preview. | External authorized connector or user-supplied approved values/provenance; no redistributed catalog by default. No nearest-color equivalence without explicit basis. |

Author may load an exact schema such as Material 3, bind primary/onPrimary/container/etc. to own colors and produce a neutral original reference sheet showing the assigned roles. The result is a documentation projection, not a UI component toolkit or proof of brand/design-system conformance. Incomplete schemes can render as explicit incomplete reference sheets only when requested; strict mode holds. Theme comparisons align by stable role ID not swatch names or row order. No automatic theme generation required in first implementation.

## 5. Scope and implementation recommendation

- Stage C0: existing Rhoe Color and Swatch contracts reconciled; compact sRGB author inputs, swatch, palette, table, simple role board and theme matrix; shared vector/layout engine. Candidate name Swift-Color-Graphics (not a created or selected repo). No need for heavy separate engine if composition can be assembled with native Graphics primitives. Choose ownership after inspecting shared Color/Paint implementation.
- C1: color gradients and finite sampling, direct matrix, tone scale, HSL hue wheel. For wheel, angle in degrees, explicit radius mapping (constant ring or selected coordinate), neutral colors shown at center or designated neutral list; undefined hue not coerced to red. Fix sampling and interpolation (encoded vs linear sRGB or other admitted model); no implicit gamut clipping. A future OKLCH wheel is a useful candidate only after conversion/output policy is qualified.
- C2: admit selected catalogs by exact version, rights, field/sample evidence; resolve role schemas and DTCG import/export using bounded depth/size limits; optional Material generation separate. Optional pair preview with explicitly calculated contrast ratio is a helpful enhancement, not a comprehensive accessibility auditor. Accurate contrast computation, compositing and thresholds must be qualified before displaying PASS.
- Hold: 3D gamut volumes, full ICC/spot-ink/spectral proofing, CIE chromaticity exploration, automatic nearest-color naming, universal perceptual equality and interactive picker/editor. No package implementation is authorized merely by this concept.

Qualification: sRGB decode/encode and alpha compositing, label/reference resolution, named catalog collision/version, palette order/repeated colors, exact gradient endpoints/sample count, grid index/missing state, tone key order, neutral wheel and seam, role schema completeness/aliases/modes, unavailable licensed data, display-gamut preview/diagnostics, print/accessible textual metadata and deterministic SVG fixtures. Profile layouts can be qualified with Simple/Advanced/Showcase render examples later; none are rendered or admitted by X05.

## 6. Sources

Pinned Rhoe COL1 value proposal, Appendices A/B and bounded discovery report: [source lock](../catalog/unified-x05/source-lock.json). Public source reference links (2026-12-16 review, not vendored data):
- [CSS Color Module Level 4](https://www.w3.org/TR/css-color-4/)
- [ColorBrewer scheme types](https://colorbrewer2.org/learnmore/schemes.html)
- [Tailwind colors](https://tailwindcss.com/docs/colors)
- [Material Design 3 color roles](https://m3.material.io/styles/color/the-color-system/) and [Material Color Utilities](https://github.com/material-foundation/material-color-utilities)
- [Carbon color tokens](https://www.carbondesignsystem.com/building-blocks/foundations/color/overview)
- [DTCG Color Module 2025.10](https://www.designtokens.org/TR/2025.10/color/) and [Format Module](https://www.designtokens.org/tr/2025.10/format/)
- [Pantone Connect license options](https://support.pantone.com/en/which-pantone-connect-license-is-best-for-me) and [color data](https://support.pantone.com/en/finding-cmyk-values-in-pantone-connect)

No commercial color library, open palette collection or generator code is included. Only the original synthetic example and concept metadata are added.
