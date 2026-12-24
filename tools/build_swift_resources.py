#!/usr/bin/env python3
"""Project the YAML/TSV/JSON catalogue into the JSON resources of the
`DiagramCatalog` module of Swift-Diagrams.

The catalogue files under catalog/, schema/ and contracts/ stay the source of
truth. This script only reshapes them into plain JSON so that the Swift
package decodes them with Foundation and needs no YAML dependency.

    python3 tools/build_swift_resources.py           # regenerate
    python3 tools/build_swift_resources.py --check   # fail if stale (CI)
"""
from __future__ import annotations

import argparse
import csv
import datetime as dt
import json
import sys
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "Sources/DiagramCatalog/Resources"
X06 = ROOT / "catalog/unified-x06"
SPECIMENS = ROOT / "catalog/specimens"
BINDINGS = ROOT / "catalog/ontology/specimen-bindings-r3a1.tsv"
# Additive overlays on the frozen X06 baseline, in order. Each may hold
# taxonomy.yaml (new model groups), profiles.tsv and families.tsv (X06
# columns), engines.yaml (engine entries, updates of an engine's state and
# exclusion amendments), specimens/*.yaml (specimens that carry their own
# `binding`) and contracts/*.yaml (parts that replace those of a specimen in
# SPECIMENS, whose files stay as the X04 census recorded them). `extensions` in taxonomy.yaml adds families and profiles to a
# model that already exists, also to one of X06, whose own files stay unchanged.
OVERLAYS = [ROOT / "catalog/typography-w1", ROOT / "catalog/portfolio"]
CONTRACT_PARTS = {"semantics", "input", "parameters", "example"}
# What the data fields and parameters of every specimen mean (README there).
INPUT_ROLES = ROOT / "catalog/input-roles"
KINDS = {"dimension", "measure", "geometry", "layout", "asset", "color"}
SCALES = {"nominal", "ordinal", "quantitative", "temporal"}
SECTIONS = {"projection", "presentation"}

# Which type each gallery example shows, and what draws a type.
EXAMPLE_TYPES = ROOT / "catalog/examples/example-types.tsv"
GALLERY = ROOT / "Apps/DiagramGallery/Sources/DiagramGallery/Resources/Examples"
UNRELEASED = ROOT / "catalog/realizations/unreleased.tsv"
ADAPTERS = ROOT / "catalog/realizations/adapters.tsv"
RECIPES = ROOT / "Sources/DiagramProjection/Resources/Recipes"
COVERAGE = ROOT / "docs/type-coverage.md"
# The gallery's folder of each engine, and whether the engine's own input
# names the type (native) or an author wrote source that shows it (example).
GALLERY_ENGINES = {
    "antv": ("antv-g2", "example"), "echarts": ("echarts", "example"), "graphviz": ("graphviz", "example"),
    "mermaid": ("mermaid", "example"), "plantuml": ("plantuml", "example"), "plot": ("plot", "example"),
    "vegalite": ("vega-lite", "example"), "color": ("color-graphics", "native"),
    "composition": ("composition-graphics", "native"), "map": ("cartography", "native"),
    "temporal": ("temporal-graphics", "native"), "typography": ("typography-graphics", "native"),
    "charts": ("chart-graphics", "native"), "trees": ("graph-graphics", "native"),
}
# Words of a profile id that aren't written as they stand.
WORDS = {"uml": "UML", "c4": "C4", "roc": "ROC", "ohlc": "OHLC", "xy": "XY", "ui": "UI", "cdf": "CDF", "upset": "UpSet",
         "isotype": "ISOTYPE", "cynefin": "Cynefin", "wardley": "Wardley", "venn": "Venn", "ishikawa": "Ishikawa",
         "delaunay": "Delaunay", "voronoi": "Voronoi", "chen": "Chen", "renko": "Renko", "gantt": "Gantt",
         "kanban": "Kanban", "sankey": "Sankey", "marimekko": "Marimekko"}

# The DTCG style inputs under contracts/design/ are not bundled here: the
# resolver and its candidate themes ship in Swift-Styles, which this
# module depends on.


def tsv(path: Path) -> list[dict[str, str]]:
    with path.open(newline="", encoding="utf-8") as handle:
        return list(csv.DictReader(handle, delimiter="\t"))


