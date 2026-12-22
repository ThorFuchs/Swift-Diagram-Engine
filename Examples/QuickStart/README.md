# Quick start

The two programs of the documentation site's *Get started* section. The site
prints them as they are here, builds them against the documented revision, runs
them and shows the files they write (`Scripts/Docs/site.sh`).

```bash
swift run RenderDiagram          # Mermaid source → flow.pdf, flow.svg

cp ../../Tests/DiagramProjectionTests/Fixtures/sales-by-channel/{data,context}.json .
swift run ProjectData            # rows → two charts, PDF and SVG each
```

The renderers run on Apple platforms. On Linux both programs compile and stop
with the engine's "not available on linux" message.

In your own package, replace the `path:` dependency with the URL and version
that the site shows.
