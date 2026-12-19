#!/usr/bin/env python3
"""X06 design-catalogue metadata qualification, not render or runtime admission."""
import csv, json
from pathlib import Path
from collections import Counter
import yaml
ROOT=Path(__file__).resolve().parents[1]
def table(path):
    with path.open() as f:return list(csv.DictReader(f,delimiter="\t"))
def check(base,prev):
    t=yaml.safe_load((base/"taxonomy.yaml").read_text())
    scope=yaml.safe_load((base/"active-engine-scope.yaml").read_text())
    s=json.loads((base/"summary.json").read_text())
    lock=json.loads((base/"source-lock.json").read_text())
    p=table(base/"profiles.tsv"); f=table(base/"families.tsv"); m=table(base/"models.tsv")
    refs=table(base/"supplemental-specimens.tsv"); old=table(prev)
    ix={r["qualified_profile_id"]:r for r in p}
    def key(r):return "/".join(r[k] for k in ("model","family","profile"))
    expected={f'{g["model"]}/{a["id"]}/{b}' for g in t["groups"] for a in g["families"] for b in a["profiles"]}
    fc={g["model"]+"/"+a["id"]:len(a["profiles"]) for g in t["groups"] for a in g["families"]}
    assert len(p)==len(ix)==len(expected)==307 and set(ix)==expected
    assert all(r["qualified_profile_id"]==key(r) for r in p)
    assert len(f)==len(fc) and {r["qualified_family_id"]:int(r["profile_count"]) for r in f}==fc
    assert {r["model"]:int(r["profile_count"]) for r in m}==dict(Counter(r["model"] for r in p))
    assert len(old)==300 and all(all(ix[key(r)][k]==v for k,v in r.items()) for r in old)
    added=set(ix)-{key(r) for r in old}
    assert {ix[k]["profile"] for k in added}=={"image-palette","color-proportion-strip","color-hue-spectrum","color-contrast-matrix","color-vision-preview","astronomy.annual-track-matrix","astronomy.month-event-agenda"}
    sem=[r for r in p if r["classification"]=="semantic-model"]
    sf=[r for r in f if r["classification"]=="semantic-model"]
    assert len(sem)==s["semantic_profile_placements"]==294
    assert len(sf)==s["semantic_family_placements"]==130
    assert len({r["family"] for r in sf})==s["semantic_family_ids"]==122
    assert len({r["profile"] for r in sem})==s["unique_bare_semantic_profile_ids"]==292
    assert len({r["model"] for r in sem})==s["semantic_models"]==12
    assert Counter(r["model"] for r in sem)==s["profile_counts_by_model"]
    assert len(p)-len(sem)==s["auxiliary_profile_placements"]==13
    assert sum(int(r["historical_evidence_count"]) for r in p)==730==s["historical_source_fixture_records"]
    assert s["historical_concrete_source_artifacts"]+s["historical_source_defined_native_cases"]==730
    assert all(r["historical_evidence_count"]==r["artifact_count"] for r in p)
    assert all(r["status"]=="candidate-not-admitted" and r["runtime_admission"]=="not-established-by-X06" for r in sem)
    assert all(r["purpose"] and r["contract"] for r in p)
    assert Counter(r["contract_maturity"] for r in sem)==s["semantic_contract_maturity"]=={"documented-reference-not-admitted":201,"unqualified-source-candidate":93}
    assert all(r["model_relation"] and r["family_contextual_intent"] and r["family_qualification"] for r in sem)
    assert len(refs)==200==len({(r["engine"],r["wave"],r["specimen_id"]) for r in refs})
    assert all(r["qualified_profile_id"] in ix and "not-" in r["state"] for r in refs)
    assert Counter(r["wave"] for r in refs)=={"CG-R1":45,"TG07":91,"TG08":50,"Astro-R2":14}==s["supplemental_case_census_by_wave"]
    assert Counter(r["variant"] for r in refs if r["wave"]=="CG-R1")=={"simple":15,"advanced":15,"showcase":15}
    rc=Counter(r["qualified_profile_id"] for r in refs)
    assert all(int(r["supplemental_declaration_or_case_count"])==rc[k] for k,r in ix.items())
    assert all(rc[k]==3 for k,r in ix.items() if r["model"]=="color-design")
    engines={e["id"] for e in scope["engines"]}
    assert len(engines)==s["active_engines"]==10
    assert all(set((r["engines"]+","+r["candidate_engines"]).split(","))-{""}<=engines for r in sem)
    assert all(r["decision_status"]=="accounting-only-not-an-engine" for r in p if r not in sem)
    assert "icons-flags-fonts" in {e["id"] for e in scope["excluded"]}
    assert len(lock["engineSourceHeadReconciliation"])==6 and len(lock["temporalParallelSnapshot"]["commit"])==40
    assert s["new_rendered_artifacts_verified_by_X06"]==0
    return {"status":"PASS_X06_DESIGN_CATALOGUE_METADATA_ONLY","semantic_models":12,"semantic_family_placements":130,"semantic_profiles":294,"historical_records_preserved":730,"supplemental_source_refs":200,"runtime_admission":False,"render_replay":False}
if __name__=="__main__":
    print(json.dumps(check(ROOT/"catalog/unified-x06",ROOT/"catalog/unified-x05/profiles.tsv"),indent=2))