def split(value: str) -> list[str]:
    return [part.strip() for part in value.split(",") if part.strip()]


def opt(value: str | None) -> str | None:
    return value if value else None


def plain(value):
    """YAML may yield dates; JSON resources carry them as ISO strings."""
    if isinstance(value, dict):
        return {str(k): plain(v) for k, v in value.items()}
    if isinstance(value, list):
        return [plain(v) for v in value]
    if isinstance(value, (dt.date, dt.datetime)):
        return value.isoformat()
    return value


def display_name(profile_id: str) -> str:
    """`calendar.month-grid` is Month grid; the family says calendar."""
    words = profile_id.split(".")[-1].split("-")
    text = " ".join(WORDS.get(word, word) for word in words)
    return text[0].upper() + text[1:]


def build_taxonomy() -> dict:
    taxonomy = yaml.safe_load((X06 / "taxonomy.yaml").read_text(encoding="utf-8"))
    families_tsv = {row["qualified_family_id"]: row for row in tsv(X06 / "families.tsv")}
    profiles_tsv = {row["qualified_profile_id"]: row for row in tsv(X06 / "profiles.tsv")}
    for overlay in OVERLAYS:
        additions = yaml.safe_load((overlay / "taxonomy.yaml").read_text(encoding="utf-8"))
        groups = additions["groups"]
        known = {group["model"] for group in taxonomy["groups"]}
        if any(group["model"] in known for group in groups):
            raise SystemExit(f"{overlay}: overlays add models, they do not change X06 ones")
        taxonomy["groups"] += groups
        for extension in additions.get("extensions", []):
            model = next((g for g in taxonomy["groups"] if g["model"] == extension["model"]), None)
            if model is None:
                raise SystemExit(f"{overlay}: {extension['model']} is no model that can be extended")
            for family in extension["families"]:
                existing = next((f for f in model["families"] if f["id"] == family["id"]), None)
                if existing is None:
                    model["families"].append(family)
                else:
                    existing["profiles"] = existing["profiles"] + family["profiles"]
        for name, table in (("families.tsv", families_tsv), ("profiles.tsv", profiles_tsv)):
            key = "qualified_family_id" if name == "families.tsv" else "qualified_profile_id"
            for row in tsv(overlay / name):
                if row[key] in table:
                    raise SystemExit(f"{overlay / name}: {row[key]} is already in X06")
                table[row[key]] = row
    seen: set[str] = set()

    models = []
    for group in taxonomy["groups"]:
        definition = group["definition"]
        model_id = group["model"]
        families = []
        for family in group["families"]:
            qualified_family = f"{model_id}/{family['id']}"
            family_row = families_tsv.get(qualified_family, {})
            profiles = []
            for profile_id in family["profiles"]:
                qualified = f"{qualified_family}/{profile_id}"
                row = profiles_tsv.get(qualified)
                if row is None:
                    raise SystemExit(f"profile {qualified} missing from profiles.tsv")
                seen.add(qualified)
                profiles.append({
                    "id": profile_id,
                    "name": display_name(profile_id),
                    "purpose": row["purpose"],
                    "contract": opt(row["contract"]),
                    "status": row["status"],
                    "parameters": opt(row["parameters"]),
                    "historicalEngines": split(row["engines"]),
                    "candidateEngines": split(row["candidate_engines"]),
                    "historicalEvidenceCount": int(row["historical_evidence_count"] or 0),
                    "supplementalCaseCount": int(row["supplemental_declaration_or_case_count"] or 0),
                    "semanticInput": opt(row["semantic_input"]),
                    "requiredChecks": opt(row["required_checks"]),
                    "decisionStatus": row["decision_status"],
                    "realizationEvidence": row["realization_evidence"],
                    "runtimeAdmission": row["runtime_admission"],
                    "contractMaturity": row["contract_maturity"],
                })
            families.append({
                "id": family["id"],
                "name": family["name"],
                "purpose": family["purpose"],
                "qualification": family["qualification"],
                "origin": family["origin"],
                "contextualIntent": opt(family_row.get("contextual_intent", "")),
                "profiles": profiles,
            })
        models.append({
            "id": model_id,
            "classification": group["classification"],
            "name": definition["name"],
            "purpose": definition["purpose"],
            "relations": definition.get("relations"),
            "qualification": definition.get("qualification"),
            "carrierCandidates": definition.get("carrierCandidates", []),
            "selectionBoundary": definition.get("selectionBoundary"),
            "families": families,
        })

    unplaced = set(profiles_tsv) - seen
    if unplaced:
        raise SystemExit(f"profiles.tsv rows without taxonomy placement: {sorted(unplaced)[:5]}")
    return {
        "schemaVersion": taxonomy["schemaVersion"],
        "status": taxonomy["status"],
        "policy": taxonomy["policy"],
        "models": models,
    }


