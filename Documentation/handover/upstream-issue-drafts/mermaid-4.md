# Packet: `themeVariables.packet` is ignored (resolves to `{}`)

**Repository:** mermaid-js/mermaid
**Version:** mermaid 12.3.0 (bundled `mermaid.min.js`), `securityLevel: 'strict'`
**Environment:** WebKit (WKWebView, macOS) and Chrome, unless stated otherwise

## Description

The packet documentation lists theme variables (`startByteColor`, `blockFillColor`, ...) and already notes that they are not propagated to the styles function. Filing for tracking in case there is no open issue yet: the resolved `getConfig().themeVariables.packet` is `{}` after rendering, and the generated CSS uses the defaults.

## Minimal reproduction

```
---
config:
  themeVariables:
    packet:
      startByteColor: red
      blockFillColor: "#ffcc00"
---
packet
0-15: "Source Port"
16-31: "Destination Port"
```

## Expected

`.packetByte.start { fill: red }` and `.packetBlock { fill: #ffcc00 }`.

## Actual

`.packetByte.start{fill:black;}` and `.packetBlock{...fill:#efefef;}`; `themeVariables.packet` is `{}`.

## Notes

Please check for an existing issue before filing; the docs already acknowledge the bug.
