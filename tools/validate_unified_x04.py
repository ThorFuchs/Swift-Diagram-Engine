"""X04 independent catalog reconciliation; not runtime or schema admission."""
import csv
import hashlib
import json
from pathlib import Path
from collections import Counter, defaultdict
import yaml

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "catalog/unified-x04"
def read_tsv(p):
    with p.open() as f:
        return list(csv.DictReader(f, delimiter="\t"))
def y(p): return yaml.safe_load(p.read_text())
def j(p): return json.loads(p.read_text())
def blob(p):
    d = p.read_bytes()
    return hashlib.sha1(b"blob " + str(len(d)).encode() + b"\0" + d).hexdigest()
def keys(row): return tuple(row[k] for k in ("model", "family", "profile"))
def unique_dict(rows, key):
    result = {key(r): r for r in rows}
    assert len(result) == len(rows), "nonunique keys"
    return result

scope = y(OUT / "active-engine-scope.yaml")
engines = unique_dict(scope["engines"], lambda r: r["id"])
assert set(engines) == {"plot", "vega-lite", "echarts", "antv-g2", "mermaid", "plantuml", "graphviz", "temporal-graphics", "cartography"}
assert {e["id"] for e in scope["excluded"]} == {"katex", "penrose", "story-board"}
assert engines["cartography"]["lifecycle"] == "planned"
assert len(read_tsv(ROOT / "catalog/external/diagram-gallery/katex.tsv")) == 57

rows = [r for file in sorted(OUT.glob("specimens-*.tsv")) for r in read_tsv(file)]
specimens = unique_dict(rows, lambda r:r["specimen_id"])
profiles = unique_dict(read_tsv(OUT / "profiles.tsv"), keys)
assert {r["engine"] for r in rows} == set(engines) - {"cartography"}
assert all(r["specimen_id"].startswith(r["engine"]+":") and len(r["source_blob_sha"]) == 40 and r["classification_basis"] for r in rows)
assert all(r["evidence_status"] in {"authored-schema-draft", "source-pinned-conceptual-only", "static-design-reference-not-qualified", "committed-native-reference-not-requalified", "defined-fixture-not-run-here"} for r in rows)
groups = unique_dict(y(OUT/"taxonomy.yaml")["groups"], lambda r:r["model"])
base_models = unique_dict(y(ROOT/"catalog/ontology/semantic-models-r3a1.yaml")["models"], lambda r:r["id"])
for m, d in base_models.items():
    assert groups[m]["definition"] == d and groups[m]["classification"] == "semantic-model"
semantic = {k for k,v in groups.items() if v["classification"] == "semantic-model"}
assert semantic == set(base_models)|{"civil-temporal-structure"}
assert set(groups)-semantic == {"cross-model-composition", "presentation-technique", "outside-scope"}
index = set()
for m,g in groups.items():
    assert g["definition"]["purpose"]
    for f in unique_dict(g["families"],lambda r:r["id"]).values():
        assert f["purpose"] and f["qualification"]
        for p in f["profiles"]:
            k = (m,f["id"],p)
            assert k not in index
            index.add(k)
assert index == set(profiles) == {keys(r) for r in rows}
by_profile = defaultdict(list)
for r in rows: by_profile[keys(r)].append(r)
for k,p in profiles.items():
    assert p["purpose"] and p["contract"]
    assert int(p["artifact_count"]) == len(by_profile[k])
    assert p["engines"] == ",".join(sorted({r["engine"] for r in by_profile[k]}))

# Plot source bijection, bytes, original semantic bindings and existing family placements.
b = unique_dict(read_tsv(ROOT/"catalog/ontology/specimen-bindings-r3a1.tsv"),lambda r:r["specimen_id"])
assert len(b) == 143
assert {r["specimen_id"].split(":",1)[1] for r in rows if r["engine"]=="plot"} == set(b)
for p,v in b.items():
    r=specimens["plot:"+p]
    assert keys(r)==(v["primary_model"],v["legacy_family"],p)
    assert r["source_path"]==v["legacy_path"] and r["source_blob_sha"]==blob(ROOT/v["legacy_path"])
    assert profiles[keys(r)]["contract"] == v["legacy_path"]

# Each package catalog inventory was retrieved at a pinned main tree, and its
# exact source path and Git blob were reconciled against the already pinned X01.
lock=j(OUT/"source-lock.json")
assert lock["galleryCommit"] == j(ROOT/"catalog/external/diagram-gallery/source-lock.json")["gallery"]["sourceCommit"]
locks=unique_dict(lock["engines"],lambda r:r["engine"])
summary=j(OUT/"summary.json")
overrides={(r["engine"],r["source"]):r for r in summary["source_overrides"]}
used=set()
for e,slug in {"antv-g2":"antv","echarts":"echarts","graphviz":"graphviz","mermaid":"mermaid","plantuml":"plantuml","vega-lite":"vegalite"}.items():
    pin=locks[e]
    assert pin["prefix"]=="Examples/Catalog/" and len(pin["commit"])==len(pin["tree"])==40
    original=unique_dict(read_tsv(ROOT/pin["galleryLedger"]),lambda r:r["example"])
    actual={r["specimen_id"].split(":",1)[1]:r for r in rows if r["engine"]==e}
    assert set(actual)==set(original) and len(actual)==pin["exampleCount"]
    assert len(pin["metadata"])==2 and all(x["path"].startswith(pin["prefix"]) for x in pin["metadata"])
    for name,x in original.items():
        r=actual[name]
        assert r["source_path"]==pin["prefix"]+name and r["source_blob_sha"]==x["source_blob_sha"]
        assert (r["prior_model"],r["prior_profile"],r["plot_neighbor"])==(x["primary_model"],x["profile_candidate"],x["plot_neighbor"])
        o=overrides.get((slug,name))
        if o:
            assert keys(r)==keys(o) and o["reason"]
            used.add((slug,name))
        else:
            assert r["model"]==x["primary_model"] and r["profile"]==x["profile_candidate"]
            if x["plot_neighbor"]:
                assert keys(r)==keys(specimens["plot:"+x["plot_neighbor"]])
