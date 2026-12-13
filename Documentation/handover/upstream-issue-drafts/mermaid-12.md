# Treemap: theme colours drawn at 60 %/30 % opacity and offset by the top-level node

**Repository:** mermaid-js/mermaid
**Version:** mermaid 12.3.0 (bundled `mermaid.min.js`), `securityLevel: 'strict'`
**Environment:** WebKit (WKWebView, macOS) and Chrome, unless stated otherwise

## Description

Section rectangles use `fill-opacity: 0.6` and leaves `0.3`, so `cScale` colours can't be shown as given and light colours look white. Colours are assigned by an ordinal scale in drawing order whose first entry is `transparent` for the hidden root; a single top-level node takes `cScale0` and its children start at `cScale1`, which makes `cScale` hard to plan.

## Minimal reproduction

```
%%{init: {"theme": "base", "themeVariables": {"cScale0": "#E2E8F0", "cScale1": "#A5B4FC"}}}%%
treemap-beta
"Week"
  "Create"
    "Writing": 10
    "Drawing": 20
```

## Expected

A way to get the configured colours as given (for example opacity theme variables), and documented colour assignment.

## Actual

"Week" is `#E2E8F0` at 0.6 opacity, the leaves `#A5B4FC` at 0.3 opacity, which reads as near white.
