#!/usr/bin/env python3
"""Typography W1 overlay check (Swift-Diagram-Engine#10): two typography
specimen profiles added to the frozen X06 catalogue for projection.

Metadata and schema checks only; rendering is tested in Swift
(TypographyGalleryTests). The schemas are the adapter's own, copied
verbatim; when a resolved Swift-Typography-Graphics checkout is present under
.build/checkouts, they are compared with it as well.
"""
import csv, hashlib, json, re
from pathlib import Path
import jsonschema
import yaml

ROOT = Path(__file__).resolve().parents[1]
W = ROOT / "catalog/typography-w1"
X06 = ROOT / "catalog/unified-x06"
EXAMPLES = ROOT / "Apps/DiagramGallery/Sources/DiagramGallery/Resources/Examples/typography"
RECIPES = ROOT / "Sources/DiagramProjection/Resources/Recipes"
CHECKOUT = ROOT / ".build/checkouts/Swift-Typography-Graphics"


def table(path):
    with path.open(encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f, delimiter="\t"))


def header(path):
    return path.open(encoding="utf-8").readline().rstrip("\n").split("\t")


def valid(instance, schema):
    return jsonschema.Draft202012Validator(schema).is_valid(instance)


taxonomy = yaml.safe_load((W / "taxonomy.yaml").read_text())
base = yaml.safe_load((X06 / "taxonomy.yaml").read_text())
engines = yaml.safe_load((W / "engines.yaml").read_text())
scope = yaml.safe_load((X06 / "active-engine-scope.yaml").read_text())
lock = json.loads((W / "source-lock.json").read_text())
profiles, families = table(W / "profiles.tsv"), table(W / "families.tsv")

# Additive: new models, families, profiles and engines only.
assert header(W / "profiles.tsv") == header(X06 / "profiles.tsv")
assert header(W / "families.tsv") == header(X06 / "families.tsv")
assert not {g["model"] for g in taxonomy["groups"]} & {g["model"] for g in base["groups"]}
engine_ids = {e["id"] for e in engines["engines"]}
assert not engine_ids & {e["id"] for e in scope["engines"]}
assert set(engines.get("exclusionAmendments", {})) <= {e["id"] for e in scope["excluded"]}
placed = {f'{g["model"]}/{f["id"]}/{p}' for g in taxonomy["groups"] for f in g["families"] for p in f["profiles"]}
fam = {f'{g["model"]}/{f["id"]}': len(f["profiles"]) for g in taxonomy["groups"] for f in g["families"]}
assert {r["qualified_profile_id"] for r in profiles} == placed and len(profiles) == len(placed)
assert all(r["qualified_profile_id"] == f'{r["model"]}/{r["family"]}/{r["profile"]}' for r in profiles)
assert {r["qualified_family_id"]: int(r["profile_count"]) for r in families} == fam
assert all(set(filter(None, (r["engines"] + "," + r["candidate_engines"]).split(","))) <= engine_ids for r in profiles)
assert all(r["classification"] == "semantic-model" and r["purpose"] and r["contract"] for r in profiles)

# Specimens: one per profile, the adapter's schemas, the gallery's requests
# (the gallery also has typography profiles that this catalogue doesn't cover).
specimens = {p.stem: yaml.safe_load(p.read_text()) for p in sorted((W / "specimens").glob("*.yaml"))}
assert set(specimens) == {r["profile"] for r in profiles}
requests = {str(p.relative_to(EXAMPLES)): json.loads(p.read_text()) for p in sorted(EXAMPLES.rglob("*.typography.json"))}
assert set(specimens) <= {r["profile"] for r in requests.values()}, "the gallery has every catalogue specimen"
pattern = re.compile(r"\{\{(.*?)\}\}", re.S)
for sid, s in specimens.items():
    assert s["id"] == sid and s["binding"]["primaryModel"] in {g["model"] for g in taxonomy["groups"]}
    data_schema, parameter_schema = s["input"]["dataSchema"], s["parameters"]["schema"]
    jsonschema.Draft202012Validator.check_schema(data_schema)
    jsonschema.Draft202012Validator.check_schema(parameter_schema)
    assert "contextSchema" not in s["input"], "typography specimens take no context"
    assert "style" not in json.dumps(parameter_schema), "document style is not a specimen parameter"
    example = s["example"]
    assert valid(example["data"], data_schema) and valid(example["parameters"], parameter_schema)
    own = [r for r in requests.values() if r["profile"] == sid]
    assert len(own) >= 3 and any(r["data"] == example["data"] and r["properties"] == example["parameters"] for r in own)
    for r in own:
        assert set(r) == {"profile", "data", "properties"}
        assert valid(r["data"], data_schema) and valid(r["properties"], parameter_schema)
        bad = json.loads(json.dumps(r["data"]))
        bad["font"]["sha256"] = bad["font"]["sha256"].upper()
        assert not valid(bad, data_schema), "the face hash is lowercase hex"
        missing = {k: v for k, v in r["data"].items() if k not in ("glyph", "scalars")}
        assert not valid(missing, data_schema), "the scalars are required data"
        assert not valid({**r["properties"], "style": {}}, parameter_schema), "no style in the strict request"
    # The recipe writes every value with to_json.
    recipe = (RECIPES / f"{sid}.typography-graphics.liquid").read_text()
    outputs = pattern.findall(recipe)
    assert outputs and all(o.strip().endswith("| to_json") for o in outputs), sid

# Source lock: the copied schemas, compared with the resolved checkout if present.
assert len(lock["commit"]) == 40 and len(lock["schemas"]) == 2 * len(specimens)
compared = False
if (CHECKOUT / "Schemas").is_dir():
    for rel, digest in lock["schemas"].items():
        assert hashlib.sha256((CHECKOUT / rel).read_bytes()).hexdigest() == digest, rel
    for s in specimens.values():
        stem = s["id"].removeprefix("typography.")
        assert json.loads((CHECKOUT / f"Schemas/{stem}.data.schema.json").read_text()) == s["input"]["dataSchema"]
        assert json.loads((CHECKOUT / f"Schemas/{stem}.properties.schema.json").read_text()) == s["parameters"]["schema"]
    compared = True

print(json.dumps({"status": "PASS_TYPOGRAPHY_W1_OVERLAY", "models": len(taxonomy["groups"]), "families": len(families),
                  "profiles": len(profiles), "engines": sorted(engine_ids), "specimens": sorted(specimens),
                  "galleryRequests": len(requests), "schemasComparedWithCheckout": compared,
                  "renderReplay": False}, indent=2))
