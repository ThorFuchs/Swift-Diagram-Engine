# Tree view: a synthetic `/` root row is always drawn

**Repository:** mermaid-js/mermaid
**Version:** mermaid 12.3.0 (bundled `mermaid.min.js`), `securityLevel: 'strict'`
**Environment:** WebKit (WKWebView, macOS) and Chrome, unless stated otherwise

## Description

The tree view db starts its stack with a directory node named `/` (`level: -1`), and the renderer's `drawTree` starts from that node, so every diagram shows an extra `/` row above the user's top-level entries, and everything is indented by one level.

## Minimal reproduction

```
treeView-beta
  docs/
    a.md
```

## Expected

Two rows: `docs` and `a.md`.

## Actual

Three rows: `/`, `docs`, `a.md`.

## Notes

Possible fix: draw the root's children at depth 0 instead of the root itself.
