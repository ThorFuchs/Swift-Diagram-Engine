# Radar: axis labels and legend are clipped

**Repository:** mermaid-js/mermaid
**Version:** mermaid 12.3.0 (bundled `mermaid.min.js`), `securityLevel: 'strict'`
**Environment:** WebKit (WKWebView, macOS) and Chrome, unless stated otherwise

## Description

The radar view box is `width + marginLeft + marginRight` by `height + marginTop + marginBottom` and doesn't account for axis labels drawn outside the outer circle or for the legend, so with the default config labels on the left and right and longer legend entries are cut off.

## Minimal reproduction

```
radar-beta
    axis a["Communication"], b["Craftsmanship"], c["Focus"], d["Collaboration"]
    curve x["A rather long curve name"]{4, 3, 5, 2}
    curve y["Another long curve name"]{2, 5, 3, 4}
```

## Expected

All labels and the legend are inside the SVG.

## Actual

"Collaboration" shows as "oration", "Craftsmanship" as "Crafts", and the legend entries are cut after "A rather long".

## Notes

Possible fix: grow the view box to the bounding box of the drawn content.
