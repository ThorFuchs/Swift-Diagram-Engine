# Event modeling: a namespace used again gets a second lane with the same label

**Repository:** mermaid-js/mermaid
**Version:** mermaid 12.3.0 (bundled `mermaid.min.js`), `securityLevel: 'strict'`
**Environment:** WebKit (WKWebView, macOS) and Chrome, unless stated otherwise

## Description

When a second frame uses a namespace that already has a lane (`Booking.Reserved`, then `Booking.Closed`), it gets a new lane labelled "Stream: Booking" instead of joining the existing lane.

Cause: `calculateSwimlaneProps` in `packages/mermaid/src/diagrams/eventmodeling/db.ts` finds an existing lane with `findSwimlaneByNamespace`, which compares `swimlane.namespace`, but the lane object created in `evolveFramePositioned` never sets `namespace`, so the lookup always fails and `findNextAvailableIndex` allocates a new lane.

## Minimal reproduction

```
eventmodeling
  tf 01 evt Booking.Reserved
  tf 02 evt Booking.Closed
```

## Expected

One lane "Stream: Booking" holding both events.

## Actual

Two lanes, both labelled "Stream: Booking". The same happens for `ui` namespaces (two "UI/A: Guest" lanes).

## Notes

Possible fix: store `namespace` on the lane record when it is created.
