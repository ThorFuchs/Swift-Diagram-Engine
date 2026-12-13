# Tree view: `title` is accepted but not drawn

**Repository:** mermaid-js/mermaid
**Version:** mermaid 12.3.0 (bundled `mermaid.min.js`), `securityLevel: 'strict'`
**Environment:** WebKit (WKWebView, macOS) and Chrome, unless stated otherwise

## Description

The tree view grammar and db accept `title` (`setDiagramTitle`), but the renderer never reads `getDiagramTitle()`, so the title doesn't appear.

## Minimal reproduction

```
treeView-beta
  title My files
  docs/
    a.md
```

## Expected

"My files" is drawn above the tree, as in other diagram types.

## Actual

No title in the SVG; no error.
