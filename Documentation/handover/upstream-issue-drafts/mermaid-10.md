# Wardley: diagram CSS removed, so text is serif; some details hard-coded black

**Repository:** mermaid-js/mermaid
**Version:** mermaid 12.3.0 (bundled `mermaid.min.js`), `securityLevel: 'strict'`
**Environment:** WebKit (WKWebView, macOS) and Chrome, unless stated otherwise

## Description

`draw` in `wardleyRenderer.ts` starts with `svg.selectAll('*').remove()`, which also removes the `<style>` element Mermaid inserted (font family, `.wardley-*` theme CSS). All text falls back to the SVG default serif font and `fontFamily` has no effect. In addition, anchor labels (`#000`), stage dividers (`stroke #000`) and some circles (`#eee`/`#000`) are hard-coded and stay black with the dark theme.

## Minimal reproduction

```
%%{init: {"theme": "dark"}}%%
wardley-beta
    title A tea stall
    anchor Customer [0.95, 0.6]
    component Cup of tea [0.8, 0.7]
    Customer -> Cup of tea
```

## Expected

Text in the configured font; the anchor label and dividers use theme colours.

## Actual

No `<style>` in the SVG; serif text; "Customer" is drawn with `fill="#000"` on the dark background.

## Notes

Possible fix: remove only the diagram content (not `style`), and use theme variables instead of `#000`.
