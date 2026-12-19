#!/usr/bin/env python3
"""Check semantic binding completeness and candidate profile role contracts.

No runtime, source-carrier adapters, chart admission or generic predicate engine.
"""
from collections import Counter, defaultdict
from copy import deepcopy
from itertools import combinations
from math import isfinite
import csv
import json
from pathlib import Path
from jsonschema import ValidationError
from validate_catalog import read_yaml, require, schema_validate
from qualify_semantics_r3a import evaluate as evaluate_r3a

ROOT=Path(__file__).resolve().parents[1]
ONT=ROOT/'catalog/ontology'

def csv_rows(path):
    with path.open(encoding='utf-8',newline='') as f:
        return list(csv.DictReader(f,delimiter='\t'))

def structural(profile,d,c):
    schema_validate(profile['dataSchema'],d)
    schema_validate(profile['contextSchema'],c)

def classify_growth_share(item,ctx):
    # Profile's declared equality rule; no universal threshold assumption.
    def classify(value,threshold):
        require(isfinite(value) and isfinite(threshold),'NONFINITE_MEASUREMENT')
        return 'high' if value>threshold or (value==threshold and ctx['thresholdEquality']=='high') else 'low'
    return classify(item['relativeMarketShare'],ctx['shareThreshold'])+'/'+classify(item['marketGrowthRate'],ctx['growthThreshold'])

def check_candidate(profile,d,c):
    errors=set()
    sid=profile['id']
    if sid in ('swot-matrix','growth-share-matrix'):
        identities=[entry['id'] for entries in d.values() for entry in entries]
        if len(identities)!=len(set(identities)):errors.add('DUPLICATE_ENTRY_ID')
        if sid=='growth-share-matrix':
            r=profile['roleContract']['derivation']['regionByBin']
            if not all(isfinite(c[k]) for k in ('shareThreshold','growthThreshold')):
                errors.add('NONFINITE_MEASUREMENT')
            for region,entries in d.items():
                for entry in entries:
                    if not all(isfinite(entry[k]) for k in ('relativeMarketShare','marketGrowthRate')) or 'NONFINITE_MEASUREMENT' in errors:
                        errors.add('NONFINITE_MEASUREMENT')
                    elif r[classify_growth_share(entry,c)]!=region:errors.add('REGION_ASSIGNMENT')
    elif sid=='venn-membership-regions':
        sets=c['sets']; identities=set(sets)
        expected={frozenset(comb) for i in range(1,len(sets)+1) for comb in combinations(sets,i)}
        actual=[frozenset(a['included']) for a in d]
        if any(not a<=identities for a in actual):errors.add('UNKNOWN_SET')
        if len(actual)!=len(set(actual)):errors.add('DUPLICATE_COMBINATION')
        if set(actual)!=expected:errors.add('INCOMPLETE_MEMBERSHIP_DOMAIN')
    else:raise ValueError(sid)
    return sorted(errors)

