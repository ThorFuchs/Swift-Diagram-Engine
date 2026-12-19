#!/usr/bin/env python3
"""Verify catalog structure and fixture schema conformance, not rendering."""
import csv
import json
import shutil
import subprocess
import tempfile
from collections import Counter
from pathlib import Path
import yaml
from jsonschema import Draft202012Validator, FormatChecker, ValidationError

ROOT = Path(__file__).resolve().parents[1]
CAT = ROOT / "catalog"

class UniqueKeyLoader(yaml.SafeLoader):
    pass

def strict_mapping(loader, node, deep=False):
    loader.flatten_mapping(node)
    result = {}
    for key_node, value_node in node.value:
        key = loader.construct_object(key_node, deep=deep)
        if key in result:
            raise ValueError(f"duplicate YAML key: {key!r}")
        result[key] = loader.construct_object(value_node, deep=deep)
    return result

UniqueKeyLoader.add_constructor(
    yaml.resolver.BaseResolver.DEFAULT_MAPPING_TAG, strict_mapping
)

def read_yaml(path):
    return yaml.load(path.read_text(encoding="utf-8"), Loader=UniqueKeyLoader)

def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))

def require(test, message):
    if not test:
        raise ValueError(message)

def schema_validate(schema, instance):
    Draft202012Validator.check_schema(schema)
    Draft202012Validator(schema, format_checker=FormatChecker()).validate(instance)

def expect_rejection(schema, value, label):
    try:
        schema_validate(schema, value)
    except ValidationError:
        return
    raise ValueError(f"negative fixture accepted: {label}")

