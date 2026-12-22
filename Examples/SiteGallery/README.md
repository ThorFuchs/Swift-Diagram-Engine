# Site gallery

Draws the documentation site's gallery through `DiagramRuntime.standard()`.

```bash
swift run SiteGallery draw --selection ../../Docs/Site/gallery.json \
    --source ../.. --tooling ../.. --out /tmp/gallery
swift run SiteGallery verify /tmp/gallery          # macOS: opens every PDF
```

`draw` writes one PDF and, where the renderer makes one, one SVG per entry of
the selection, and `manifest.json`: every backend the engine knows with its
declared capability and availability on this platform, the bundled recipes, the
themes, and per entry the renderer, size, formats or the diagnostic. An entry
whose backend this platform does not link is recorded as `unavailable`; an
entry that fails to draw is recorded as `failed` and the exit status is 1.

`verify` opens every PDF below a folder with Core Graphics and PDFKit and
writes `pdf-checks.json`: pages, page size, how much of the page is drawn on,
and the text a reader can select.

The selection names files of the Diagram Gallery app and of `Docs/Site`; there
is no second catalogue. See [Docs/DOCS-SITE.md](../../Docs/DOCS-SITE.md).
