# Event modeling: `title`, `accTitle` and `accDescr` are parse errors

**Repository:** mermaid-js/mermaid
**Version:** mermaid 12.3.0 (bundled `mermaid.min.js`), `securityLevel: 'strict'`
**Environment:** WebKit (WKWebView, macOS) and Chrome, unless stated otherwise

## Description

Most diagram types accept `title`, `accTitle:` and `accDescr:`. `eventmodeling` rejects all three, so the diagram can't have a visible title or an accessible name and description.

## Minimal reproduction

```
eventmodeling
  title Booking
  tf 01 cmd Reserve
  tf 02 evt Reserved ->> 01
```

## Expected

The title is drawn, and `accTitle`/`accDescr` set the SVG's accessible title and description, as in other diagram types.

## Actual

`Parsing failed: Parse error on line 2, column 3: Expecting token of type 'EOF' but found `title`.` (`accTitle: Booking` fails the same way, plus a lexer error at `:`.)
