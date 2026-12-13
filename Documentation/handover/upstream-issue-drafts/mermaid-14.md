# Agent flow: `-.->` fails with an unhelpful parse error

**Repository:** mermaid-js/mermaid
**Version:** mermaid 12.3.0 (bundled `mermaid.min.js`), `securityLevel: 'strict'`
**Environment:** WebKit (WKWebView, macOS) and Chrome, unless stated otherwise

## Description

The agent flow docs describe a flowchart-like syntax with three edge operators (`-->`, `-.-`, `--x`). Writing the flowchart dotted arrow `-.->`, which many users will try, fails with a parser message that doesn't mention edges.

## Minimal reproduction

```
agentflow-beta LR
  a["A"]
  b["B"]
  a -.-> b
```

## Expected

Either `-.->` is accepted (for example as a directed reference), or the error says that agent flow supports `-->`, `-.-` and `--x`.

## Actual

`Parse error on line 4: ... Expecting 'AMP', 'COLON', 'PIPE', 'TESTSTR', 'DOWN', 'DEFAULT', 'NUM', 'COMMA', 'NODE_STRING', 'BRKT', 'MINUS', 'MULT', 'UNICODE_TEXT', got 'TAGEND'`