def build_engines() -> dict:
    scope = yaml.safe_load((X06 / "active-engine-scope.yaml").read_text(encoding="utf-8"))
    amendments: dict[str, str] = {}
    for overlay in OVERLAYS:
        extra = yaml.safe_load((overlay / "engines.yaml").read_text(encoding="utf-8"))
        if {e["id"] for e in extra["engines"]} & {e["id"] for e in scope["engines"]}:
            raise SystemExit(f"{overlay}: overlays add engines, they do not change X06 ones")
        scope["engines"] = scope["engines"] + extra["engines"]
        scope["asOf"] = extra.get("asOf", scope["asOf"])
        for engine_id, fields in extra.get("updates", {}).items():
            next(e for e in scope["engines"] if e["id"] == engine_id).update(fields)
        amendments.update(extra.get("exclusionAmendments", {}))
    excluded = plain(scope.get("excluded", []))
    for exclusion in excluded:
        exclusion["reason"] = amendments.pop(exclusion["id"], exclusion["reason"])
    if amendments:
        raise SystemExit(f"amendments for unknown exclusions: {sorted(amendments)}")
    engines = []
    for engine in scope["engines"]:
        engines.append({
            "id": engine["id"],
            "name": engine["name"],
            "package": engine.get("package"),
            "repository": engine.get("repository"),
            "lane": engine["lane"],
            "lifecycle": engine["lifecycle"],
            "technicalDispatch": engine.get("technicalDispatch"),
            "input": engine.get("input"),
            "realization": engine.get("realization"),
            "scope": engine.get("scope"),
            "holds": engine.get("holds"),
        })
    return {
        "schemaVersion": scope["schemaVersion"],
        "status": scope["status"],
        "asOf": plain(scope["asOf"]),
        "engines": engines,
        "excluded": excluded,
    }


def build_specimens(taxonomy: dict) -> dict:
    bare: dict[str, list[str]] = {}
    for model in taxonomy["models"]:
        for family in model["families"]:
            for profile in family["profiles"]:
                bare.setdefault(profile["id"], []).append(f"{model['id']}/{family['id']}/{profile['id']}")
    bindings = {row["specimen_id"]: row for row in tsv(BINDINGS)}

    specimens = []
    for path in sorted(SPECIMENS.rglob("*.yaml")):
        record = plain(yaml.safe_load(path.read_text(encoding="utf-8")))
        binding = bindings.get(record["id"])
        if binding is None:
            raise SystemExit(f"{path}: no R3A.1 binding")
        candidates = bare.get(record["id"], [])
        if len(candidates) > 1:
            candidates = [c for c in candidates if c.startswith(binding["primary_model"] + "/")]
        if len(candidates) != 1:
            raise SystemExit(f"{path}: cannot resolve profile selector from {candidates}")
        record["selector"] = candidates[0]
        record["binding"] = {
            "primaryModel": binding["primary_model"],
            "domainPolicy": binding["domain_policy"],
            "normalizedWire": binding["normalized_wire"],
            "requiredRoles": [r for r in binding["normalized_required_roles"].split("+") if r],
            "reason": binding["binding_reason"],
            "status": binding["status"],
        }
        record["sourcePath"] = path.relative_to(ROOT).as_posix()
        specimens.append(record)
    known = {record["id"]: record for record in specimens}
    for overlay in OVERLAYS:
        for path in sorted((overlay / "contracts").glob("*.yaml")):
            contract = plain(yaml.safe_load(path.read_text(encoding="utf-8")))
            record = known.get(contract.pop("id"))
            if record is None or not contract or not contract.keys() <= CONTRACT_PARTS:
                raise SystemExit(f"{path}: needs the id of a specimen and some of {sorted(CONTRACT_PARTS)}")
            record.update(contract)
            record["sourcePath"] = path.relative_to(ROOT).as_posix()
        for path in sorted((overlay / "specimens").glob("*.yaml")):
            record = plain(yaml.safe_load(path.read_text(encoding="utf-8")))
            # A profile id with two placements needs a selector and a specimen id of its own.
            selector = record.pop("selector", None)
            candidates = [c for c in bare.get((selector or record["id"]).split("/")[-1], []) if selector in (None, c)]
            if len(candidates) != 1 or "binding" not in record:
                raise SystemExit(f"{path}: needs one profile placement and its own binding, got {candidates}")
            if any(s["id"] == record["id"] for s in specimens):
                raise SystemExit(f"{path}: duplicate specimen {record['id']}")
            record["selector"] = candidates[0]
            record["sourcePath"] = path.relative_to(ROOT).as_posix()
            specimens.append(record)
    add_input_roles(specimens)
    return {"source": "catalog/specimens", "specimens": specimens}


