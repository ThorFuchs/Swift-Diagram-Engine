# Feature request: a way to measure non-ASCII text (font metrics or a measurement callback)

**Version:** graphviz-pure 1.2.0 (graphviz-pure-core `font::estimate_text_width_1pt`).

## Minimal reproduction

```dot
digraph { a [label="Größe"]; b [label="日本語テキスト"] }
```

rendered with `render_dot_all_with_options(source, "dot", "svg", …)`.

## Expected

Node shapes sized from the actual width of the label text. Graphviz with a font
backend (Pango) makes the ellipse of `b` 151 pt wide (Graphviz 2.43.0).

## Actual

```
Warning: Warning: no value for width of non-ASCII character 195. Falling back to width of space character
```

Every byte of a UTF-8 character is measured as a space, so the ellipse of `b`
is 123 pt wide and CJK labels overflow their shapes, while accented Latin text
is measured slightly too wide.

## Notes

This matches Graphviz's own fallback without a text layout plugin
(`estimate_text_width_1pt` in `lib/common/textspan_lut.c`), so it is not a port
divergence. But embedders of graphviz-pure have no way to do better: there is
no public API to supply font metrics or a text measurement function. Either of
these would help:

1. A measurement hook (for example on `LayoutOptions`): `fn(font_name, font_size, bold, italic, text) -> width`, used in place of the estimate when set; or
2. An opt-in estimate per Unicode character rather than per byte (for example
   East Asian Wide/Fullwidth characters as 1 em, other non-ASCII characters as
   the width of an average Latin letter), without the warning.

Found by Swift-GraphViz, which passes the warning on to its callers.
