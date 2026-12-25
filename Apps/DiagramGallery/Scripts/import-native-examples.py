#!/usr/bin/env python3
"""Builds the gallery's examples for the native engines: Composition,
Colour, Maps and Swift Charts.

The native engines keep their examples in their own formats, not in an
`Examples/Catalog/catalog.json` like the JavaScript and Rust engines. This
script reads them at the released tag the engine pins and writes the
gallery's manifests:

- `composition/catalog.json` from Swift-Composition-Graphics'
  `Examples/Catalog/R0/specimens.json` and `Catalogue/R0/profiles.json`, one
  type per design profile with its simple, advanced and showcase request, as
  far as `readiness.json` lists the request as drawn completely.
  `composition/assets.json` lists the pictures the requests name; the gallery
  hands them to the engine, whose standard registration has none.
- `color/catalog.json` from Swift-Color-Graphics'
  `Examples/Catalog/R1/specimens.json` and `Catalogue/R1/profiles.json`: one
  type per profile with its three tiers. Each example is a `*.color.json`
  document with the swatches, role schemas, role modes and images its request
  names, and the request's frame as its size.
- `map/sections.json` from Swift-Cartography's `Examples/MapDeclarations`
  (the qualified waves listed in MAP) and `Examples/MapDiagrams`: one
  `*.map.json` per declaration, a sibling `*.inputs.json` merged in as
  `inputs`, the frame as its size.
- `charts/sections.json` from Swift-Chart-Graphics' `Profiles.json`: the
  example of every chart the adapter draws, one `*.chart.json` per type. The
  examples, names and purposes are those of Swift-Diagram-Catalog, in the
  version that this package takes.

`SOURCE.json` records repository, ref and commit, as `sync-examples.py` does.

    python3 Scripts/import-native-examples.py                       # all, refs below
    python3 Scripts/import-native-examples.py --local map=../Swift-Cartography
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
    "composition": {"repository": "https://github.com/ThorFuchs/Swift-Composition-Graphics", "ref": "0.5.0"},
    "color": {"repository": "https://github.com/ThorFuchs/Swift-Color-Graphics", "ref": "0.1.0"},
    "map": {"repository": "https://github.com/ThorFuchs/Swift-Cartography", "ref": "0.4.0"},
    "charts": {"repository": "https://github.com/ThorFuchs/Swift-Chart-Graphics", "ref": "claude/project-thread-2cojml"},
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


def composition(repo):
    target = fresh("composition")
    r0 = repo / "Examples/Catalog/R0"
    source = json.loads((r0 / "specimens.json").read_text(encoding="utf-8"))
    specimens = {s["id"]: s for s in source["specimens"]}
    profiles = {p["id"]: p for p in json.loads((repo / "Catalogue/R0/profiles.json").read_text(encoding="utf-8"))["profiles"]}
    inventory = json.loads((r0 / "readiness.json").read_text(encoding="utf-8"))
    types, named = {}, set()
    for example in inventory["examples"]:  # in catalogue order: simple, advanced, showcase
        incomplete = [r for r in example["results"] if r["outcome"] != "rendered"]
        if incomplete:
            print(f"skipped {example['id']}: {incomplete}")
            continue
        request, profile = specimens[example["id"]]["request"], profiles[example["profile"]]
        short = profile["id"].removeprefix("composition.")
        file = f"{short}/{example['tier']}.composition.json"
        (target / short).mkdir(exist_ok=True)
        (target / file).write_text(json.dumps(request, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        named |= {a["assetID"] for a in example["assets"]}
        title = request["input"].get("title") if isinstance(request.get("input"), dict) else None
        kind = types.setdefault(short, {
            "id": short, "title": profile["name"], "summary": profile["intent"],
            "symbol": FAMILY_SYMBOLS.get(profile["familyID"], "rectangle.3.group"), "examples": []})
        kind["examples"].append({
            "file": file, "tier": example["tier"], "title": title if isinstance(title, str) and title else profile["name"],
            "summary": f"{profile['name']}: {profile['intent']}", "darkSafe": True})
    bindings = [b for b in source["assetBindings"] if b["assetID"] in named]
    for binding in bindings:
        (target / binding["path"]).parent.mkdir(exist_ok=True)
        shutil.copyfile(r0 / binding["path"], target / binding["path"])
    (target / "assets.json").write_text(json.dumps(bindings, indent=2) + "\n", encoding="utf-8")
    manifest = {"schemaVersion": 1, "engine": "composition", "tiers": ["simple", "advanced", "showcase"],
                "types": list(types.values())}
    (target / "catalog.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    return sum(len(t["examples"]) for t in types.values())


COLOR_SYMBOLS = {
    "swatch": "square.fill", "palette": "swatchpalette", "color-gradient": "rectangle.lefthalf.inset.filled",
    "color-grid": "square.grid.3x3.fill", "color-tone-scale": "square.stack.3d.down.forward",
    "color-hue-wheel": "circle.hexagongrid", "color-table": "tablecells", "color-role-system": "square.on.square",
    "image-derived-color": "photo", "color-usage": "chart.bar.doc.horizontal",
    "color-pair-review": "circle.lefthalf.filled", "color-vision-preview": "eye",
}


def strings(value):
    """Every string in a JSON value: the identifiers a request names."""
    if isinstance(value, str):
        yield value
    elif isinstance(value, dict):
        for item in value.values():
            yield from strings(item)
    elif isinstance(value, list):
        for item in value:
            yield from strings(item)


def color_context(catalog, request):
    """The part of the catalogue's context that a request names."""
    named = set(strings(request))
    modes = [m for m in catalog["roleModes"] if m["id"] in named]
    schema_ids = named | {m["schemaID"] for m in modes}
    schemas = [s for s in catalog["roleSchemas"] if s["id"] in schema_ids]
    swatch_ids = named | set(strings([m["bindings"] for m in modes]))
    context = {"swatches": [s for s in catalog["swatches"] if s["id"] in swatch_ids]}
    if schemas:
        context["roleSchemas"] = schemas
    if modes:
        context["roleModes"] = modes
    images = [i for i in catalog.get("images", []) if i["id"] in named]
    if images:
        context["images"] = images
    return context