def selectors(taxonomy: dict) -> list[str]:
    return [f"{model['id']}/{family['id']}/{profile['id']}" for model in taxonomy["models"]
            for family in model["families"] for profile in family["profiles"]]


def build_examples(known: set[str]) -> list[dict]:
    """catalog/examples/example-types.tsv against the gallery's own files:
    every example names its type or says why it has none."""
    listed = {}
    for folder in GALLERY_ENGINES:
        for index in ("catalog.json", "sections.json"):
            if (GALLERY / folder / index).exists():
                catalog = json.loads((GALLERY / folder / index).read_text(encoding="utf-8"))
                for group in catalog.get("types") or catalog.get("sections") or []:
                    for example in group["examples"]:
                        listed[(folder, example["file"])] = example
    rows = []
    for row in tsv(EXAMPLE_TYPES):
        key = (row["engine"], row["example"])
        if listed.pop(key, None) is None:
            raise SystemExit(f"example-types.tsv: {'/'.join(key)} isn't in the gallery, or appears twice")
        if row["type"] and row["type"] not in known or bool(row["type"]) == bool(row["note"]):
            raise SystemExit(f"example-types.tsv: {'/'.join(key)}: give a known type or a note")
        entry = {"engine": GALLERY_ENGINES[row["engine"]][0], "path": "/".join(key)}
        entry.update({"type": row["type"]} if row["type"] else {"note": row["note"]})
        rows.append(entry)
    if listed:
        raise SystemExit(f"example-types.tsv: without a type: {sorted('/'.join(k) for k in listed)[:10]}")
    return rows


def build_realizations(taxonomy: dict, specimens: dict, engines: dict) -> dict:
    """What draws each type today, from the recipes, the gallery's examples,
    the engines that take a contract as it is and those without a release."""
    order = selectors(taxonomy)
    known = set(order)
    examples = build_examples(known)
    routes: dict[tuple[str, str], dict] = {}
    selector_of = {s["id"]: s["selector"] for s in specimens["specimens"]}
    for path in sorted(RECIPES.glob("*.liquid")):
        specimen, engine = path.stem.rsplit(".", 1)
        routes[(selector_of[specimen], engine)] = {"route": "recipe", "examples": 0}
    kinds = dict(GALLERY_ENGINES.values())
    for example in examples:
        if "type" in example:
            key = (example["type"], example["engine"])
            entry = routes.setdefault(key, {"route": kinds[example["engine"]], "examples": 0})
            entry["examples"] += 1
    contracts = set(selector_of.values())
    for row in tsv(ADAPTERS):
        key = (row["type"], row["engine"])
        if row["type"] not in contracts or routes.get(key, {}).get("route") == "recipe":
            raise SystemExit(f"adapters.tsv: {row['type']} {row['engine']}")
        routes[key] = {"examples": 0, **routes.get(key, {}), "route": "recipe"}
    for row in tsv(UNRELEASED):
        if row["type"] not in known or (row["type"], row["engine"]) in routes:
            raise SystemExit(f"unreleased.tsv: {row['type']} {row['engine']}")
        routes[(row["type"], row["engine"])] = {"route": "unreleased", "examples": 0}
    engine_order = [engine["id"] for engine in engines["engines"]]
    entries = [{"type": key[0], "engine": key[1], **value} for key, value in routes.items()]
    entries.sort(key=lambda e: (order.index(e["type"]), engine_order.index(e["engine"])))
    return {"examples": examples, "realizations": entries}


