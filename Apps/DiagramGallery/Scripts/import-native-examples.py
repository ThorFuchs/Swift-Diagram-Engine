#!/usr/bin/env python3
"""Builds the gallery's examples for the native engines, Plot and Composition.

Swift-Plot and Swift-Composition-Graphics keep their examples in their own
formats, not in an `Examples/Catalog/catalog.json` like the JavaScript and
Rust engines. This script reads them at the released tag the engine pins and
writes the gallery's manifests:

- `plot/sections.json` from Swift-Plot's `Examples/*.plot.json`, one section
  of marks without tiers;
- `composition/catalog.json` from Swift-Composition-Graphics'
  `Examples/Catalog/R0/specimens.json` and `Catalogue/R0/profiles.json`, one
  type per design profile with its simple, advanced and showcase request.
  Profiles whose requests name a bound asset (an image or graphic) are left
  out: the engine's standard registration binds no assets.

`SOURCE.json` records repository, ref and commit, as `sync-examples.py` does.

    python3 Scripts/import-native-examples.py                       # both, refs below
    python3 Scripts/import-native-examples.py --local plot=../Swift-Plot
"""
import argparse
import json
import pathlib
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
DESTINATION = ROOT / "Sources/DiagramGallery/Resources/Examples"
SOURCES = {
    "plot": {"repository": "https://github.com/ThorFuchs/Swift-Plot", "ref": "0.1.0"},
    "composition": {"repository": "https://github.com/ThorFuchs/Swift-Composition-Graphics", "ref": "0.1.0"},
}

# What each Plot example shows; the files carry no titles of their own.
PLOT = {
    "bars": ("Penguins by species", "Counts grouped on x with a zero rule."),
    "boxplot": ("Body mass box plot", "Quartiles, whiskers and outliers per species."),
    "density": ("Bill density", "Contours of a two-dimensional density estimate."),
    "facets": ("Faceted scatter", "One panel per island, shared scales."),
    "globe": ("Globe", "An equal-earth projection with sphere, graticule and a polygon."),
    "heatmap": ("Heat map", "Binned cells coloured by count."),
    "histogram": ("Histogram", "Body mass binned on x and counted."),
    "lines": ("Two series", "Lines and dots over time with a colour legend."),
    "raster": ("Raster", "A continuous field drawn as a raster."),
    "scatter": ("Scatter plot", "Bill length against depth, coloured by species."),
    "stacked-area": ("Stacked areas", "Monthly series stacked over a fixed time domain."),
    "tree": ("Tree", "A path hierarchy laid out as a tidy tree."),
}

FAMILY_SYMBOLS = {
    "scalar": "number.square", "series": "chart.xyaxis.line", "comparison": "arrow.left.arrow.right.square",
    "record": "list.bullet.rectangle", "status": "checkmark.seal", "text": "text.quote",
    "media": "photo.on.rectangle", "collection": "square.grid.2x2", "editorial": "doc.richtext",
    "multi-figure": "rectangle.split.3x1", "authored-composition": "rectangle.3.group",
}


def git(*args, cwd=None):
    return subprocess.run(["git", *args], cwd=cwd, check=True, capture_output=True, text=True).stdout.strip()


def checkout(engine, source, workspace, local):
    if engine in local:
        path = pathlib.Path(local[engine]).resolve()
        return path, git("rev-parse", "HEAD", cwd=path)
    path = workspace / engine
    git("clone", "--quiet", "--depth", "1", "--branch", source["ref"], source["repository"], str(path))
    return path, git("rev-parse", "HEAD", cwd=path)


def fresh(engine):
    target = DESTINATION / engine
    if target.exists():
        shutil.rmtree(target)
    target.mkdir(parents=True)
    return target


def plot(repo):
    target = fresh("plot")
    entries = []
    for path in sorted((repo / "Examples").glob("*.plot.json")):
        name = path.name.removesuffix(".plot.json")
        title, summary = PLOT.get(name, (name.replace("-", " ").capitalize(), "An Observable Plot specification."))
        shutil.copy2(path, target / path.name)
        entries.append({"file": path.name, "title": title, "summary": summary})
    manifest = {"sections": [{"title": "Marks", "symbol": "chart.dots.scatter", "examples": entries}]}
    (target / "sections.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return len(entries)


def composition(repo):
    target = fresh("composition")
    specimens = json.loads((repo / "Examples/Catalog/R0/specimens.json").read_text(encoding="utf-8"))
    profiles = json.loads((repo / "Catalogue/R0/profiles.json").read_text(encoding="utf-8"))["profiles"]
    by_profile = {}
    for specimen in specimens["specimens"]:
        by_profile.setdefault(specimen["request"]["profile"], []).append(specimen)
    types, count = [], 0
    for profile in profiles:
        examples = sorted(by_profile.get(profile["id"], []),
                          key=lambda s: ["simple", "advanced", "showcase"].index(s["tier"]))
        if [s["tier"] for s in examples] != ["simple", "advanced", "showcase"]:
            continue
        if any('"asset"' in json.dumps(s["request"]) or "assetID" in json.dumps(s["request"]) for s in examples):
            continue
        short = profile["id"].removeprefix("composition.")
        (target / short).mkdir()
        entries = []
        for specimen in examples:
            file = f"{short}/{specimen['tier']}.composition.json"
            (target / file).write_text(json.dumps(specimen["request"], indent=2, ensure_ascii=False) + "\n",
                                       encoding="utf-8")
            data = specimen["request"].get("input")
            title = data.get("title") if isinstance(data, dict) and isinstance(data.get("title"), str) else None
            entries.append({
                "file": file, "tier": specimen["tier"], "title": title or profile["name"],
                "summary": f"{profile['name']}: {profile['intent']}", "darkSafe": True,
            })
            count += 1
        types.append({"id": short, "title": profile["name"], "summary": profile["intent"],
                      "symbol": FAMILY_SYMBOLS.get(profile["familyID"], "rectangle.3.group"), "examples": entries})
    manifest = {"schemaVersion": 1, "engine": "composition", "tiers": ["simple", "advanced", "showcase"],
                "types": types}
    (target / "catalog.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    return count


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("engines", nargs="*", help="plot, composition (default: both)")
    parser.add_argument("--local", action="append", default=[], metavar="ENGINE=PATH",
                        help="read from a local checkout instead of cloning the ref")
    args = parser.parse_args()
    local = dict(item.split("=", 1) for item in args.local)
    engines = args.engines or list(SOURCES)
    builders = {"plot": plot, "composition": composition}
    with tempfile.TemporaryDirectory() as temporary:
        for engine in engines:
            if engine not in SOURCES:
                sys.exit(f"unknown engine: {engine}")
            source = SOURCES[engine]
            repo, commit = checkout(engine, source, pathlib.Path(temporary), local)
            count = builders[engine](repo)
            record = {"repository": source["repository"], "ref": source["ref"], "commit": commit}
            (DESTINATION / engine / "SOURCE.json").write_text(json.dumps(record, indent=2) + "\n", encoding="utf-8")
            print(f"{engine}: {count} examples from {source['ref']} ({commit[:7]})")


if __name__ == "__main__":
    main()
