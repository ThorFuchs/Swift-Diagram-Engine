"""X05 additive classification overlay check, not source fetch or runtime admission."""
import csv, json
from pathlib import Path
import yaml

root = Path(__file__).resolve().parents[1]
a, b = [root / "catalog" / d for d in ("unified-x04", "unified-x05")]
def tsv(p):
    with p.open(encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f, delimiter="\t"))
def y(p): return yaml.safe_load(p.read_text())
def j(p): return json.loads(p.read_text())
def key(r): return r["model"], r["family"], r["profile"]
def unique(rows,k):
    d = {k(r):r for r in rows}
    assert len(d)==len(rows)
    return d
p0,p1 = [unique(tsv(x / "profiles.tsv"), key) for x in (a,b)]
assert all(k in p1 and all(p1[k][c]==v for c,v in r.items()) for k,r in p0.items())
new = set(p1)-set(p0)
assert len(new)==20 and all(p1[k]["artifact_count"]=="0" and not p1[k]["engines"] for k in new)
g0,g1 = [unique(y(x/"taxonomy.yaml")["groups"],lambda r:r["model"]) for x in (a,b)]
assert all(g1[k]["definition"]==r["definition"] and g1[k]["classification"]==r["classification"] for k,r in g0.items())
for k in g0:
    old,new_f = [unique(g[k]["families"],lambda r:r["id"]) for g in (g0,g1)]
    for fid,r in old.items():
        assert fid in new_f and all(new_f[fid][c]==v for c,v in r.items() if c!="profiles")
        assert set(r["profiles"])<=set(new_f[fid]["profiles"])
declared = [(m,f["id"],p) for m,g in g1.items() for f in g["families"] for p in f["profiles"]]
assert len(declared)==len(set(declared)) and set(declared)==set(p1)
semantic = {m for m,g in g1.items() if g["classification"]=="semantic-model"}
recipes=unique(tsv(b/"cartography-recipes.tsv"),lambda r:r["recipe_id"])
decls=unique(tsv(b/"cartography-declarations.tsv"),lambda r:r["declaration_id"])
colors=unique(tsv(b/"color-profiles.tsv"),lambda r:r["profile"])
assert set(recipes)=={f"S{i:02}" for i in range(1,28)}
assert len(decls)==15 and len(colors)==10
for table,field in [(recipes,"cartography_recipe_refs"),(decls,"cartography_declaration_refs")]:
    seen=[]
    for k,r in p1.items():
        for id in filter(None,r[field].split(",")):
            assert k==("geography","map",table[id]["profile"])
            seen.append(id)
    assert len(seen)==len(set(seen)) and set(seen)==set(table)
for id,r in colors.items():
    p=p1["color-design",r["family"],id]
    assert p["color_design_refs"]==r["Rhoe_prior"] and p["candidate_engines"]=="color-graphics"
summary=j(b/"summary.json")
assert (len(semantic),len([k for k in p1 if k[0] in semantic]),len({k[1] for k in p1 if k[0] in semantic}),len(p1))==(summary["semantic_models"],summary["semantic_profiles"],summary["semantic_unique_families"],summary["all_profile_placements"])
assert len({k[:2] for k in p1 if k[0] in semantic})==summary["semantic_family_placements"]
assert summary["base_source_specimens"]==sum(int(r["artifact_count"]) for r in p1.values())==730
assert summary["new_rendered_artifacts"]==0 and summary["cartography_recipe_definitions"]==len(recipes) and summary["cartography_declarations"]==len(decls)
pin=j(b/"source-lock.json")["cartography"]
blobs={f["path"]:f["blob"] for f in pin["files"]}
for r in list(recipes.values())+list(decls.values()):
    assert r["commit"]==pin["commit"] and r["source_blob_sha"]==blobs[r["source_path"]]
assert all(not r["preset_id"] or r["preset_id"] in recipes for r in decls.values())
sample=j(b/"color-example.json")
swatches=unique(sample["swatches"],lambda r:r["id"])
roles=unique(sample["roleSchema"]["roles"],lambda r:r["id"])
themes=unique(sample["themes"],lambda r:r["id"])
assert all(set(t["bindings"])==set(roles) and set(t["bindings"].values())<=set(swatches) for t in themes.values())
assert set(sample["request"]["themeIDs"])<=set(themes)
scope=unique(y(b/"active-engine-scope.yaml")["engines"],lambda r:r["id"])
assert scope["cartography"]["lifecycle"]=="architecture-candidate" and scope["color-graphics"]["repository"] is None
print(json.dumps({"status":"PASS_METADATA_ONLY","models":len(semantic),"profiles":summary["semantic_profiles"],"base_records":730,"cartography_recipes":len(recipes),"declarations":len(decls),"color_profiles":len(colors),"new_rendered_artifacts":0},indent=2))