def coverage_page(taxonomy: dict, specimens: dict, engines: dict, realized: dict) -> str:
    """docs/type-coverage.md: the same facts for people."""
    contracts = {s["selector"] for s in specimens["specimens"]}
    names = {e["id"]: e["name"] for e in engines["engines"]}
    by_type: dict[str, dict[str, list]] = {}
    for entry in realized["realizations"]:
        by_type.setdefault(entry["type"], {}).setdefault(entry["route"], []).append(entry)
    lines = ["# What draws each diagram type", "",
             "Generated by `tools/build_swift_resources.py`; do not edit. CI fails when it is stale.", "",
             "- **Contract**: the catalogue defines the data, context and parameters, so a diagram document can hold it.",
             "- **Recipe**: the same document becomes the engine's source.",
             "- **Native**: the engine draws the type from its own typed input.",
             "- **Example**: the gallery has hand-written source for the engine, with the number of examples.",
             "- **Unreleased**: drawn by a package without a release, which this package doesn't link.", "",
             "| Model | Types | Contract | Recipe | Native | Example | Unreleased | Nothing yet |", "| --- " * 8 + "|"]
    totals = [0] * 7
    body = []
    for model in taxonomy["models"]:
        if model["classification"] != "semantic-model":
            continue
        types = [f"{model['id']}/{f['id']}/{p['id']}" for f in model["families"] for p in f["profiles"]]
        counts = [len(types), sum(t in contracts for t in types)]
        counts += [sum(route in by_type.get(t, {}) for t in types) for route in ("recipe", "native", "example", "unreleased")]
        counts.append(sum(t not in by_type for t in types))
        totals = [a + b for a, b in zip(totals, counts)]
        lines.append(f"| {model['name']} | " + " | ".join(map(str, counts)) + " |")
        body += ["", f"## {model['name']}", "", "| Type | Contract | Recipe | Native | Example | Unreleased |", "| --- " * 6 + "|"]
        for family in model["families"]:
            for profile in family["profiles"]:
                selector = f"{model['id']}/{family['id']}/{profile['id']}"
                cells = []
                for route in ("recipe", "native", "example", "unreleased"):
                    found = by_type.get(selector, {}).get(route, [])
                    cells.append(", ".join(names[e["engine"]] + (f" ({e['examples']})" if route == "example" else "") for e in found))
                body.append(f"| {profile['name']}<br>`{selector}` | {'yes' if selector in contracts else ''} | " + " | ".join(cells) + " |")
    lines.append("| **All** | " + " | ".join(f"**{n}**" for n in totals) + " |")
    return "\n".join(lines + body) + "\n"


def schema_members(schema: dict) -> tuple[dict[str, dict], set[str]]:
    """The members of a schema's records (or of its one object) and the names
    every record must have. Several record shapes are read as their union."""
    record = schema.get("items", schema)
    shapes = record.get("oneOf") or record.get("anyOf") or [record]
    fields: dict[str, dict] = {}
    for shape in shapes:
        for name, field in shape.get("properties", {}).items():
            fields.setdefault(name, field)
    required = set.intersection(*(set(shape.get("required", [])) for shape in shapes))
    return fields, required