def main():
    taxonomy = read_yaml(CAT / "taxonomy.yaml")
    catalog_schema = read_json(ROOT / "schema" / "taxonomy-0.1.0.schema.json")
    specimen_schema = read_json(ROOT / "schema" / "specimen-0.1.0.schema.json")
    schema_validate(catalog_schema, taxonomy)
    Draft202012Validator.check_schema(specimen_schema)

    groups = {g["id"]: g for g in taxonomy["groups"]}
    families = {f["id"]: f for f in taxonomy["families"]}
    require(len(groups) == len(taxonomy["groups"]), "duplicate group ID")
    require(len(families) == len(taxonomy["families"]), "duplicate family ID")
    for f in families.values():
        require(f["group"] in groups, f"unknown group on family {f['id']}")
    registry = read_yaml(CAT / "sources" / "registry.yaml")
    require(len({s["id"] for s in registry["sources"]}) == len(registry["sources"]), "duplicate source ID")

    with (CAT / "sources" / "plot-gallery.tsv").open(encoding="utf-8", newline="") as stream:
        gallery = list(csv.DictReader(stream, delimiter="\t"))
    by_id = {e["occurrence_id"]: e for e in gallery}
    require(len(by_id) == len(gallery), "duplicate gallery occurrence ID")
    counts = Counter(e["section"] for e in gallery)
    require(dict(counts) == registry["gallerySectionCounts"], "gallery section counts differ")
    require(sum(counts.values()) == 221, "R0 snapshot must preserve 221 gallery occurrences")
    for index, entry in enumerate(gallery, 1):
        require(entry["occurrence_id"] == f"PG-{index:03}", "gallery IDs must be stable and ordered")
        require(int(entry["ordinal"]) > 0, "gallery ordinal invalid")
        require(entry["candidate_family"] in families or entry["candidate_family"] in {"feature", "specialized"},
                f"unknown family for {entry['occurrence_id']}")
        expected = "https://observablehq.com/@observablehq/plot-gallery#" + entry["section"]
        require(entry["gallery_section_url"] == expected, "gallery link does not match section")
    for section in counts:
        require([int(e["ordinal"]) for e in gallery if e["section"] == section] == list(range(1, counts[section] + 1)),
                f"non-contiguous section ordinals: {section}")

    with (CAT / "sources" / "official-gallery-r1.tsv").open(encoding="utf-8", newline="") as stream:
        review = list(csv.DictReader(stream, delimiter="\t"))
    require(len(review) == len(gallery), "R1 must cover every original occurrence")
    review_by_id = {r["occurrence_id"]: r for r in review}
    require(list(review_by_id) == list(by_id), "R1 IDs must exactly match R0 ordered intake")
    features = read_yaml(CAT / "sources" / "official-gallery-features.yaml")
    feature_ids = {f["id"] for f in features["features"]}
    hold_ids = {f["id"] for f in features["holds"]}
    native_ids = set(features["nativeRouting"])
    mapped = {}
    for entry, r in zip(gallery, review):
        require((r["title"], r["section"]) == (entry["title"], entry["section"]), "R1 title/section changed")
        require(r["notebook_url"].startswith("https://observablehq.com/@"), "R1 target not a notebook URL")
        require(r["status"] == "draft" and bool(r["rationale"]), "R1 missing draft rationale")
        require(r["source_level"] in {"gallery-link-observed", "visible-code-symbols-observed", "same-target-code-observed"}, "invalid source evidence")
        require(bool(r["plot_symbols"]) == (r["source_level"] != "gallery-link-observed"), "R1 symbols/evidence mismatch")
        require((int(r["visible_code_cells"]) > 0) == bool(r["plot_symbols"]), "R1 cell/evidence mismatch")
        d = r["disposition"]
        if d in {"specimen", "existing", "variant"}:
            for sid in r["targets"].split(","):
                mapped.setdefault(sid, set()).add(r["occurrence_id"])
        else:
            require(d in {"feature", "hold", "native"}, "unknown disposition")
            require(r["targets"] in {"feature": feature_ids, "hold": hold_ids, "native": native_ids}[d], "unregistered deferred target")
    require(review_by_id["PG-005"]["notebook_url"] == review_by_id["PG-205"]["notebook_url"],
            "duplicate original target must stay explicit")
    for kind in ("features", "holds"):
        for feature in features[kind]:
            expected = {r["occurrence_id"] for r in review if r["targets"] == feature["id"]}
            require(expected == set(feature["galleryIds"]), f"feature/hold reference mismatch: {feature['id']}")
    seed = {sid for entry in gallery for sid in entry["seed_specimen_refs"].split(",") if sid}
    # R2 adds external provenance without mutating the R0/R1 occurrence ledger.
    r2_schema = read_json(ROOT / "schema" / "specimen-0.2.0.schema.json")
    Draft202012Validator.check_schema(r2_schema)
    with (CAT / "sources" / "extended-discovery-r2.tsv").open(encoding="utf-8", newline="") as stream:
        r2 = list(csv.DictReader(stream, delimiter="\t"))
    r2_by_id = {r["occurrence_id"]:r for r in r2}
    require(len(r2_by_id) == len(r2), "duplicate R2 occurrence ID")
    registry_by_id = {r["id"]:r for r in registry["sources"]}
    caps = read_yaml(CAT / "sources" / "extended-capabilities-r2.yaml")
    cap_ids = {f["id"] for f in caps["features"]}
    deferred_ids = {f["id"] for f in caps["holds"]}
    native2 = set(caps["nativeRouting"])
    from urllib.parse import unquote
    normalize = lambda u: unquote(u).rstrip("/")
    old_urls = {}
    for r in review:
        old_urls.setdefault(normalize(r["notebook_url"]),[]).append(r["occurrence_id"])
    prior_urls = {}
    mapped2 = {}
    docs = read_yaml(CAT / "sources" / "plot-docs-v0.6.19.yaml")
    pages = {d["path"]:d for d in docs["pages"]}
    require(len(pages) == 61, "expected pinned documentation page snapshot")
    page_counts = Counter()
    for r in r2:
        require(r["source_id"] in registry_by_id, "R2 source ID missing from registry")
        require(r["source_url"].startswith("https://") and r["status"] == "draft" and bool(r["rationale"]), "R2 missing source or decision")
        if r["target_url"]:
            require(r["target_url"].startswith("https://"), "R2 target URL invalid")
        expected = ",".join(old_urls.get(normalize(r["target_url"]),[])) if r["target_url"] else ""
        require(r["r1_same_target_occurrences"] == expected, "R1 URL cross-reference mismatch")
        if r["target_url"] and r["record_kind"] != "excerpt":
            key = normalize(r["target_url"])
            require(r["r2_prior_same_target"] == prior_urls.get(key,""), "R2 same-target relationship mismatch")
            prior_urls.setdefault(key,r["occurrence_id"])
        else:
            require(not r["r2_prior_same_target"], "excerpt or unlinked block must preserve own identity")
        if r["evidence_level"] == "pinned-doc-example-block":
            path = r["source_url"].split("/plot/",1)[1]
            page_path = "docs/" + path + ".md"
            require(page_path in pages and r["source_blob_sha"] == pages[page_path]["blob"], "pinned doc blob mismatch")
            require(r["source_revision"] == "v0.6.19" and "#L" in r["source_locator"], "pinned doc locator missing")
            page_counts[page_path] += 1
            require(r["occurrence_id"] == "D-"+path.replace("/","-")+f"-{page_counts[page_path]:03d}", "doc occurrence order mismatch")
        sem = r["semantic_disposition"]
        require(r["disposition"] == sem or r["disposition"] == "adjacent-d3", "invalid adjacent disposition")
        if sem in {"existing-specimen-candidate","new-specimen-candidate"}:
            mapped2.setdefault(r["target_id"],set()).add(r["occurrence_id"])
        else:
            require(sem in {"feature","hold","native"}, "invalid R2 semantic disposition")
            require(r["target_id"] in {"feature":cap_ids,"hold":deferred_ids,"native":native2}[sem], "unregistered R2 decision")
    for p,d in pages.items():
        require(page_counts[p] == d["blockCount"], "documentation example count mismatch")
    require(sum(page_counts.values()) == docs["observedBlocks"] == 450, "doc snapshot block count")
    for kind,sem in [("features","feature"),("holds","hold")]:
        for cap in caps[kind]:
            require(set(cap["occurrenceIds"]) == {r["occurrence_id"] for r in r2 if r["semantic_disposition"]==sem and r["target_id"]==cap["id"]}, "capability evidence cross-reference mismatch")
    # R2B is an additive evidence overlay; original R1/R2 source rows stay frozen.
    b = list(csv.DictReader((CAT / "sources/deep-occurrence-review-r2b.tsv").open(encoding="utf-8"), delimiter="\t"))
    bt = list(csv.DictReader((CAT / "sources/deep-target-review-r2b.tsv").open(encoding="utf-8"), delimiter="\t"))
    b_by = {r["occurrence_id"]:r for r in b}
    require(len(b_by)==len(b),"duplicate R2B occurrence")
    b_new = {r["target_id"] for r in b if r["decision"]=="new"}
    require({r["prior_occurrence"] for r in b if r["prior_occurrence"]}==set(review_by_id)|set(r2_by_id),"R2B prior coverage")
    require(sum(bool(r["prior_occurrence"]) for r in b)==len(review)+len(r2),"R2B prior occurrence identity")
    b_urls = {normalize(r["url"]):r for r in bt}
    require(len(b_urls)==len(bt)==len({r["target_id"] for r in bt}),"duplicate R2B target")
    require(all(r["url"].startswith("https://") for r in bt),"invalid R2B target URL")
    require(all(r["source_id"] in registry_by_id and r["status"]=="draft" and r["rationale"] for r in b),"R2B source/decision missing")
    require(all(r["decision"] in {"new","existing","feature","hold","native","helper","adjacent-d3"} for r in b),"R2B decision")
    require(all(not r["target_url"] or normalize(r["target_url"]) in b_urls for r in b),"R2B target coverage")
    for t in bt:
        expected={r["occurrence_id"] for r in b if r["target_url"] and normalize(r["target_url"])==normalize(t["url"])}
        require(set(filter(None,t["occurrence_refs"].split(",")))==expected,"R2B target occurrence linkage")
    b_caps=read_yaml(CAT / "sources/deep-capabilities-r2b.yaml")
    for key in ["feature","hold","helper","native","adjacent-d3"]:
        expected={r["target_id"]:{x["occurrence_id"] for x in b if x["decision"]==key and x["target_id"]==r["target_id"]} for r in b if r["decision"]==key}
        require({x["id"]:set(x["occurrenceIds"]) for x in b_caps[key]}==expected,"R2B capability linkage")
    # R2C: additive index search attempts, target reconciliation and semantic closure.
    c_attempts = list(csv.DictReader((CAT / "sources/deep-search-attempts-r2c.tsv").open(encoding="utf-8"), delimiter="\t"))
    c_targets = list(csv.DictReader((CAT / "sources/deep-target-reconciliation-r2c.tsv").open(encoding="utf-8"), delimiter="\t"))
    c = list(csv.DictReader((CAT / "sources/deep-occurrence-closure-r2c.tsv").open(encoding="utf-8"), delimiter="\t"))
    c_by = {r["occurrence_id"]:r for r in c}
    ca = {r["attempt_id"]:r for r in c_attempts}
    ct = {r["target_id"]:r for r in c_targets}
    bt_by={r["target_id"]:r for r in bt}
    require(len(c_by)==len(c) and len(ca)==len(c_attempts) and len(ct)==len(c_targets),"R2C duplicate row identity")
    require(list(ct)==list(bt_by),"R2C must reconcile all prior targets in original order")
    status_rank={"same-path-symbols":4,"same-path-no-symbols":3,"related-only":2,"no-parsed-result":1,"search-error":0}
    from urllib.parse import urlsplit
    def path_identity(u):
        p=urlsplit(u)
        host="observablehq.com" if p.hostname in {"observablehq.com","old.observablehq.com"} else p.hostname
        return host,unquote(p.path).rstrip("/")
    for a in c_attempts:
        require(a["wave"] in {"C1","C2"} and a["result_status"] in status_rank and a["query"] and a["status"]=="draft","R2C invalid search attempt")
        require(a["target_url"].startswith("https://"),"R2C search target URI")
        exact=list(filter(None,a["same_path_urls"].split(";")))
        require(all(path_identity(u)==path_identity(a["target_url"]) for u in exact),"R2C same-path identity")
        require(bool(exact)==a["result_status"].startswith("same-path-"),"R2C exact evidence state")
        require(bool(a["same_path_plot_symbols"] or a["same_path_d3_symbols"])==(a["result_status"]=="same-path-symbols"),"R2C symbol/evidence mismatch")
        if a["target_id"].startswith("T-"):
            require(a["target_id"] in bt_by and a["target_url"]==bt_by[a["target_id"]]["url"],"R2C search target identity")
        else:
            require(a["wave"]=="C2" and a["target_id"].startswith("A-"),"R2C companion search identity")
    # Reconstruct the exact C1 queue predicate from immutable R2B targets.
    expected_queue={t["target_id"] for t in bt if "hold:" in t["dispositions"] or
        (t["live_status"] not in {"R1-code","fil-code","jo-visible-cells"} and t["open_status"] in {"dynamic-shell","unavailable","indexed-page-no-engine-code"})}
    actual_queue=[a["target_id"] for a in c_attempts if a["wave"]=="C1"]
    require(len(actual_queue)==len(set(actual_queue)) and set(actual_queue)==expected_queue,"R2C C1 queue did not cover exactly unresolved target scope")
    for t in c_targets:
        original=bt_by[t["target_id"]]
        require(t["target_url"]==original["url"] and t["prior_occurrence_refs"]==original["occurrence_refs"],"R2C target reconciliation identity")
        aa=[a for a in c_attempts if a["target_id"]==t["target_id"]]
        require(t["search_attempt_ids"]==",".join(a["attempt_id"] for a in aa),"R2C target search linkage")
        expected=max((a["result_status"] for a in aa),key=status_rank.get,default="not-requeried")
        require(t["best_search_status"]==expected,"R2C search status reconciliation")
    prior_c=[r["prior_occurrence"] for r in c if r["prior_occurrence"]]
    require(len(prior_c)==len(set(prior_c)),"R2C duplicate prior occurrence")
    require({r["occurrence_id"] for r in b if r["decision"] in {"hold","adjacent-d3"}}<=set(prior_c),"R2C hold or adjacent occurrence missing")
    for r in c:
        require(r["source_id"] in registry_by_id and r["rationale"] and r["engine_boundary"] and r["status"]=="draft","R2C missing source/decision")
        require(r["decision"] in {"new","existing","feature","hold","native","out-of-scope","adjacent"},"R2C decision")
        require(set(filter(None,r["search_attempt_ids"].split(",")))<=set(ca),"R2C missing search attempt")
        if r["prior_occurrence"]:
            prior=b_by[r["prior_occurrence"]]
            require((r["source_id"],r["source_url"],r["target_url"])==(prior["source_id"],prior["source_url"],prior["target_url"]),"R2C prior source changed")
            if prior["decision"]=="adjacent-d3":
                require(r["source_role"]=="adjacent-inspiration","R2C adjacent engine boundary lost")
        else:
            require(r["source_url"]==registry_by_id[r["source_id"]]["url"],"R2C new source registry mismatch")
    c_new={r["target_id"] for r in c if r["decision"]=="new"}
    # R2D: final bounded discovery ledger; preserve R2C source identity.
    d = list(csv.DictReader((CAT / "sources/final-discovery-r2d.tsv").open(encoding="utf-8"), delimiter="\t"))
    d_by = {r["occurrence_id"]:r for r in d}
    require(len(d_by)==len(d),"R2D duplicate occurrence")
    d_prior = [r for r in d if r["row_kind"]=="prior-hold"]
    require(len(d_prior)==len({r["prior_occurrence"] for r in d_prior}),"R2D duplicate prior hold")
    require({r["prior_occurrence"] for r in d_prior}=={r["occurrence_id"] for r in c if r["decision"]=="hold"},"R2D prior hold coverage")
    for r in d:
        require(r["source_id"] in registry_by_id and r["rationale"] and r["status"]=="draft" and r["evidence_url"].startswith("https://"),"R2D source/evidence")
        require(r["decision"] in {"new","existing","candidate","feature","native","hold","out-of-scope"},"R2D decision")
        if r["row_kind"]=="prior-hold":
            old=c_by[r["prior_occurrence"]]
            require(all(r[k]==old[k] for k in ("source_id","source_url","target_url","title_or_locator")),"R2D prior source identity")
        else:
            require(not r["prior_occurrence"] and r["source_url"]==registry_by_id[r["source_id"]]["url"],"R2D registry identity")
    d_new={r["target_id"] for r in d if r["decision"]=="new"}
    d_ids=set()
    c_ids=set()
    b_ids=set()
    r2_ids=set()
    ids = set()
    observed_refs = {}
    meta_ok = structural_ok = negative_ok = syntax_ok = 0
    node = shutil.which("node")
    for path in sorted((CAT / "specimens").glob("*/*/*.yaml")):
        s = read_yaml(path)
        v=s["schemaVersion"]
        require(v in {"0.1.0","0.2.0"}, "unknown specimen schema version")
        schema_validate(r2_schema if v=="0.2.0" else specimen_schema, s)
        meta_ok += 1
        sid = s["id"]
        require(sid not in ids, f"duplicate specimen: {sid}")
        ids.add(sid)
        require(s["family"] in families, f"unknown family: {sid}")
        require(s["group"] == families[s["family"]]["group"], f"group/family disagreement: {sid}")
        require(path.relative_to(CAT / "specimens").as_posix() == f"{s['group']}/{s['family']}/{sid}.yaml", f"wrong specimen path: {sid}")
        if v == "0.2.0" and sid in d_new:
            d_ids.add(sid)
            refs=s["inspiration"]["sources"]
            require(len({x["occurrenceId"] for x in refs})==len(refs),"duplicate R2D specimen source")
            for ref in refs:
                row=d_by.get(ref["occurrenceId"])
                require(row is not None and row["target_id"]==sid and row["source_id"]==ref["sourceId"] and row["source_url"]==ref["sourceUrl"] and row["source_role"]==ref["role"],"R2D specimen source mismatch")
                require(row["decision"] in {"new","existing"},"R2D specimen source decision")
            require({r["occurrence_id"] for r in d if r["target_id"]==sid and r["decision"]=="new"}=={r["occurrenceId"] for r in refs},"R2D new source mapping incomplete")
        elif v == "0.2.0" and sid in c_new:
            c_ids.add(sid)
            refs=s["inspiration"]["sources"]
            require(len({x["occurrenceId"] for x in refs})==len(refs),"duplicate R2C specimen source")
            for ref in refs:
                row=c_by.get(ref["occurrenceId"])
                require(row is not None and row["target_id"]==sid and row["source_id"]==ref["sourceId"] and row["source_url"]==ref["sourceUrl"] and row["source_role"]==ref["role"],"R2C specimen source mismatch")
                require(row["decision"] in {"new","existing","adjacent"},"R2C specimen source disposition")
            require({r["occurrence_id"] for r in c if r["target_id"]==sid and r["decision"]=="new"}<={r["occurrenceId"] for r in refs},"R2C new source mapping missing")
        elif v == "0.2.0" and sid in b_new:
            b_ids.add(sid)
            refs=s["inspiration"]["sources"]
            require(len({x["occurrenceId"] for x in refs})==len(refs),"duplicate R2B specimen source")
            for ref in refs:
                row=b_by.get(ref["occurrenceId"])
                require(row is not None and row["target_id"]==sid and row["source_id"]==ref["sourceId"] and row["source_url"]==ref["sourceUrl"],"R2B specimen source mismatch")
                require(row["decision"] in {"new","existing"},"R2B specimen source decision mismatch")
            require({r["occurrence_id"] for r in b if r["target_id"]==sid and r["decision"]=="new"} <= {r["occurrenceId"] for r in refs},"R2B new source mapping missing")
        elif v == "0.2.0":
            r2_ids.add(sid)
            refs=s["inspiration"]["sources"]
            require(len({x["occurrenceId"] for x in refs}) == len(refs),"duplicate R2 specimen source reference")
            for ref in refs:
                row=r2_by_id.get(ref["occurrenceId"])
                require(row is not None and row["source_id"]==ref["sourceId"] and row["source_url"]==ref["sourceUrl"],"R2 specimen source mismatch")
                if ref["role"]=="direct-inspiration":
                    require(row["target_id"]==sid and row["disposition"]!="adjacent-d3","direct inspiration must map to this specimen")
                elif ref["role"]=="adjacent-inspiration":
                    require(row["disposition"]=="adjacent-d3","adjacent inspiration must retain engine boundary")
            require(mapped2.get(sid,set()) <= {ref["occurrenceId"] for ref in refs},"R2 source mappings missing from specimen")
            require(any(ref["role"] in {"direct-inspiration","adjacent-inspiration"} for ref in refs),"R2 specimen lacks direct or adjacent source")
        for reference in s["inspiration"].get("gallery",[]):
            entry = by_id.get(reference["galleryId"])
            require(entry is not None, f"unknown gallery reference: {sid}")
            require(entry["title"] == reference["title"], f"title mismatch: {sid}")
            require(entry["gallery_section_url"] == reference["gallerySectionUrl"], f"section mismatch: {sid}")
            if sid in seed:
                require(entry["candidate_family"] == s["family"], f"R0 seed family mismatch: {sid}")
                observed_refs.setdefault(reference["galleryId"], set()).add(sid)
            else:
                require(reference["galleryId"] in mapped.get(sid, set()), f"new specimen R1 reference not mapped: {sid}")
        if v=="0.1.0" and sid not in seed:
            actual = {r["galleryId"] for r in s["inspiration"]["gallery"]}
            require(actual == mapped.get(sid, set()), f"R1 specimen references incomplete: {sid}")
            require(s["inspiration"]["notebookUrl"] in {review_by_id[r]["notebook_url"] for r in actual}, f"R1 target URL mismatch: {sid}")

        contracts = [
            (s["input"]["dataSchema"], s["example"]["data"]),
            (s["input"]["contextSchema"], s["example"]["context"]),
            (s["parameters"]["schema"], s["example"]["parameters"]),
        ]
        for contract, example in contracts:
            schema_validate(contract, example)
            structural_ok += 1

        data = s["example"]["data"]
        # Assert closed record role contracts at fixture level; not analytical qualification.
        first_missing = dict(data[0])
        first_missing.pop(next(iter(first_missing)))
        expect_rejection(s["input"]["dataSchema"], [first_missing, *data[1:]], sid + "/missing-role")
        expect_rejection(s["input"]["dataSchema"], [{**data[0], "__unexpected": 1}, *data[1:]], sid + "/extra-role")
        expect_rejection(s["parameters"]["schema"], {**s["example"]["parameters"], "__unexpected": 1}, sid + "/extra-param")
        negative_ok += 3

        if node:
            with tempfile.TemporaryDirectory() as temp:
                js = Path(temp) / "example.js"
                js.write_text(s["example"]["plotCode"], encoding="utf-8")
                subprocess.run([node, "--check", str(js)], check=True, capture_output=True, text=True)
            syntax_ok += 1
    for entry in gallery:
        expected = set(filter(None, entry["seed_specimen_refs"].split(",")))
        require(expected == observed_refs.get(entry["occurrence_id"], set()),
                f"gallery/specimen cross-reference disagreement: {entry['occurrence_id']}")
    require(set(mapped) <= ids, "R1 references unknown specimen")
    require(ids - seed - r2_ids - b_ids - c_ids - d_ids <= set(mapped), "R1 new specimen lacks reviewed source")
    require(set(mapped2) <= ids, "R2 references unknown specimen")
    require(r2_ids <= set(mapped2), "R2 specimen lacks target mapping")
    coverage = read_yaml(CAT / "coverage.yaml")
    require(coverage["taxonomy"]["groups"] == len(groups), "coverage group mismatch")
    require(coverage["taxonomy"]["families"] == len(families), "coverage family mismatch")
    require(coverage["gallery"]["visibleOccurrences"] == len(gallery), "coverage occurrence mismatch")
    require(coverage["gallery"]["distinctTitles"] == len({e["title"] for e in gallery}), "coverage title mismatch")
    require(coverage["specimens"]["draft"] == len(ids), "coverage specimen mismatch")
    require(coverage["gallery"]["exactTargetLinks"] == len(review), "exact link count")
    require(coverage["gallery"]["uniqueTargetUrls"] == len({r["notebook_url"] for r in review}), "unique target count")
    code_rows = [r for r in review if r["source_level"] != "gallery-link-observed"]
    require(coverage["gallery"]["codeEvidenceOccurrences"] == len(code_rows), "code evidence count")
    require(coverage["gallery"]["codeEvidenceDistinctTargets"] == len({r["notebook_url"] for r in code_rows}), "distinct code-evidence target count")
    require(coverage["gallery"]["dispositions"] == dict(Counter(r["disposition"] for r in review)), "R1 disposition count")
    require(coverage["specimens"]["r0Seed"] == len(seed) and coverage["specimens"]["r1New"] == len(ids-seed-r2_ids-b_ids-c_ids-d_ids), "R1 specimen count")
    require(coverage["specimens"]["runtimeQualified"] == coverage["specimens"]["implemented"] == 0,
            "draft catalog must not claim runtime qualification")
    ext=coverage["extendedDiscovery"]
    require(ext["rows"]==len(r2),"R2 row count")
    require(ext["bySource"]==dict(Counter(r["source_id"] for r in r2)),"R2 source count")
    require(ext["byDisposition"]==dict(Counter(r["disposition"] for r in r2)),"R2 dispositions")
    require(ext["distinctExactTargetURLsExcludingExcerpts"] == len(prior_urls),"R2 exact target count")
    require(ext["rowsWithR1SameTargetURL"] == sum(bool(r["r1_same_target_occurrences"]) for r in r2),"R1 overlap count")
    require(coverage["specimens"]["r2New"]==len(r2_ids),"R2 new specimen count")
    require(ext["communityGalleryExhaustive"] is False and ext["allDistinctChartsCounted"] is False,"R2 must not imply exhaustive community/source chart count")
    require(b_ids==b_new and coverage["specimens"]["r2bNew"]==len(b_ids),"R2B specimen count")
    require(all(set(r["target_id"].split(","))<=ids for r in b if r["decision"] in {"existing","new"}),"R2B unknown specimen")
    deep=coverage["deepDiscovery"]
    require(deep["targetRows"]==len(bt) and deep["occurrenceRows"]==len(b),"R2B counts")
    require(deep["byDecision"]==dict(Counter(r["decision"] for r in b)),"R2B decision counts")
    require(deep["newSpecimenIds"]==sorted(b_ids),"R2B exact new IDs")
    require(deep["priorTargetURLs"]==sum(bool(t["prior_refs"]) for t in bt),"R2B prior URL count")
    require(deep["webOpenStatuses"]==dict(Counter(t["open_status"] for t in bt if t["prior_refs"])),"R2B open status counts")
    require(deep["joVisibleCells"]==sum(r["occurrence_id"].startswith("B-J-") and not r["prior_occurrence"] for r in b),"Jo visible-cell count")
    require(deep["joPlotOrQQCells"]==sum(r["occurrence_id"].startswith("B-J-") and not r["prior_occurrence"] and r["evidence_level"] in {"live-visible-plot-cell","live-visible-imported-qq-cell"} for r in b),"Jo Plot/QQ count")
    require(deep["filCollectionOccurrences"]==sum(r["occurrence_id"].startswith("B-F-") for r in b),"Fil membership count")
    require(deep["filUniqueTargets"]==len({r["target_url"] for r in b if r["occurrence_id"].startswith("B-F-")}),"Fil distinct count")
    require(deep["r1LiveCodeOccurrences"]==sum(r["occurrence_id"].startswith("B-PG-") and r["evidence_level"].startswith("live-visible-code") for r in b),"R1 live code count")
    require(deep["r1LiveFailed"]==sum(r["evidence_level"]=="live-http-failure" for r in b),"R1 failed count")
    require(deep["r1LiveNotAttempted"]==sum(r["evidence_level"]=="live-not-attempted-after-429" for r in b),"R1 pending count")
    require(deep["exhaustiveNotebookReview"] is False,"R2B cannot claim exhaustive source-code review")
    closure=coverage["closureDiscovery"]
    require(c_ids==c_new and coverage["specimens"]["r2cNew"]==len(c_ids),"R2C new specimen count")
    require(all(r["target_id"] in ids for r in c if r["decision"] in {"new","existing"}),"R2C unknown specimen")
    require(closure["reconciledTargetRows"]==len(ct)==closure["baselineTargetRows"],"R2C target count")
    require(closure["searchAttempts"]==len(ca) and closure["reviewRows"]==len(c),"R2C evidence count")
    for wave in ("C1","C2"):
        aa=[a for a in c_attempts if a["wave"]==wave]
        require(closure["wave"+wave+"Attempts"]==len(aa) and closure["wave"+wave+"ByStatus"]==dict(Counter(a["result_status"] for a in aa)),"R2C wave count")
    require(closure["targetBestStatus"]==dict(Counter(t["best_search_status"] for t in c_targets)),"R2C target status counts")
    require(closure["samePathSymbolTargets"]==sum(t["best_search_status"]=="same-path-symbols" for t in c_targets),"R2C same-path symbol count")
    hold_rows=[r for r in c if r["prior_occurrence"] and b_by[r["prior_occurrence"]]["decision"]=="hold"]
    require(closure["priorHoldOccurrences"]==len(hold_rows) and closure["holdReconciliationByDecision"]==dict(Counter(r["decision"] for r in hold_rows)),"R2C hold review count")
    require(closure["priorAdjacentOccurrences"]==sum(bool(r["prior_occurrence"]) and b_by[r["prior_occurrence"]]["decision"]=="adjacent-d3" for r in c),"R2C adjacent review count")
    require(closure["newCompanionEvidenceRows"]==sum(not r["prior_occurrence"] for r in c),"R2C new companion source count")
    require(closure["byDecision"]==dict(Counter(r["decision"] for r in c)) and closure["newSpecimenIds"]==sorted(c_ids),"R2C disposition/ID counts")
    require(not closure["exhaustiveNotebookReview"] and not closure["runtimeQualified"] and not closure["searchRevisionIdentityVerified"],"R2C evidence overclaim")
    final=coverage["finalDiscovery"]
    require(d_ids==d_new and coverage["specimens"]["r2dNew"]==len(d_ids),"R2D new specimen count")
    require(all(r["target_id"] in ids for r in d if r["decision"] in {"existing","new","candidate"}),"R2D unknown specimen target")
    require(final["reviewRows"]==len(d) and final["priorHoldOccurrences"]==len(d_prior),"R2D row counts")
    require(final["priorHoldDistinctTargets"]==len({r["target_url"] for r in d_prior}),"R2D hold URL count")
    require(final["priorHoldDispositions"]==dict(Counter(r["decision"] for r in d_prior)),"R2D hold disposition counts")
    d_members=[r for r in d if r["row_kind"]=="collection-member"]
    require(final["collectionMembershipRows"]==len(d_members) and final["collectionDistinctTargets"]==len({r["target_url"] for r in d_members}),"R2D membership counts")
    require(final["collectionBySource"]==dict(Counter(r["source_id"] for r in d_members)),"R2D collection counts")
    require(final["nestedCompositionRows"]==sum(r["row_kind"]=="nested-composition" for r in d) and final["companionEvidenceRows"]==sum(r["row_kind"]=="companion-evidence" for r in d),"R2D nested evidence counts")
    require(final["byDecision"]==dict(Counter(r["decision"] for r in d)) and final["byEvidence"]==dict(Counter(r["evidence_level"] for r in d)) and final["newSpecimenIds"]==sorted(d_ids),"R2D decision/evidence counts")
    require(not final["exhaustiveNotebookReview"] and not final["runtimeQualified"],"R2D evidence overclaim")
    print(json.dumps({
        "status": "PASS_CATALOG_STRUCTURE",
        "groups": len(groups), "families": len(families),
        "gallery_occurrences": len(gallery), "gallery_sections": len(counts),
        "distinct_gallery_titles": len({e["title"] for e in gallery}),
        "specimens": len(ids), "r0_seed_specimens": len(seed), "r1_new_specimens": len(ids-seed-r2_ids-b_ids-c_ids-d_ids), "r2_new_specimens":len(r2_ids),
        "r2d_new_specimens":len(d_ids),"r2d_review_rows":len(d),"r2d_prior_holds":final["priorHoldDispositions"],"r2d_collection_members":len(d_members),
        "r2c_new_specimens":len(c_ids),"r2c_target_rows":len(ct),"r2c_search_attempts":len(ca),"r2c_review_rows":len(c),"r2c_same_path_symbol_targets":closure["samePathSymbolTargets"],"r2c_hold_dispositions":closure["holdReconciliationByDecision"],
        "r2b_new_specimens":len(b_ids),"r2b_target_rows":len(bt),"r2b_occurrence_rows":len(b),"r2b_dispositions":deep["byDecision"],
        "r2b_r1_live_code_occurrences":deep["r1LiveCodeOccurrences"],"r2b_jo_visible_cells":deep["joVisibleCells"],
        "r2b_fil_collection_occurrences":deep["filCollectionOccurrences"],"r2b_exhaustive_notebook_review":False,
        "r2_discovery_rows":len(r2), "r2_pinned_documentation_blocks":sum(page_counts.values()),
        "r2_dispositions":ext["byDisposition"],"r2_unique_target_urls_excluding_excerpts":len(prior_urls),
        "r2_community_gallery_exhaustive":False,
        "reviewed_gallery_occurrences": len(review),
        "exact_gallery_target_urls": len(review),
        "unique_gallery_target_urls": len({r["notebook_url"] for r in review}),
        "observed_code_targets": len({r["notebook_url"] for r in code_rows}),
        "observed_code_occurrences_including_duplicate": len(code_rows),
        "notebooks_exhaustively_reviewed": False,
        "dispositions": dict(Counter(r["disposition"] for r in review)),
        "metadata_checks": meta_ok,
        "fixture_schema_checks": structural_ok, "negative_fixture_checks": negative_ok,
        "javascript_syntax_checks": syntax_ok,
        "javascript_syntax_status": "checked" if node else "skipped_node_unavailable",
        "semantic_constraint_execution": "NOT_PERFORMED",
        "plot_runtime_execution": "NOT_PERFORMED",
        "liquid_recipe_execution": "NOT_PERFORMED"
    }, indent=2))

if __name__ == "__main__":
    main()
