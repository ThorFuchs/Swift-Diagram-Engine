#!/usr/bin/env python3
"""Checks the gallery's example manifests without building the app.

Each engine folder under `Sources/DiagramGallery/Resources/Examples/` holds
either a `catalog.json` copied from the engine repository (types, each with a
simple, an advanced and a showcase example, then variations without a tier) or
the older `sections.json`.
The manifest must parse, name only files that exist, and list every file;
JSON examples must parse; titles and summaries must be present. An `assets.json`
lists the pictures that requests name by `assetID`; both sides must match. The
examples of a native engine come from the version the engine package requires.
Runs in CI
on Linux; the macOS job then draws every example.
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent / "Sources/DiagramGallery/Resources/Examples"
ENGINES = {"mermaid", "plantuml", "graphviz", "vegalite", "echarts", "antv", "plot", "composition", "temporal", "color", "typography", "map",
           "charts", "trees"}
# The examples of these engines are read at the tag the engine package requires.
NATIVE = {"composition", "color", "map", "charts"}
PACKAGE = (ROOT.parents[5] / "Package.swift").read_text(encoding="utf-8")
problems = []
count = 0


def asset_ids(value):
    """Every asset ID that a request names."""
    if isinstance(value, dict):
        if isinstance(value.get("assetID"), str):
            yield value["assetID"]
        for item in value.values():
            yield from asset_ids(item)
    elif isinstance(value, list):
        for item in value:
            yield from asset_ids(item)


for folder in sorted(p for p in ROOT.iterdir() if p.is_dir()):
    if folder.name not in ENGINES:
        problems.append(f"{folder.name}: not an engine id")
        continue
    catalog, legacy = folder / "catalog.json", folder / "sections.json"
    manifest = catalog if catalog.exists() else legacy
    try:
        data = json.loads(manifest.read_text(encoding="utf-8"))
        groups = data["types"] if manifest == catalog else data["sections"]
    except Exception as error:  # noqa: BLE001 - report any manifest failure
        problems.append(f"{manifest}: {error}")
        continue
    listed = {manifest.name, "SOURCE.json", "README.md"}
    if folder.name in NATIVE:
        source = json.loads((folder / "SOURCE.json").read_text(encoding="utf-8"))
        package = source["repository"].rsplit("/", 1)[-1]
        required = re.search(re.escape(package) + r'\.git", [^)]*(?:from|branch): "([^"]+)"', PACKAGE)
        if not required or required.group(1) != source["ref"]:
            problems.append(f"{folder.name}: examples from {source['ref']}, but Package.swift requires "
                            f"{package} {required.group(1) if required else 'nowhere'}")
    assets, named = {}, set()
    if (folder / "assets.json").exists():
        listed.add("assets.json")
        assets = {a["assetID"]: a["path"] for a in json.loads((folder / "assets.json").read_text(encoding="utf-8"))}
        listed |= set(assets.values())
        problems += [f"{folder.name}/{path}: missing" for path in assets.values() if not (folder / path).is_file()]
    for group in groups:
        for key in ("title", "symbol", "examples"):
            if not group.get(key):
                problems.append(f"{folder.name}: section without {key}")
        if manifest == catalog:
            # A diagram type has one example per tier and then its variations
            # without one, or (for collections an engine keeps outside its
            # tiered catalogue) no tiers at all.
            tiers = [entry.get("tier") for entry in group.get("examples", [])]
            if any(tiers) and (tiers[:3] != ["simple", "advanced", "showcase"] or any(tiers[3:])):
                problems.append(f"{folder.name}/{group.get('id')}: tiers are {tiers}")
        for entry in group.get("examples", []):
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
                    document = json.loads(text)
                    if folder.name == "composition":
                        named |= set(asset_ids(document))
                except json.JSONDecodeError as error:
                    problems.append(f"{folder.name}/{name}: {error}")
    if named != set(assets):
        problems.append(f"{folder.name}: requests name the assets {sorted(named)}, assets.json lists {sorted(assets)}")
    for path in sorted(p for p in folder.rglob("*") if p.is_file()):
        relative = str(path.relative_to(folder))
        if relative not in listed:
            problems.append(f"{folder.name}/{relative}: not listed in {manifest.name}")
if problems:
    print("\n".join(problems))
    sys.exit(1)
print(f"{count} examples in {len(list(ROOT.iterdir()))} engines are consistent.")