def add_input_roles(specimens: list[dict]) -> None:
    """Join catalog/input-roles into the specimens, completely or not at all."""
    roles: dict[str, dict[str, dict]] = {}
    for row in tsv(INPUT_ROLES / "roles.tsv"):
        if row["role"] in roles.setdefault(row["specimen"], {}):
            raise SystemExit(f"roles.tsv: {row['specimen']}.{row['role']} appears twice")
        if row["kind"] not in KINDS or (row["scale"] and row["scale"] not in SCALES):
            raise SystemExit(f"roles.tsv: {row['specimen']}.{row['role']}: {row['kind']}/{row['scale']}")
        roles[row["specimen"]][row["role"]] = row
    sections: dict[str, dict] = {}
    for row in tsv(INPUT_ROLES / "parameters.tsv"):
        if row["section"] not in SECTIONS or row["parameter"] in sections:
            raise SystemExit(f"parameters.tsv: {row['parameter']}")
        sections[row["parameter"]] = row
    judgements: dict[str, list[str]] = {}
    for row in tsv(INPUT_ROLES / "judgements.tsv"):
        listed = judgements.setdefault(row["specimen"], [])
        if not row["statement"] or row["statement"] in listed:
            raise SystemExit(f"judgements.tsv: {row['specimen']}: empty or repeated statement")
        listed.append(row["statement"])
    used: set[str] = set()
    for record in specimens:
        name = record["id"]
        if name in judgements:
            record["input"]["judgements"] = judgements.pop(name)
        fields, required = schema_members(record["input"]["dataSchema"])
        rows = roles.pop(name, {})
        if set(rows) != set(fields):
            raise SystemExit(f"roles.tsv: {name}: fields differ: {sorted(set(rows) ^ set(fields))}")
        context = (record["input"].get("contextSchema") or {}).get("properties", {})
        entries = []
        for field, row in sorted(rows.items()):
            for column in ("unit", "order"):
                if row[column] and row[column] not in context:
                    raise SystemExit(f"roles.tsv: {name}.{field}: no context member {row[column]}")
            if row["order"] and context[row["order"]].get("type") != "array":
                raise SystemExit(f"roles.tsv: {name}.{field}: {row['order']} is not a list")
            entry = {"name": field, "kind": row["kind"], "required": field in required}
            for column in ("scale", "unit", "order"):
                if row[column]:
                    entry[column] = row[column]
            entries.append(entry)
        record["input"]["roles"] = entries
        # The binding of X04 describes the rows that a rewritten contract replaced.
        if "/contracts/" in record["sourcePath"]:
            record["binding"]["requiredRoles"] = sorted(e["name"] for e in entries if e["required"])
        presentation: dict[str, str] = {}
        options = []
        for parameter in sorted(schema_members(record["parameters"]["schema"])[0]):
            if parameter not in sections:
                raise SystemExit(f"parameters.tsv: {name}.{parameter} is missing")
            used.add(parameter)
            section = sections[parameter]
            if section["section"] == "projection":
                options.append(parameter)
            elif section["name"] in presentation:
                raise SystemExit(f"parameters.tsv: {name}: two parameters named {section['name']}")
            else:
                presentation[section["name"]] = parameter
        record["parameters"]["options"] = options
        record["parameters"]["presentation"] = presentation
    if roles:
        raise SystemExit(f"roles.tsv: unknown specimens {sorted(roles)}")
    if judgements:
        raise SystemExit(f"judgements.tsv: unknown specimens {sorted(judgements)}")
    if set(sections) - used:
        raise SystemExit(f"parameters.tsv: unused {sorted(set(sections) - used)}")


def dump(value) -> str:
    return json.dumps(value, ensure_ascii=False, indent=1, sort_keys=True) + "\n"


def outputs() -> dict[Path, str]:
    taxonomy, engines = build_taxonomy(), build_engines()
    specimens = build_specimens(taxonomy)
    realized = build_realizations(taxonomy, specimens, engines)
    return {
        OUT / "taxonomy.json": dump(taxonomy),
        OUT / "engines.json": dump(engines),
        OUT / "specimens.json": dump(specimens),
        OUT / "realizations.json": dump(realized),
        COVERAGE: coverage_page(taxonomy, specimens, engines, realized),
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true", help="fail if resources are stale")
    args = parser.parse_args()
    stale = []
    for target, text in outputs().items():
        if args.check:
            if not target.exists() or target.read_text(encoding="utf-8") != text:
                stale.append(target.name)
        else:
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text(text, encoding="utf-8")
    if stale:
        print("stale Swift resources: " + ", ".join(stale), file=sys.stderr)
        print("run: python3 tools/build_swift_resources.py", file=sys.stderr)
        return 1
    print("ok" if args.check else f"wrote {OUT.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
