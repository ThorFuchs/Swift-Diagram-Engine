# Venn: set labels nearly invisible when the background is transparent

**Repository:** mermaid-js/mermaid
**Version:** mermaid 12.3.0 (bundled `mermaid.min.js`), `securityLevel: 'strict'`
**Environment:** WebKit (WKWebView, macOS) and Chrome, unless stated otherwise

## Description

The venn renderer chooses between `lighten` and `darken` for set label colours with `isDark(themeVariables.background || '#f4f4f4')`. With `background: 'transparent'` (common when embedding SVGs), khroma parses the colour as black with alpha 0 and `isDark` ignores alpha, so light themes get lightened, almost white labels. `themeVariables.darkMode` is not consulted.

## Minimal reproduction

```
%%{init: {"theme": "default", "themeVariables": {"background": "transparent"}}}%%
venn-beta
    set Cats
    set Dogs
    union Cats,Dogs["Both"]
```

## Expected

Dark set labels on the default (light) theme, as with `background: '#ffffff'` (`rgb(0, 0, 185)`).

## Actual

Set labels are `rgb(236, 236, 255)` and `rgb(255, 255, 222)` on a white page.

## Notes

Possible fix: use `themeVariables.darkMode` to decide, or treat a fully transparent background as unknown.