CSS_REQUESTS = [
    ("css-palette", "CSS palette", "Eight CSS named colours in a grid, with name, hex and catalogue entry."),
    ("css-table", "CSS colour table", "CSS named colours with their catalogue metadata in a table."),
    ("css-contrast", "CSS contrast pairs", "Contrast of CSS named colours as foreground and background."),
]


def color(repo):
    target = fresh("color")
    catalog = json.loads((repo / "Examples/Catalog/R1/specimens.json").read_text(encoding="utf-8"))
    profiles = json.loads((repo / "Catalogue/R1/profiles.json").read_text(encoding="utf-8"))["profiles"]
    by_profile = {}
    for specimen in catalog["specimens"]:
        by_profile.setdefault(specimen["request"]["profile"], []).append(specimen)
    types, count = [], 0
    for profile in profiles:
        examples = sorted(by_profile.get(profile["id"], []),
                          key=lambda s: ["simple", "advanced", "showcase"].index(s["tier"]))
        if [s["tier"] for s in examples] != ["simple", "advanced", "showcase"]:
            continue
        (target / profile["id"]).mkdir()
        entries = []
        for specimen in examples:
            request = specimen["request"]
            document = {"context": color_context(catalog, request), "request": request}
            file = f"{profile['id']}/{specimen['tier']}.color.json"
            (target / file).write_text(json.dumps(document, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
            frame = request["frame"]
            entries.append({
                "file": file, "tier": specimen["tier"], "title": profile["name"],
                "summary": specimen["description"], "darkSafe": True, "size": [frame["width"], frame["height"]],
            })
            count += 1
        types.append({"id": profile["id"], "title": profile["name"], "summary": profile["intent"],
                      "symbol": COLOR_SYMBOLS.get(profile["familyID"], "paintpalette"), "examples": entries})
    # Swatches bound to the built-in CSS named-colour catalogue (CG04): one
    # type without tiers, from the engine's own diagram and the CG04 requests.
    (target / "css").mkdir()
    css_context = json.loads((repo / "Examples/CG04/context.json").read_text(encoding="utf-8"))
    css_context.pop("note", None)
    css = [("named-colors", json.loads((repo / "Examples/Diagrams/css-named-colors.color.json").read_text(encoding="utf-8")),
            "CSS named colours", "Swatches bound to the CSS named-colour catalogue, across CSS Color 3 and 4.")]
    for name, title, summary in CSS_REQUESTS:
        request = json.loads((repo / f"Examples/CG04/requests/{name}.json").read_text(encoding="utf-8"))
        css.append((name.removeprefix("css-"), {"context": css_context, "bind": ["css-named-color"], "request": request},
                    title, summary))
    entries = []
    for name, document, title, summary in css:
        file = f"css/{name}.color.json"
        (target / file).write_text(json.dumps(document, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        frame = document["request"]["frame"]
        entries.append({"file": file, "title": title, "summary": summary, "darkSafe": True,
                        "size": [frame["width"], frame["height"]]})
        count += 1
    types.append({"id": "css", "title": "CSS Named Colours", "symbol": "curlybraces.square",
                  "summary": "Swatches that name a CSS colour and take its value from the bound catalogue.",
                  "examples": entries})
    manifest = {"schemaVersion": 1, "engine": "color", "tiers": ["simple", "advanced", "showcase"], "types": types}
    (target / "catalog.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    return count


# The map declarations the gallery shows, by section: (path under Examples, title, summary).
MAP = [
    ("World and locators", "globe.europe.africa", [
        ("MapDiagrams/world-political.map.json", "World", "The political world map preset, labelled in English."),
        ("MapDeclarations/SC05/world-pacific.json", "Pacific-centred world", "The world centred on the Pacific, split at the antimeridian."),
        ("MapDeclarations/SC06b/world-natural-earth.json", "Natural Earth world", "The world on the Natural Earth projection."),
        ("MapDeclarations/SC05b/world-political-de.json", "World, in German", "The political world labelled in German."),
        ("MapDeclarations/SC05b/world-peaks.json", "Peaks of the world", "High points of every continent with their names and elevations."),
        ("MapDeclarations/SC09/world-capitals.json", "World capitals", "Capitals on a world map with graticule, sphere outline and a legend."),
        ("MapDeclarations/SC09/world-cities-region.json", "Cities of a region", "Populated places filtered to one region of the world."),
        ("MapDeclarations/SC05/country-locator-zaf.json", "South Africa locator", "A country locator for South Africa."),
        ("MapDiagrams/country-locator.map.json", "Kenya locator", "A country locator for Kenya from preset S09."),
        ("MapDeclarations/SC05/country-outline-zaf.json", "South Africa outline", "The outline of one country, preset S07."),
        ("MapDiagrams/japan-locator.map.json", "Japan", "Japan highlighted on an equal-area projection, labelled in Japanese, with a locator inset."),
        ("MapDeclarations/SC06b/southern-africa-locator.json", "Southern Africa locator", "A focus country in its region on an automatic projection, labelled in German."),
    ]),
    ("Regions", "map", [
        ("MapDiagrams/europe-albers.map.json", "Europe", "Europe on an automatic equal-area projection in the political atlas theme, with graticule and inset."),
        ("MapDeclarations/SC05/regional-europe.json", "Europe with rivers and lakes", "Countries, lakes, rivers and populated places of Europe."),
        ("MapDeclarations/SC05/pacific-fiji.json", "Fiji", "A Pacific country across the antimeridian."),
        ("MapDeclarations/SC05b/southern-africa-de.json", "Southern Africa", "Southern Africa with places labelled in German."),
        ("MapDeclarations/SC05b/russia-ar.json", "Russia, in Arabic", "Russia across eleven time zones, labelled right to left in Arabic."),
        ("MapDeclarations/SC06/airports-europe.json", "Airports and ports of Europe", "Airports and ports from the catalogue over the countries of Europe."),
        ("MapDeclarations/SC09/africa-boundaries.json", "Africa boundaries", "Countries of Africa filtered by continent, with international and dashed disputed boundaries."),
        ("MapDeclarations/SC09/south-africa-gazetteer.json", "South Africa gazetteer", "A country with its named places, preset S08."),
    ]),
    ("Physical and coastlines", "mountain.2", [
        ("MapDiagrams/physical-alps.map.json", "Alps", "A physical map of the Alps with dense German labels."),
        ("MapDeclarations/SC06/physical-world.json", "Physical world", "The physical world: land, water, rivers and lakes."),
        ("MapDeclarations/SC06/compare-norway-fjords.json", "Norwegian fjords", "A ragged coastline at the Standard scale."),
        ("MapDeclarations/SC06/compare-chile-fjords.json", "Chilean fjords", "The fjords and islands of southern Chile."),
        ("MapDeclarations/SC06/compare-aegean.json", "Aegean islands", "The islands of the Aegean Sea."),
        ("MapDeclarations/SC06/compare-caribbean.json", "Caribbean", "The islands of the Caribbean."),
        ("MapDeclarations/SC06/compare-indonesia.json", "Indonesia", "The archipelago of Indonesia."),
    ]),
    ("Projections", "globe", [
        ("MapDeclarations/SC06b/arctic-polar.json", "Arctic", "The Arctic on an automatic polar projection."),
        ("MapDeclarations/SC06b/antarctica-polar.json", "Antarctica", "Antarctica on an automatic polar projection."),
        ("MapDeclarations/SC06b/south-america-hemisphere.json", "South America hemisphere", "A hemisphere centred on South America."),
        ("MapDeclarations/SC09/africa-hemisphere.json", "Africa hemisphere", "A hemisphere centred on Africa."),
        ("MapDeclarations/SC09/twin-hemispheres.json", "Twin hemispheres", "The world as two equal-area hemispheres, with political colouring and capitals."),
    ]),
    ("Your data", "point.topleft.down.to.point.bottomright.curvepath", [
        ("MapDiagrams/route-with-stops.map.json", "Route with stops", "A great-circle route from Lisbon to Warsaw with labelled stops, from inputs in the document."),
        ("MapDeclarations/SC05/point-path-route.json", "Around the world", "Great-circle legs from Frankfurt to Santiago over a Pacific-centred world."),
        ("MapDeclarations/SC05b/labelled-route.json", "Labelled route", "A route whose stops carry labels, placed without collisions."),
    ]),
]


def maps(repo):
    target = fresh("map")
    sections, count = [], 0
    for title, symbol, examples in MAP:
        entries = []
        for path, name, summary in examples:
            source = repo / "Examples" / path
            document = json.loads(source.read_text(encoding="utf-8"))
            inputs = source.with_name(source.name.removesuffix(".json") + ".inputs.json")
            if inputs.exists():
                document["inputs"] = json.loads(inputs.read_text(encoding="utf-8"))
            file = source.name.removesuffix(".map.json").removesuffix(".json") + ".map.json"
            (target / file).write_text(json.dumps(document, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
            frame = document.get("frame", {})
            # The frame's size, or the gallery's map default for a preset that sets none.
            entry = {"file": file, "title": name, "summary": summary,
                     "size": [frame.get("width", 800), frame.get("height", 500)]}
            entries.append(entry)
            count += 1
        sections.append({"title": title, "symbol": symbol, "examples": entries})
    (target / "sections.json").write_text(json.dumps({"sections": sections}, indent=2, ensure_ascii=False) + "\n",
                                          encoding="utf-8")
    return count


CHART_SYMBOLS = {
    "keyed-measures": "chart.bar", "sample-populations": "chart.bar.xaxis", "multivariate-observations": "chart.dots.scatter",
    "indexed-series": "chart.xyaxis.line", "indexed-grids": "square.grid.3x3", "trees": "square.split.2x2",
    "graphs": "point.3.connected.trianglepath.dotted", "geography": "map", "fields": "function",
}
# The adapter takes no images.
WITHOUT_ADAPTER = {"multivariate-observations/scatter/image-scatter"}


def charts(repo):
    target = fresh("charts")
    profiles = json.loads((repo / "Sources/ChartGraphicsCore/Profiles.json").read_text(encoding="utf-8"))
    qualified = {profile["id"] for profile in profiles if profile["state"] == "qualified"}
    taxonomy = json.loads((ROOT.parents[1] / "Sources/DiagramCatalog/Resources/taxonomy.json").read_text(encoding="utf-8"))
    sys.path.insert(0, str(ROOT.parents[1] / "Scripts/Docs"))
    import contracts as catalogue
    contracts = pathlib.Path(catalogue.checkout(str(ROOT.parents[1])))
    sections, drawn = [], set()
    for model in catalogue.name(taxonomy["models"], str(ROOT.parents[1])):
        entries = []
        for family in model["families"]:
            for profile in family["profiles"]:
                selector = f"{model['id']}/{family['id']}/{profile['id']}"
                if selector not in qualified or selector in WITHOUT_ADAPTER or selector in drawn:
                    continue
                drawn.add(selector)
                example = json.loads((contracts / f"{selector}.json").read_text(encoding="utf-8"))["example"]
                document = {"selector": selector, "context": {}, **example}
                file = f"{model['id']}/{profile['id']}.chart.json"
                (target / model["id"]).mkdir(exist_ok=True)
                (target / file).write_text(json.dumps(document, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
                entries.append({"file": file, "title": profile["name"], "summary": profile["purpose"], "size": [640, 400]})
        if entries:
            sections.append({"title": model["name"], "symbol": CHART_SYMBOLS[model["id"]], "examples": entries})
    missing = qualified - drawn - WITHOUT_ADAPTER
    if missing:
        sys.exit(f"not in the catalogue: {sorted(missing)}")
    (target / "sections.json").write_text(json.dumps({"sections": sections}, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    return len(drawn)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("engines", nargs="*", help="composition, color, map, charts (default: all)")
    parser.add_argument("--local", action="append", default=[], metavar="ENGINE=PATH",
                        help="read from a local checkout instead of cloning the ref")
    args = parser.parse_args()
    local = dict(item.split("=", 1) for item in args.local)
    engines = args.engines or list(SOURCES)
    builders = {"composition": composition, "color": color, "map": maps, "charts": charts}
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
