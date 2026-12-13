# Tree view: labels and lines stay black with the dark theme

**Repository:** mermaid-js/mermaid
**Version:** mermaid 12.3.0 (bundled `mermaid.min.js`), `securityLevel: 'strict'`
**Environment:** WebKit (WKWebView, macOS) and Chrome, unless stated otherwise

## Description

The tree view styles (`packages/mermaid/src/diagrams/treeView/styles.ts`) default to `labelColor: 'black'` and `lineColor: 'black'`, and no built-in theme sets `treeView` variables, so with `theme: dark` the tree is black on a dark background.

## Minimal reproduction

```
%%{init: {"theme": "dark"}}%%
treeView-beta
  docs/
    a.md
```

## Expected

Labels and lines use the theme's text and line colours (for example `primaryTextColor`/`lineColor`).

## Actual

`.treeView-node-label { fill: black }` and `.treeView-node-line { stroke: black }`.
