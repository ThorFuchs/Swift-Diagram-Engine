# Regex and Salt diagrams ignore diagram-scoped `<style>` rules (Salt ignores `<style>` entirely)

## Version

PlantUML 1.2026.10, JavaScript build (`@plantuml/core` 1.2026.10 from npm), rendered to SVG with `renderToString`.

## Minimal reproduction

```plantuml
@startregex
<style>
regexDiagram {
  LineColor #FF0000
  FontColor #0000FF
}
</style>
ab+c
@endregex

@startsalt
<style>
root {
  LineColor #FF0000
  FontColor #0000FF
}
</style>
{
  Name | "Ada"
  [OK] | [Cancel]
}
@endsalt
```

Render it to SVG with `renderToString` (light mode unless the title says dark mode; dark mode with the `dark: true` option).

## Expected

Red lines and blue text in both diagrams.

## Actual

The regex diagram ignores `regexDiagram { … }` (it applies the same properties under `root { … }`). The Salt diagram ignores the `<style>` block entirely, `root` included.
