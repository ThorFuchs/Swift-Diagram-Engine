# EBNF: a rule named `title` becomes the diagram title

## Version

PlantUML 1.2026.10, JavaScript build (`@plantuml/core` 1.2026.10 from npm), rendered to SVG with `renderToString`.

## Minimal reproduction

```plantuml
@startebnf
title = word, { word };
word = "a" | "b";
@endebnf
```

Render it to SVG with `renderToString` (light mode unless the title says dark mode; dark mode with the `dark: true` option).

## Expected

Two rules, `title` and `word`.

## Actual

The first line is read as the `title` command: the diagram's title reads `word, { word };` and only the rule `word` is drawn.
