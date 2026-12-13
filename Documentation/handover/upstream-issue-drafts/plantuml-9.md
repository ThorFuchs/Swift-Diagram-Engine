# packetdiag: per-field `color` is ignored, and bit 0 is clipped at the left edge

## Version

PlantUML 1.2026.10, JavaScript build (`@plantuml/core` 1.2026.10 from npm), rendered to SVG with `renderToString`.

## Minimal reproduction

```plantuml
@startpacketdiag
packetdiag {
  colwidth = 8
  0-3: Low [color = pink]
  4-7: High
}
@endpacketdiag
```

Render it to SVG with `renderToString` (light mode unless the title says dark mode; dark mode with the `dark: true` option).

## Expected

The `Low` field filled pink; the bit number `0` and the left border fully inside the image.

## Actual

Both fields are filled `#F1F1F1`. The `0` label is at `x="-3.85"` and the first field's border at `x="0"`, so the label and half of the border are cut off.
