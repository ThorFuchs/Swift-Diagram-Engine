#!/usr/bin/env python3
"""Verify the bounded R3A evidence and ontology review overlay."""
import csv, json
from collections import Counter
from pathlib import Path
from validate_catalog import read_yaml, require

ROOT=Path(__file__).resolve().parents[1]
def rows(rel):
    with (ROOT/rel).open(encoding='utf-8',newline='') as f:
        return list(csv.DictReader(f,delimiter='\t'))

def main():
    taxonomy=read_yaml(ROOT/'catalog/taxonomy.yaml')
    f={r['id']:r for r in taxonomy['families']}
    g={r['id'] for r in taxonomy['groups']}
    s={p.stem:read_yaml(p) for p in (ROOT/'catalog/specimens').rglob('*.yaml')}
    q=ROOT/'catalog/qualification'
    family=read_yaml(q/'family-review-r3a.yaml')
    fam=family['families']
    require(set(family['groupBoundaryPolicy'])==g,'all group boundaries')
    require(len(fam)==len(f)==len({r['id'] for r in fam}) and set(f)=={r['id'] for r in fam},'all family IDs')
    for r in fam:
        require(r['group']==f[r['id']]['group'],'family group mismatch')
        require(r['specimenIds']==sorted(a['id'] for a in s.values() if a['family']==r['id']),'family member mismatch')
        require(r['status']=='proposed-not-admitted' and r['semanticContract'] and r['exclusionAndGate'] and r['qualificationOwner'],'family gate')
    m=rows('catalog/qualification/specimen-review-r3a.tsv')
    require(len(m)==len(s)==len({r['specimen_id'] for r in m}) and set(s)=={r['specimen_id'] for r in m},'all specimen IDs')
    for r in m:
        a=s[r['specimen_id']]
        require((r['group'],r['family'],r['source_shape'],r['purpose'],r['first_gate'])==(a['group'],a['family'],a['input']['sourceShape'],a['semantics']['purpose'],a['input']['constraints'][0]),'stale specimen overlay')
        require(r['owner'] and r['remaining_gate'] and r['admission']=='draft-not-admitted','admission state')
    registry=read_yaml(ROOT/'catalog/sources/registry.yaml')['sources']
    audit=rows('catalog/qualification/source-coverage-r3a.tsv')
    require(len(audit)==len(registry)==len({r['source_id'] for r in audit}),'source registry count')
    require({r['source_id']:r['source_url'] for r in audit}=={r['id']:r['url'] for r in registry},'source registry match')
    logs=[rows('catalog/sources/'+x) for x in ['deep-occurrence-review-r2b.tsv','deep-occurrence-closure-r2c.tsv','final-discovery-r2d.tsv']]
    for r in audit:
        require([int(r[x]) for x in ['r2b_rows','r2c_rows','r2d_rows']]==[sum(a['source_id']==r['source_id'] for a in log) for log in logs],'source occurrence mismatch')
        require(r['disposition']=='reference-or-container-reviewed' or sum(int(r[x]) for x in ['r2b_rows','r2c_rows','r2d_rows'])>0,'unreviewed registry root')
    original={'official-gallery','plot-example-collection','api-marks','api-transforms','api-index','jo-wood-scatter','jo-wood-bar','jo-wood-line','jo-wood-area','jo-wood-distribution','jo-wood-radial','community-gallery-announcement','notebook-kit-gallery','notebook-license-policy'}
    require({r['source_id'] for r in audit if r['original_registry']=='True'}==original,'original R0 registry mismatch')
    holds=rows('catalog/qualification/source-holds-r3a.tsv')
    require({r['occurrence_id']:r['target_url'] for r in holds}=={r['occurrence_id']:r['target_url'] for r in logs[-1] if r['decision']=='hold'},'unresolved source row mismatch')
    require(all(r['status']=='deferred-not-resolved' and r['reopen_condition'] for r in holds),'hold falsely closed')
    extra=rows('catalog/qualification/additional-listing-check-r3a.tsv')
    require(len(extra)==128,'listing rows')
    require(Counter(r['source'] for r in extra)=={'fil-plot-legacy-p1':30,'fil-plot-legacy-p2':30,'fil-examples-legacy':28,'official-plot-topics':40},'pagination count')
    byid={r['occurrence_id'] for log in logs for r in log}
    docs={r['path'] for r in read_yaml(ROOT/'catalog/sources/plot-docs-v0.6.19.yaml')['pages']}
    for r in extra:
        if r['disposition']=='prior-title-or-slug-match':require(set(r['evidence_ref'].split(';'))<=byid,'invalid prior link')
        elif r['disposition']=='pinned-topic-covered':require(set(r['evidence_ref'].split(';'))<=docs,'invalid doc link')
        else:require(r['disposition'] in {'feature-candidate','hold-domain'} and r['observed_or_prior_url'].startswith('https://'),'invalid deferred listing')
        require(r['rationale'],'missing listing rationale')
    coverage=read_yaml(ROOT/'catalog/coverage.yaml')['qualificationR3A']
    counts={
        'groups':len(g),'families':len(f),'specimens':len(s),'originalRegistrySources':len(original),'registrySources':len(registry),
        'deferredR2DOccurrences':len(holds),'deferredR2DDistinctURLStrings':len({r['target_url'] for r in holds}),
        'additionalListingRows':len(extra),'listingDispositions':dict(Counter(r['disposition'] for r in extra)),
        'familyDecisions':dict(Counter(r['decision'] for r in fam)),'specimenDecisions':dict(Counter(r['decision'] for r in m)),
        'selectedPredicateSpecimens':sum(r['predicate_status']=='selected-r3a-prototype' for r in m),
    }
    for k,v in counts.items():require(coverage[k]==v,f'coverage {k}')
    require(coverage['allNotebookCellsVerified'] is False and coverage['fullSemanticAdmission'] is False,'false coverage claim')
    print(json.dumps(dict(status='PASS_R3A_OVERLAY',**counts,admitted=0),indent=2))
if __name__=='__main__':main()
