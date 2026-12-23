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
# columns), engines.yaml (engine entries and exclusion amendments) and
# specimens/*.yaml (specimens that carry their own `binding`).
OVERLAYS = [ROOT / "catalog/typography-w1"]
# What the data fields and parameters of every specimen mean (README there).
INPUT_ROLES = ROOT / "catalog/input-roles"
KINDS = {"dimension", "measure", "geometry", "layout", "asset"}
SCALES = {"nominal", "ordinal", "quantitative", "temporal"}
SECTIONS = {"projection", "presentation"}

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


def build_taxonomy() -> dict:
    taxonomy = yaml.safe_load((X06 / "taxonomy.yaml").read_text(encoding="utf-8"))
    families_tsv = {row["qualified_family_id"]: row for row in tsv(X06 / "families.tsv")}
    profiles_tsv = {row["qualified_profile_id"]: row for row in tsv(X06 / "profiles.tsv")}
    for overlay in OVERLAYS:
        groups = yaml.safe_load((overlay / "taxonomy.yaml").read_text(encoding="utf-8"))["groups"]
        known = {group["model"] for group in taxonomy["groups"]}
        if any(group["model"] in known for group in groups):
            raise SystemExit(f"{overlay}: overlays add models, they do not change X06 ones")
        taxonomy["groups"] += groups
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
    for overlay in OVERLAYS:
        for path in sorted((overlay / "specimens").glob("*.yaml")):
            record = plain(yaml.safe_load(path.read_text(encoding="utf-8")))
            candidates = bare.get(record["id"], [])
            if len(candidates) != 1 or "binding" not in record:
                raise SystemExit(f"{path}: needs one profile placement and its own binding, got {candidates}")
            if any(s["id"] == record["id"] for s in specimens):
                raise SystemExit(f"{path}: duplicate specimen {record['id']}")
            record["selector"] = candidates[0]
            record["sourcePath"] = path.relative_to(ROOT).as_posix()
            specimens.append(record)
    add_input_roles(specimens)
    return {"source": "catalog/specimens", "specimens": specimens}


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
    used: set[str] = set()
    for record in specimens:
        name = record["id"]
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
    if set(sections) - used:
        raise SystemExit(f"parameters.tsv: unused {sorted(set(sections) - used)}")


def dump(value) -> str:
    return json.dumps(value, ensure_ascii=False, indent=1, sort_keys=True) + "\n"


def outputs() -> dict[str, str]:
    taxonomy = build_taxonomy()
    files = {
        "taxonomy.json": dump(taxonomy),
        "engines.json": dump(build_engines()),
        "specimens.json": dump(build_specimens(taxonomy)),
    }
    return files


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true", help="fail if resources are stale")
    args = parser.parse_args()
    stale = []
    for name, text in outputs().items():
        target = OUT / name
        if args.check:
            if not target.exists() or target.read_text(encoding="utf-8") != text:
                stale.append(name)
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
