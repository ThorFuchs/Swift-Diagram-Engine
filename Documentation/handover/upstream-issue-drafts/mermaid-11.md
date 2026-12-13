# Kanban: column colours start at `cScale2` and light colours are lightened to near white

**Repository:** mermaid-js/mermaid
**Version:** mermaid 12.3.0 (bundled `mermaid.min.js`), `securityLevel: 'strict'`
**Environment:** WebKit (WKWebView, macOS) and Chrome, unless stated otherwise

## Description

`kanbanRenderer.ts` gives columns the class `section-<n>` with `n` starting at 1, and `kanban/styles.ts` maps `.section-(i-1)` to `cScale<i>`. The first column therefore uses `cScale2`; `cScale0` and `cScale1` are never used. The fill is also `lighten(cScale, 10)` in light mode, so pastel colours become nearly white.

## Minimal reproduction

```
%%{init: {"theme": "base", "themeVariables": {"cScale0": "#ff0000", "cScale1": "#00aa00", "cScale2": "#0000ff", "cScale3": "#A5B4FC"}}}%%
kanban
  a[First]
    t1[Task one]
  b[Second]
    t2[Task two]
  c[Third]
    t3[Task three]
```

## Expected

Columns coloured `cScale0`, `cScale1`, `cScale2` (red, green, blue), as given.

## Actual

Columns `hsl(240,100%,60%)` (cScale2 lightened), `hsl(230,94%,92%)` (cScale3, nearly white) and a derived green; red and the given green are unused.