assert used==set(overrides)

# All 31 temporal profiles, 40 Atlas scenes, later native evidence, and TG06
# generated case definitions. Never mistake a generator blob for a rendered SVG.
atlas=unique_dict(lock["temporalAtlas"],lambda e:e["id"])
tp=unique_dict(lock["temporalProfiles"],lambda e:e["id"])
native=lock["temporalNative"]
refs=unique_dict(native["nativeReferences"],lambda e:"tg05/"+e["id"])
fixtures=unique_dict(native["definedFixtures"],lambda e:"tg06/"+e["id"])
assert (len(atlas),len(tp),len(refs),len(fixtures))==(40,31,40,63)
assert {e["profile"] for e in atlas.values()}==set(tp)
assert native["atlasAndR2Parity"] is True
assert {e["profile"] for e in refs.values()}=={"calendar.month-grid","calendar.month-folio"}
assert {e["profile"] for e in fixtures.values()}=={"calendar.multi-month","calendar.quarter","calendar.half-year","calendar.year"}
assert len({(e["profile"],e["mode"],e["theme"]) for e in fixtures.values() if not e["id"].startswith("edge-")})==60
assert {e["id"] for e in fixtures.values() if e["id"].startswith("edge-")}=={"edge-sunday-first","edge-two-months","edge-five-months"}
assert native["derivedPdf"]["sameSpecimen"] in refs
actual={r["specimen_id"].split(":",1)[1]:r for r in rows if r["engine"]=="temporal-graphics"}
assert set(actual)==set(atlas)|set(refs)|set(fixtures)
for source,kind in [(atlas,"design-atlas"),(refs,"native-reference"),(fixtures,"native-fixture-definition")]:
    for k,e in source.items():
        r=actual[k]
        pin=native["definedFixtureSource"] if k in fixtures else e
        assert r["profile"]==e["profile"] and e["mode"] in tp[e["profile"]]["modes"]
        assert r["model"]=="civil-temporal-structure" and r["source_kind"]==kind
        assert (r["source_path"],r["source_blob_sha"])==(pin["path"],pin["blob"])
assert len({keys(r) for r in actual.values()})==31

# Bounded X02 links do not promote source examples or invent actual SWOT/BCG.
roles=y(OUT/"role-contract-links.yaml")
for link in roles["links"]:
    assert keys(link) in profiles and (ROOT/link["path"]).is_file() and link["boundary"]
for link in roles["unrepresentedReferenceProfiles"]:
    assert not any(k[2]==link["profile"] for k in index) and (ROOT/link["path"]).is_file()

kind_counts=Counter(r["source_kind"] for r in rows)
model_counts=Counter(r["model"] for r in rows)
engine_counts=Counter(r["engine"] for r in rows)
assert kind_counts=={"local-plot-draft":143,"package-catalog":444,"design-atlas":40,"native-reference":40,"native-fixture-definition":63}
assert summary["total_source_specimens"]==len(rows)==730
assert summary["curated_baseline_specimens"]==627
assert summary["concrete_source_artifacts"]==667 and summary["defined_native_fixture_specimens"]==63
assert summary["source_specimens_per_engine"]==dict(engine_counts)
assert summary["source_specimens_per_model"]==dict(model_counts)
assert summary["profile_placements"]==len(index)
assert summary["semantic_profiles"]==sum(k[0] in semantic for k in index)
assert summary["semantic_models"]==len(semantic)
assert summary["semantic_family_placements"]==len({k[:2] for k in index if k[0] in semantic})
assert summary["semantic_unique_families"]==len({k[1] for k in index if k[0] in semantic})
assert summary["semantic_source_specimens"]==sum(model_counts[m] for m in semantic)
assert summary["auxiliary_source_specimens"]==sum(model_counts[m] for m in set(groups)-semantic)
assert summary["multi_engine_profiles"]==sum(len({r["engine"] for r in v})>1 for v in by_profile.values())
assert summary["shared_plot_neighborhood"]==sum(len({r["engine"] for r in v})>1 and any(r["engine"]=="plot" for r in v) for v in by_profile.values())
receipt = dict(status="PASS_CATALOG_RECONCILIATION_NOT_RUNTIME_ADMISSION", source_kinds=dict(sorted(kind_counts.items())), engine_counts=dict(sorted(engine_counts.items())), semantic_models=len(semantic), semantic_profiles=summary["semantic_profiles"], semantic_families=summary["semantic_unique_families"], semantic_family_placements=summary["semantic_family_placements"], auxiliary_profiles=len(index)-summary["semantic_profiles"], plot_bindings_preserved=143, package_gallery_exact_matches=444, temporal_profile_coverage=31, scoped_typesetting_exclusions=57, explicit_source_overrides=len(used), candidate_role_contract_links=len(roles["links"]), unrepresented_reference_profiles=len(roles["unrepresentedReferenceProfiles"]), native_execution_performed=False, cartography_source_specimens=0)
print(json.dumps(receipt,indent=2))
