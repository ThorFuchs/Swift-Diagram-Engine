# Text measurement fails in WebKit with "svg element not in render tree" when a label has an empty line

**Repository:** mermaid-js/mermaid
**Version:** mermaid 12.3.0 (bundled `mermaid.min.js`), `securityLevel: 'strict'`
**Environment:** WebKit (reproduced with Playwright WebKit; affects WKWebView on macOS and iOS) compared with Chrome

## Description

calculateTextDimensions (packages/mermaid/src/utils.ts) measures each line of a label and replaces an empty line with a zero-width space (U+200B). In WebKit (Safari, WKWebView) `getBBox()` of an SVG `<text>` holding only U+200B is 0×0; Chrome returns width 0 and the line height. The 0×0 check then throws `svg element not in render tree`, although the element is attached and laid out.

Affected: any label measured this way with two `<br/>` in a row (sequence messages), and every event modeling frame with inline data, because the renderer joins the name and the data with `<br/><br/>`.

## Minimal reproduction

```
sequenceDiagram
    Alice->>Bob: first line<br/><br/>after an empty line
```

```
eventmodeling
    tf 01 cmd ReserveTable
    tf 02 evt Booking.TableReserved ->> 01 { "table": 7, "guests": 4 }
```

## Expected

Both diagrams render in Safari as they do in Chrome; the empty line takes one line of height.

## Actual

Safari / WKWebView: rendering fails with `svg element not in render tree`. Chrome renders both.

## Notes

Possible fix: measure an empty line with a non-zero-width placeholder (for example a non-breaking space) and use only its height, or treat a 0×0 box as an error only when the element is not connected (`!element.isConnected`).
