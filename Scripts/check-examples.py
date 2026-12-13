#!/usr/bin/env python3
"""Checks the gallery's example manifests without building the app.

Every `Sources/DiagramGallery/Resources/Examples/<engine>/sections.json`
must parse, name only files that exist beside it, and every file there
must be listed; JSON examples must parse; titles and summaries must be
present. Runs in CI on Linux; the macOS job then draws every example.
"""
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent / "Sources/DiagramGallery/Resources/Examples"
ENGINES = {"mermaid", "plantuml", "graphviz", "typst", "katex", "vegalite", "echarts", "antv"}
problems = []
count = 0
for folder in sorted(p for p in ROOT.iterdir() if p.is_dir()):
    if folder.name not in ENGINES:
        problems.append(f"{folder.name}: not an engine id")
        continue
    manifest = folder / "sections.json"
    try:
        sections = json.loads(manifest.read_text(encoding="utf-8"))["sections"]
    except Exception as error:  # noqa: BLE001 - report any manifest failure
        problems.append(f"{manifest}: {error}")
        continue
    listed = set()
    for section in sections:
        for key in ("title", "symbol", "examples"):
            if not section.get(key):
                problems.append(f"{folder.name}: section without {key}")
        for entry in section.get("examples", []):
            name = entry.get("file", "")
            listed.add(name)
            count += 1
            path = folder / name
            if not path.is_file():
                problems.append(f"{folder.name}/{name}: missing")
                continue
            if not entry.get("title") or not entry.get("summary"):
                problems.append(f"{folder.name}/{name}: title or summary missing")
            text = path.read_text(encoding="utf-8")
            if not text.strip():
                problems.append(f"{folder.name}/{name}: empty")
            if name.endswith(".json"):
                try:
                    json.loads(text)
                except json.JSONDecodeError as error:
                    problems.append(f"{folder.name}/{name}: {error}")
    for path in folder.iterdir():
        if path.name != "sections.json" and path.name not in listed:
            problems.append(f"{folder.name}/{path.name}: not listed in sections.json")
if problems:
    print("\n".join(problems))
    sys.exit(1)
print(f"{count} examples in {len(list(ROOT.iterdir()))} engines are consistent.")