def main():
    policy=read_yaml(ONT/'semantic-models-r3a1.yaml')
    require(policy['status']=='proposed-not-admitted','policy state')
    models={m['id']:m for m in policy['models']}
    expected_models={'keyed-measures','sample-populations','multivariate-observations','indexed-series','indexed-grids','role-structured','trees','graphs','geography','fields'}
    require(len(models)==len(policy['models']) and set(models)==expected_models,'model identity')
    require(all(m['purpose'] and m['relations'] and m['qualification'] and m['carrierCandidates'] and m['selectionBoundary'] for m in models.values()),'model metadata')
    specimens={p.stem:(p,read_yaml(p)) for p in (ROOT/'catalog/specimens').rglob('*.yaml')}
    legacy=read_yaml(ROOT/'catalog/taxonomy.yaml')
    legacy_families={r['id'] for r in legacy['families']}
    bindings=csv_rows(ONT/'specimen-bindings-r3a1.tsv')
    require(len(bindings)==len(specimens)==len({r['specimen_id'] for r in bindings}) and set(specimens)=={r['specimen_id'] for r in bindings},'exact specimen binding inventory')
    families=defaultdict(list)
    for r in bindings:
        p,a=specimens[r['specimen_id']]
        require((r['legacy_group'],r['legacy_family'],r['legacy_path'],r['source_shape'])==(a['group'],a['family'],str(p.relative_to(ROOT)),a['input']['sourceShape']),'stale binding '+r['specimen_id'])
        ds=a['input']['dataSchema'];roles=ds['items'].get('oneOf',[ds['items']])
        require(ds['type']=='array' and all(v['type']=='object' for v in roles) and r['normalized_wire']=='List<Record>','normalized wire')
        require(r['normalized_required_roles']==';'.join('+'.join(sorted(v['required'])) for v in roles),'normalized roles')
        require(r['primary_model'] in models and r['domain_policy'] in policy['cardinalityPolicies'] and r['binding_reason'] and r['status']=='proposed-not-admitted','binding contract')
        require(r['framework_role_identity_authority'] in policy['domainRolePolicies'] and r['framework_slot_policy_note'],'framework-role authority')
        require((r['framework_role_identity_authority']=='no-framework-slots')==(r['primary_model']!='role-structured'),'framework-slot boundary')
        families[(r['primary_model'],r['legacy_family'])].append(r['specimen_id'])
    index=read_yaml(ONT/'family-index-r3a1.yaml')
    require(index['status']=='proposed-not-admitted','index state')
    require(len(index['groups'])==len(models) and {g['model'] for g in index['groups']}==set(models),'model index')
    actual={}
    for g in index['groups']:
        for f in g['families']:
            key=g['model'],f['family'];require(key not in actual,'duplicate family placement')
            actual[key]=f['specimens']
    require({k:sorted(v) for k,v in families.items()}==actual,'family index coverage')
    require({f for m,f in actual}==legacy_families,'stable families')
    scoped=[r for r in bindings if r['legacy_group'] in {'records','ordered-series','tensors'}]
    require(len(scoped)==109 and len({r['legacy_family'] for r in scoped})==42,'original review scope')
    counts=Counter(r['primary_model'] for r in bindings)
    scoped_counts=Counter(r['primary_model'] for r in scoped)
    split={f:sorted(m for m,ff in actual if ff==f) for f in sorted(legacy_families)}
    split={f:ms for f,ms in split.items() if len(ms)>1}
    require(len(split)==7 and len(actual)==68,'multi-model family placement accounting')
    profiles={p.stem:read_yaml(p) for p in (ONT/'profile-candidates').glob('*.yaml')}
    require(set(profiles)=={'swot-matrix','growth-share-matrix','venn-membership-regions'} and not set(profiles)&set(specimens),'candidate identity')
    positive=[];schema_negative=[];semantic_negative=[]
    def accepts(sid,name,d,c):
        structural(profiles[sid],d,c)
        require(not check_candidate(profiles[sid],d,c),f'{sid}/{name}: {check_candidate(profiles[sid],d,c)}')
        positive.append({'profile':sid,'case':name})
    def reject_schema(sid,name,d,c):
        try:structural(profiles[sid],d,c)
        except ValidationError:
            schema_negative.append({'profile':sid,'case':name})
            return
        raise ValueError(f'{sid}/{name} invalid structure accepted')
    def reject_semantics(sid,name,d,c,expected):
        structural(profiles[sid],d,c)
        e=check_candidate(profiles[sid],d,c)
        require(expected in e,f'{sid}/{name}: {e}')
        semantic_negative.append({'profile':sid,'case':name,'expected':expected,'observed':e})
    for sid,p in profiles.items():
        require(p['id']==sid and p['status']=='candidate-not-admitted' and p['model']=='role-structured' and p['sourceModel'] in models,'candidate metadata')
        require(p['roleIdentityAuthority'] in policy['domainRolePolicies'] and p['assignmentAuthority'] and p['recipeStatus']=='not-authored' and p['runtimeStatus']=='not-run','candidate state')
        require(p['rendererBoundary'] and p['semanticConstraints'] and p['sourceCarrierCandidates'],'candidate documentation')
        if sid!='venn-membership-regions':
            c=p['roleContract'];ids=c['roleIds']
            require(len(ids)==c['roleCount']==4 and len(set(ids))==4,'fixed slot cardinality')
            require(set(ids)==set(p['dataSchema']['required'])==set(p['dataSchema']['properties']),'closed role schema')
            require(len({x['placement'] for x in c['roles']})==4 and set(ids)=={x['id'] for x in c['roles']},'role mapping')
        accepts(sid,'original-example',p['example']['data'],p['example']['context'])
    sid='swot-matrix';e=profiles[sid]['example'];c=e['context'];d=e['data']
    for n in (0,1,1000,2000):
        v={k:[] for k in d};v['strengths']=[{'id':f's{i}','text':f'Item {i}'} for i in range(n)]
        accepts(sid,f'four-slots-{n}-payload-items',v,c)
    v=deepcopy(d);v.pop('opportunities');reject_schema(sid,'three-slots-missing-role',v,c)
    v=deepcopy(d);v.update({f'extra-{i}':[] for i in range(3)});reject_schema(sid,'seven-slots',v,c)
    v=deepcopy(d);v['opportunities']=None;reject_schema(sid,'unknown-not-empty',v,c)
    v=deepcopy(d);v['threats'][0]['id']='s1';reject_semantics(sid,'duplicate-entry-across-slots',v,c,'DUPLICATE_ENTRY_ID')
    v=deepcopy(d);v['threats'][0]['text']=v['strengths'][0]['text'];accepts(sid,'same-text-different-entry-identity',v,c)
    sid='growth-share-matrix';e=profiles[sid]['example'];d=e['data'];c=e['context']
    for equity in ('high','low'):
        v={k:[] for k in d};ctx={**c,'thresholdEquality':equity}
        role='star' if equity=='high' else 'low-share-low-growth'
        v[role].append({'id':'boundary','relativeMarketShare':ctx['shareThreshold'],'marketGrowthRate':ctx['growthThreshold']})
        accepts(sid,'threshold-equality-'+equity,v,ctx)
        v[role][0]['marketGrowthRate']+=.01 if equity=='low' else -.01
        reject_semantics(sid,'wrong-threshold-boundary-'+equity,v,ctx,'REGION_ASSIGNMENT')
    v={k:[] for k in d};accepts(sid,'four-empty-roles',v,c)
    v=deepcopy(d);v['star'][0]['relativeMarketShare']=-.2;reject_schema(sid,'negative-share-ratio',v,c)
    v=deepcopy(d);v.pop('low-share-low-growth');reject_schema(sid,'missing-empty-region',v,c)
    v=deepcopy(d);v['cash-cow'][0]['id']='p1';reject_semantics(sid,'duplicate-portfolio-id',v,c,'DUPLICATE_ENTRY_ID')
    sid='venn-membership-regions';p=profiles[sid];e=p['example'];d=e['data'];c=e['context']
    ctx={**c,'sets':['A','B','C']}
    v=[{'included':list(comb),'count':0} for i in range(1,4) for comb in combinations(ctx['sets'],i)]
    accepts(sid,'three-sets-seven-explicit-empty-regions',v,ctx)
    v1=deepcopy(d);v1[-1]['included'].reverse();accepts(sid,'unordered-membership-identity',v1,c)
    v1=deepcopy(v);v1.pop();reject_semantics(sid,'missing-one-of-seven',v1,ctx,'INCOMPLETE_MEMBERSHIP_DOMAIN')
    v1=deepcopy(v);v1[-1]=deepcopy(v1[0]);reject_semantics(sid,'duplicate-region',v1,ctx,'DUPLICATE_COMBINATION')
    v1=deepcopy(d);v1[0]['included']=['Z'];reject_semantics(sid,'unknown-set',v1,c,'UNKNOWN_SET')
    v1=deepcopy(d);v1[0]['included']=[];reject_schema(sid,'outside-union-not-supported',v1,c)
    v1=deepcopy(d);v1[0]['count']=-1;reject_schema(sid,'negative-region-count',v1,c)
    reject_schema(sid,'four-sets-unsupported-profile',d,{**c,'sets':['A','B','C','D']})
    # Contrast data-defined Bar cardinality using the existing schema and selected
    # semantic predicate. This is data eligibility, not legibility or render speed.
    _,bar=specimens['horizontal-ranked-bar'];example=bar['example']
    for n in (2,2000):
        data=[{'category':f'c{i}','value':i+1} for i in range(n)]
        ctx={**example['context'],'categoryOrder':[r['category'] for r in data]}
        schema_validate(bar['input']['dataSchema'],data);schema_validate(bar['input']['contextSchema'],ctx)
        require(not evaluate_r3a(bar['id'],data,ctx),'variable bar cardinality')
        positive.append({'profile':bar['id'],'case':f'{n}-data-defined-category-keys'})
    report=dict(status='PASS_R3A1_BINDING_AND_ROLE_CONTRACTS',baseline=policy['baselineCommit'],models=len(models),specimens=len(bindings),original_scope_specimens=len(scoped),original_scope_families=42,stable_families=len(legacy_families),family_placements=len(actual),multi_model_families=split,model_counts=dict(counts),original_scope_model_counts=dict(scoped_counts),candidate_profiles=len(profiles),positive_cases=len(positive),schema_negative_cases=len(schema_negative),schema_valid_semantic_negative_cases=len(semantic_negative),test_results=dict(positive=positive,schema_negative=schema_negative,semantic_negative=semantic_negative),production_admitted=0,rendering_executed=False,adapters_implemented=False)
    coverage=read_yaml(ROOT/'catalog/coverage.yaml')['structuralOntologyR3A1']
    expected={
        'semanticModels':len(models),'specimenBindings':len(bindings),'originalScopeSpecimens':len(scoped),
        'originalScopeFamilies':42,'stableFamilies':len(legacy_families),
        'modelFamilyPlacements':len(actual),'multiModelFamilies':len(split),'byModel':dict(counts),
        'separateRoleProfileCandidates':len(profiles),'positiveRoleAndCardinalityCases':len(positive),
        'schemaNegativeCases':len(schema_negative),'schemaValidSemanticNegativeCases':len(semantic_negative)
    }
    for k,v in expected.items():require(coverage[k]==v,'coverage mismatch '+k)
    require(coverage['status']=='proposed-not-admitted' and coverage['legacyTaxonomyMigrated'] is False
            and coverage['productionAdmitted']==0 and coverage['legacySpecimensChanged']==0
            and coverage['renderingExecuted'] is False and coverage['carrierAdaptersImplemented'] is False,'coverage state')
    print(json.dumps(report,indent=2))
if __name__=='__main__':main()
