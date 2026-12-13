# Tree view: a `classDef` line is drawn as a file node

**Repository:** mermaid-js/mermaid
**Version:** mermaid 12.3.0 (bundled `mermaid.min.js`), `securityLevel: 'strict'`
**Environment:** WebKit (WKWebView, macOS) and Chrome, unless stated otherwise

## Description

The tree view has no `classDef` statement, but instead of a parse error the line becomes a node.

## Minimal reproduction

```
treeView-beta
  docs/
    a.md
  classDef hot fill:#f00
```

## Expected

Either `classDef` is supported (like in flowcharts, to style `:::class` nodes), or a parse error.

## Actual

A file node labelled `classDef hot fill:#f00`.
