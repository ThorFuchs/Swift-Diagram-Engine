#!/usr/bin/env python3
"""Candidate-only qualification: semantic predicates and small reference witnesses.

This is not a general purpose validator, adapter implementation or renderer.
Run from any directory with requirements-catalog.txt installed.
"""
from bisect import bisect_right
from collections import Counter
from copy import deepcopy
from itertools import combinations
from math import isfinite, nextafter, inf
from pathlib import Path
import csv
import hashlib
import json
from jsonschema import ValidationError
from validate_catalog import read_yaml, schema_validate
from validate_ontology_r3a1 import check_candidate, classify_growth_share

ROOT = Path(__file__).resolve().parents[1]
Q = ROOT / 'catalog/qualification/role-contracts-x02'
G = ROOT / 'catalog/external/diagram-gallery'
OLD = {'swot-matrix', 'growth-share-matrix', 'venn-membership-regions'}
EXPECTED = OLD | {'cynefin-context-framework', 'wardley-map', 'sequence-interaction', 'packet-layout'}


def require(condition, message):
    if not condition:
        raise AssertionError(message)


def blob(path):
    b = path.read_bytes()
    return hashlib.sha1(b'blob ' + str(len(b)).encode() + b'\0' + b).hexdigest()


def duplicates(values):
    values = list(values)
    return len(set(values)) != len(values)


def finite_tree(value):
    # JSON's numeric domain excludes nonfinite values. Check in-memory inputs
    # too, since Python/jsonschema can otherwise accept NaN in numeric fields.
    if isinstance(value, float):
        return isfinite(value)
    if isinstance(value, list):
        return all(finite_tree(x) for x in value)
    if isinstance(value, dict):
        return all(finite_tree(x) for x in value.values())
    return True


def semantic_errors(p, d, c):
    if not finite_tree(d) or not finite_tree(c):
        return ['NONFINITE_NUMBER']
    sid = p['id']
    if sid in OLD:
        return check_candidate(p, d, c)
    errors = set()
    if sid == 'cynefin-context-framework':
        if duplicates(x['id'] for entries in d['domains'].values() for x in entries):
            errors.add('DUPLICATE_ENTRY_ID')
        if duplicates(t['id'] for t in d['transitions']):
            errors.add('DUPLICATE_TRANSITION_ID')
        if any(t['from'] == t['to'] for t in d['transitions']):
            errors.add('SELF_TRANSITION')
    elif sid == 'wardley-map':
        nodes = d['anchors'] + d['components']
        ids = {x['id'] for x in nodes}
        comps = {x['id']: x for x in d['components']}
        if duplicates(x['id'] for x in nodes):
            errors.add('DUPLICATE_NODE_ID')
        breaks = c['stageBreaks']
        if not all(a < b for a, b in zip(breaks, breaks[1:])):
            errors.add('STAGE_BREAK_ORDER')
        deps = d['dependencies']
        if duplicates(x['id'] for x in deps):
            errors.add('DUPLICATE_DEPENDENCY_ID')
        if duplicates((x['consumer'], x['provider']) for x in deps):
            errors.add('DUPLICATE_DEPENDENCY_PAIR')
        for x in deps:
            if x['consumer'] not in ids or x['provider'] not in ids:
                errors.add('UNKNOWN_NODE')
            elif x['provider'] not in comps:
                errors.add('ANCHOR_AS_PROVIDER')
            if x['consumer'] == x['provider']:
                errors.add('SELF_DEPENDENCY')
        if duplicates(x['component'] for x in d['evolutions']):
            errors.add('DUPLICATE_EVOLUTION')
        for x in d['evolutions']:
            node = comps.get(x['component'])
            if node is None:
                errors.add('UNKNOWN_EVOLUTION_COMPONENT')
            elif x['targetEvolution'] <= node['evolution']:
                errors.add('NONFORWARD_EVOLUTION')
    elif sid == 'sequence-interaction':
        ids = {x['id'] for x in d['participants']}
        if duplicates(x['id'] for x in d['participants']):
            errors.add('DUPLICATE_PARTICIPANT')
        event_ids, activation_ids = set(), set()

        def walk(events, stacks, inherited):
            # Each branch starts with its parent's state and may add/close
            # local activations, but cannot terminate inherited ones.
            for x in events:
                if x['id'] in event_ids:
                    errors.add('DUPLICATE_EVENT_ID')
                event_ids.add(x['id'])
                kind = x['kind']
                if kind == 'message':
                    if x['from'] not in ids or x['to'] not in ids:
                        errors.add('UNKNOWN_PARTICIPANT')
                elif kind == 'note':
                    if not set(x['participants']) <= ids:
                        errors.add('UNKNOWN_PARTICIPANT')
                elif kind in ('activation-start', 'activation-end'):
                    p, a = x['participant'], x['activation']
                    if p not in ids:
                        errors.add('UNKNOWN_PARTICIPANT')
                        continue
                    if kind == 'activation-start':
                        if a in activation_ids:
                            errors.add('DUPLICATE_ACTIVATION_ID')
                        activation_ids.add(a)
                        stacks[p].append(a)
                    elif a in inherited[p]:
                        errors.add('BRANCH_CLOSES_INHERITED_ACTIVATION')
                    elif not stacks[p] or stacks[p][-1] != a:
                        errors.add('ACTIVATION_STACK_MISMATCH')
                    else:
                        stacks[p].pop()
                else:
                    branches = x['branches']
                    if (x['operator'] == 'alt' and len(branches) < 2) or (x['operator'] != 'alt' and len(branches) != 1):
                        errors.add('FRAGMENT_BRANCH_COUNT')
                    if duplicates(b['label'] for b in branches):
                        errors.add('DUPLICATE_BRANCH_LABEL')
                    for b in branches:
                        local = deepcopy(stacks)
                        walk(b['events'], local, deepcopy(stacks))
                        if local != stacks:
                            errors.add('FRAGMENT_ACTIVATION_IMBALANCE')
            return stacks

        initial = {p: [] for p in ids}
        if any(walk(d['events'], deepcopy(initial), initial).values()):
            errors.add('UNCLOSED_ACTIVATION')
    elif sid == 'packet-layout':
        if duplicates(f['id'] for f in d['fields']):
            errors.add('DUPLICATE_FIELD_ID')
        cursor = 0
        for f in sorted(d['fields'], key=lambda x: x['offset']):
            start, end = f['offset'], f['offset'] + f['width']
            if end > c['totalBits']:
                errors.add('FIELD_OUT_OF_RANGE')
            if start < cursor:
                errors.add('FIELD_OVERLAP')
            elif start > cursor:
                errors.add('UNCOVERED_BITS')
            cursor = max(cursor, end)
        if cursor < c['totalBits']:
            errors.add('UNCOVERED_BITS')
    else:
        raise ValueError(sid)
    return sorted(errors)


def structural(p, d, c):
    schema_validate(p['dataSchema'], d)
    schema_validate(p['contextSchema'], c)


def qualified(p, d, c):
    structural(p, d, c)
    errors = semantic_errors(p, d, c)
    require(not errors, f"{p['id']}: {errors}")


def growth_projection(p, observations, ctx):
    """Test witness: raw observation list -> four exact normalized slots."""
    schema_validate(p['contextSchema'], ctx)
    schema_validate(p['dataSchema']['properties']['star'], observations)
    require(finite_tree(observations) and finite_tree(ctx), 'NONFINITE_NUMBER')
    out = {k: [] for k in p['roleContract']['roleIds']}
    for x in observations:
        region = p['roleContract']['derivation']['regionByBin'][classify_growth_share(x, ctx)]
        out[region].append(deepcopy(x))
    qualified(p, out, ctx)
    return out


def venn_regions(sets):
    return [frozenset(c) for k in range(1, len(sets)+1) for c in combinations(sets, k)]


def inclusive_to_exact(p, counts, ctx, convention):
    """Test witness: complete inclusive intersection lattice -> exclusive counts.
    Never applies to unlabeled/unknown Gallery weight conventions.
    """
    require(convention == 'inclusive-intersection-counts', 'UNKNOWN_COUNT_CONVENTION')
    structural(p, counts, ctx)
    errors = check_candidate(p, counts, ctx)
    require(not errors, f'INCLUSIVE_DOMAIN: {errors}')
    inclusive = {frozenset(x['included']): x['count'] for x in counts}
    exclusive = {}
    for region in sorted(inclusive, key=len, reverse=True):
        exclusive[region] = inclusive[region] - sum(n for sup, n in exclusive.items() if region < sup)
        require(exclusive[region] >= 0, 'INCONSISTENT_INCLUSIVE_COUNTS')
    out = [{'included': sorted(k), 'count': exclusive[k]} for k in venn_regions(ctx['sets'])]
    qualified(p, out, ctx)
    return out


def packet_wrap(p, d, c, bits_per_row):
    """Test witness for integer interval partition, not physical geometry."""
    qualified(p, d, c)
    schema_validate(p['layoutParameterSchema'], {'bitsPerRow': bits_per_row})
    result = []
    for f in sorted(d['fields'], key=lambda x: x['offset']):
        start, end = f['offset'], f['offset'] + f['width']
        while start < end:
            row, col = divmod(start, bits_per_row)
            stop = min(end, (row+1)*bits_per_row)
            result.append((f['id'], row, col, start, stop))
            start = stop
    return result


def stage(x, breaks):
    return ('genesis', 'custom-built', 'product', 'commodity')[bisect_right(breaks, x)]


def main():
    registry = read_yaml(Q/'registry.yaml')
    require(registry['status'] == 'qualification-candidates-not-admitted', 'registry status')
    profiles = {}
    gallery = {}
    for path in G.glob('*.tsv'):
        with path.open() as f:
            for r in csv.DictReader(f, delimiter='\t'):
                gallery[path.stem, r['example']] = r['source_blob_sha']
    require(len(gallery) == 501, 'Gallery count drift')
    evidence_count = neighbor_count = 0
    for meta in registry['profiles']:
        path = ROOT/meta['contractPath']
        require(blob(path) == meta['contractBlob'], 'contract byte drift')
        p = read_yaml(path)
        sid = meta['id']
        require(sid == p['id'] and sid not in profiles, 'profile identity')
        require(p['status'] == 'candidate-not-admitted' and p['model'] == 'role-structured' and p['runtimeStatus'] == 'not-run' and p['recipeStatus'] == 'not-authored', 'profile state')
        for k in ('roleIdentityAuthority','assignmentAuthority'):
            require(p[k] == meta[k], f'authority drift: {sid}/{k}')
        require(all(meta['layout'].values()) and meta['explicitHolds'], 'layout/hold coverage')
        for k in ('galleryEvidence','galleryMechanismNeighbors'):
            for r in meta[k]:
                require(gallery[r['engine'],r['path']] == r['blob'], 'Gallery source drift')
        evidence_count += len(meta['galleryEvidence'])
        neighbor_count += len(meta['galleryMechanismNeighbors'])
        profiles[sid] = p
    require(set(profiles) == EXPECTED and evidence_count == 21 and neighbor_count == 5, 'scope evidence')
    specimen_ids = {p.stem for p in (ROOT/'catalog/specimens').rglob('*.yaml')}
    require(len(specimen_ids) == 143 and not specimen_ids.intersection(profiles), 'Plot specimen boundary')

    results = []
    def record(sid, case, kind, expected, observed):
        require(not any(r['profile']==sid and r['case']==case for r in results),'duplicate case')
        results.append(dict(profile=sid, case=case, kind=kind, expected=expected, observed=observed))
    def accept(sid, case, d, c):
        qualified(profiles[sid], d, c)
        record(sid,case,'positive','ACCEPT','ACCEPT')
    def schema_reject(sid, case, d, c, kind='schema-negative'):
        try:
            structural(profiles[sid],d,c)
        except ValidationError:
            record(sid,case,kind,'SCHEMA_REJECT','SCHEMA_REJECT')
            return
        raise AssertionError(f'{sid}/{case}: invalid structure accepted')
    def semantic_reject(sid, case, d, c, expected):
        structural(profiles[sid],d,c)
        actual = semantic_errors(profiles[sid],d,c)
        require(expected in actual, f'{sid}/{case}: expected {expected}, observed {actual}')
        record(sid,case,'semantic-negative',expected,actual)
    def witness(sid, case, fn):
        require(fn(),f'{sid}/{case}: witness failed')
        record(sid,case,'reference-witness','PASS','PASS')
    def reject_witness(sid,case,fn,expected):
        try:
            fn()
        except (AssertionError,ValidationError) as e:
            require(expected in str(e),f'{sid}/{case}: unexpected {e}')
            record(sid,case,'reference-negative',expected,'REJECTED')
            return
        raise AssertionError(f'{sid}/{case}: witness accepted')
    def example(sid):
        e=deepcopy(profiles[sid]['example'])
        return e['data'],e['context']
    for sid in profiles:
        d,c=example(sid);accept(sid,'original-fixture',d,c)

    # Closed, authored role partition.
    sid='swot-matrix';d,c=example(sid)
    for n in (0,1,2000):
        v={k:[] for k in d};v['strengths']=[{'id':f's{i}','text':'Same text allowed'} for i in range(n)]
        accept(sid,f'fixed-four-variable-{n}',v,c)
    v=deepcopy(d);del v['opportunities'];schema_reject(sid,'unknown-is-not-empty',v,c)
    v={**d,'unexpected':[]};schema_reject(sid,'fifth-role',v,c)
    v=deepcopy(d);v['opportunities']=None;schema_reject(sid,'null-role',v,c)
    v=deepcopy(d);v['threats'][0]['id']=v['strengths'][0]['id'];semantic_reject(sid,'duplicate-across-role',v,c,'DUPLICATE_ENTRY_ID')

    sid='cynefin-context-framework';d,c=example(sid)
    v={'domains':{k:[] for k in d['domains']},'transitions':[]};accept(sid,'five-explicit-empty',v,c)
    v['domains']['clear']=[{'id':f'i{i}','text':'Situation'} for i in range(2000)];accept(sid,'fixed-five-variable-2000',v,c)
    v=deepcopy(d);del v['domains']['confusion'];schema_reject(sid,'missing-confusion',v,c)
    v=deepcopy(d);v['domains']['other']=[];schema_reject(sid,'sixth-domain',v,c)
    v=deepcopy(d);v['transitions'][0]['to']='other';schema_reject(sid,'unknown-domain-endpoint',v,c)
    v=deepcopy(d);v['domains']['complicated'].append(v['domains']['clear'][0]);semantic_reject(sid,'duplicate-domain-entry',v,c,'DUPLICATE_ENTRY_ID')
    v=deepcopy(d);v['transitions'].append(deepcopy(v['transitions'][0]));semantic_reject(sid,'duplicate-transition-id',v,c,'DUPLICATE_TRANSITION_ID')
    v=deepcopy(d);v['transitions'][0]['to']='confusion';semantic_reject(sid,'self-transition',v,c,'SELF_TRANSITION')
    v=deepcopy(d);v['transitions'].append({'id':'return','from':'complex','to':'confusion','label':'Reassess'});accept(sid,'authored-cycle',v,c)

    # Same closed roles, different assignment authority.
    sid='growth-share-matrix';p=profiles[sid];d,c=example(sid)
    for equality, expected in [('high','star'),('low','low-share-low-growth')]:
        ctx={**c,'thresholdEquality':equality}
        observation={'id':'equality','relativeMarketShare':ctx['shareThreshold'],'marketGrowthRate':ctx['growthThreshold']}
        witness(sid,'raw-equality-'+equality,lambda: growth_projection(p,[observation],ctx)[expected]==[observation])
        wrong={k:[] for k in d};wrong['cash-cow']=[observation]
        semantic_reject(sid,'wrong-assignment-'+equality,wrong,ctx,'REGION_ASSIGNMENT')
    x=c['shareThreshold'];y=c['growthThreshold']
    vals=[{'id':str(i),'relativeMarketShare':a,'marketGrowthRate':b} for i,(a,b) in enumerate([(nextafter(x,-inf),nextafter(y,-inf)),(nextafter(x,inf),nextafter(y,-inf)),(nextafter(x,-inf),nextafter(y,inf)),(nextafter(x,inf),nextafter(y,inf))])]
    witness(sid,'four-near-threshold-quadrants',lambda: {k:[v['id'] for v in x] for k,x in growth_projection(p,vals,c).items()}=={'star':['3'],'question-mark':['2'],'cash-cow':['1'],'low-share-low-growth':['0']})
    witness(sid,'empty-observation-list-explicit-slots',lambda: growth_projection(p,[],c)=={k:[] for k in d})
    reject_witness(sid,'duplicate-source-id',lambda: growth_projection(p,[vals[0],{**vals[1],'id':vals[0]['id']}],c),'DUPLICATE_ENTRY_ID')
    v=deepcopy(d);v['star'][0]['relativeMarketShare']=-1;schema_reject(sid,'negative-share',v,c)
    v=deepcopy(d);v['star'][0]['marketGrowthRate']=float('nan');semantic_reject(sid,'nonfinite-growth',v,c,'NONFINITE_NUMBER')
    v=deepcopy(d);del v['low-share-low-growth'];schema_reject(sid,'missing-region',v,c)
    observation={'id':'zero-share','relativeMarketShare':0,'marketGrowthRate':-.25}
    witness(sid,'signed-growth-zero-share',lambda: growth_projection(p,[observation],c)['low-share-low-growth']==[observation])
    semantic_reject(sid,'nonfinite-threshold',d,{**c,'growthThreshold':float('inf')},'NONFINITE_NUMBER')

    # Algebraic role domain; independent reference inversion and round-trip.
    sid='venn-membership-regions';p=profiles[sid];d,c=example(sid)
    for sets in (['a','b'],['a','b','c']):
        ctx={**c,'sets':sets}
        regions=venn_regions(sets)
        exact={r:i for i,r in enumerate(regions)}
        counts=[{'included':sorted(r),'count':exact[r]} for r in regions]
        accept(sid,f'exact-domain-{len(sets)}',counts,ctx)
        inclusive=[{'included':sorted(r),'count':sum(n for sup,n in exact.items() if r<=sup)} for r in regions]
        witness(sid,f'inclusive-roundtrip-{len(sets)}',lambda: inclusive_to_exact(p,inclusive,ctx,'inclusive-intersection-counts')==counts)
        reordered=[{**a,'included':list(reversed(a['included']))} for a in reversed(counts)]
        accept(sid,f'unordered-identities-{len(sets)}',reordered,ctx)
    v=deepcopy(d);v[0]['included']=['Z'];semantic_reject(sid,'unknown-set',v,c,'UNKNOWN_SET')
    v=deepcopy(d);v[-1]=deepcopy(v[0]);semantic_reject(sid,'duplicate-region',v,c,'DUPLICATE_COMBINATION')
    v=deepcopy(d);v[0]['included']=[];schema_reject(sid,'outside-union',v,c)
    schema_reject(sid,'four-sets-unsupported',d,{**c,'sets':['A','B','C','D']})
    reject_witness(sid,'ambiguous-upstream-counts',lambda: inclusive_to_exact(p,d,c,'unknown'),'UNKNOWN_COUNT_CONVENTION')
    v=deepcopy(d);v[0]['count']=0;v[-1]['count']=10
    reject_witness(sid,'inconsistent-inclusive-counts',lambda: inclusive_to_exact(p,v,c,'inclusive-intersection-counts'),'INCONSISTENT_INCLUSIVE_COUNTS')
    ctx={**c,'sets':['A','B','C']};v=[{'included':sorted(r),'count':0} for r in venn_regions(ctx['sets'])][:-1]
    semantic_reject(sid,'incomplete-three-set-lattice',v,ctx,'INCOMPLETE_MEMBERSHIP_DOMAIN')
    v=[{'included':sorted(r),'count':{1:5,2:4,3:1}[len(r)]} for r in venn_regions(ctx['sets'])]
    reject_witness(sid,'pairwise-monotone-but-impossible-three-set-lattice',lambda: inclusive_to_exact(p,v,ctx,'inclusive-intersection-counts'),'INCONSISTENT_INCLUSIVE_COUNTS')

    sid='wardley-map';d,c=example(sid)
    v={**d,'components':[],'dependencies':[],'evolutions':[]};accept(sid,'anchor-only',v,c)
    v=deepcopy(d);v['dependencies'].append({'id':'cycle','consumer':'storage','provider':'catalog'});accept(sid,'cycle-not-implicitly-forbidden',v,c)
    v=deepcopy(d);v['components'][0]['visibility']=0;v['components'][0]['evolution']=0;v['evolutions'][0]['targetEvolution']=1;accept(sid,'coordinate-endpoints',v,c)
    witness(sid,'stage-boundary-next-stage',lambda: [stage(x,c['stageBreaks']) for x in [0,*c['stageBreaks'],1]]==['genesis','custom-built','product','commodity','commodity'])
    v=deepcopy(d);v['components'][0]['visibility']=1.01;schema_reject(sid,'coordinate-outside-domain',v,c)
    v=deepcopy(d);v['anchors']=[];schema_reject(sid,'missing-anchor',v,c)
    v={**d,'pipelines':[]};schema_reject(sid,'pipeline-held',v,c)
    semantic_reject(sid,'nonmonotone-stage-breaks',d,{**c,'stageBreaks':[.5,.25,.75]},'STAGE_BREAK_ORDER')
    v=deepcopy(d);v['components'][0]['id']=v['anchors'][0]['id'];semantic_reject(sid,'duplicate-node',v,c,'DUPLICATE_NODE_ID')
    v=deepcopy(d);v['dependencies'][0]['provider']='absent';semantic_reject(sid,'unknown-provider',v,c,'UNKNOWN_NODE')
    v=deepcopy(d);v['dependencies'][0]['provider']='reader';semantic_reject(sid,'anchor-provider',v,c,'ANCHOR_AS_PROVIDER')
    v=deepcopy(d);v['dependencies'].append({'id':'dup','consumer':'reader','provider':'catalog'});semantic_reject(sid,'duplicate-pair',v,c,'DUPLICATE_DEPENDENCY_PAIR')
    v=deepcopy(d);v['dependencies'][1]['provider']='catalog';semantic_reject(sid,'self-dependency',v,c,'SELF_DEPENDENCY')
    v=deepcopy(d);v['evolutions'][0]['component']='reader';semantic_reject(sid,'anchor-evolution',v,c,'UNKNOWN_EVOLUTION_COMPONENT')
    v=deepcopy(d);v['evolutions'][0]['targetEvolution']=v['components'][0]['evolution'];semantic_reject(sid,'nonforward-evolution',v,c,'NONFORWARD_EVOLUTION')
    v=deepcopy(d);v['evolutions'].append(deepcopy(v['evolutions'][0]));semantic_reject(sid,'duplicate-evolution',v,c,'DUPLICATE_EVOLUTION')
    v=deepcopy(d);v['dependencies'][1]['id']=v['dependencies'][0]['id'];semantic_reject(sid,'duplicate-dependency-id',v,c,'DUPLICATE_DEPENDENCY_ID')
    v=deepcopy(d);v['components'][0]['evolution']=float('nan');semantic_reject(sid,'nonfinite-coordinate',v,c,'NONFINITE_NUMBER')
    semantic_reject(sid,'equal-stage-breaks',d,{**c,'stageBreaks':[.25,.25,.75]},'STAGE_BREAK_ORDER')

    sid='sequence-interaction';d,c=example(sid)
    v={'participants':d['participants'][:1],'events':[]};accept(sid,'declared-empty-interaction',v,c)
    v['events']=[{'id':'self','kind':'message','from':'client','to':'client','messageKind':'signal','label':'Local event'}];accept(sid,'self-message',v,c)
    v=deepcopy(d);v['events'][2]['branches'][0]['events']=[];accept(sid,'empty-alt-branch',v,c)
    start={'id':'local-start','kind':'activation-start','participant':'service','activation':'local'}
    end={'id':'local-end','kind':'activation-end','participant':'service','activation':'local'}
    v=deepcopy(d);v['events'][2]['branches'][0]['events']=[{'id':'loop','kind':'fragment','operator':'loop','branches':[{'label':'retry','events':[start,end]}]}];accept(sid,'nested-balanced-branch',v,c)
    v=deepcopy(d);v['events'][2]['operator']='parallel';schema_reject(sid,'parallel-held',v,c)
    v=deepcopy(d);v['participants']=[];schema_reject(sid,'missing-participants',v,c)
    v=deepcopy(d);v['participants'][1]['id']='client';semantic_reject(sid,'duplicate-participant',v,c,'DUPLICATE_PARTICIPANT')
    v=deepcopy(d);v['events'][0]['to']='unknown';semantic_reject(sid,'dangling-message',v,c,'UNKNOWN_PARTICIPANT')
    v=deepcopy(d);v['events'][2]['branches'][1]['events'][0]['id']='m2';semantic_reject(sid,'duplicate-event-across-branches',v,c,'DUPLICATE_EVENT_ID')
    v=deepcopy(d);v['events'][2]['branches'].pop();semantic_reject(sid,'one-alt-branch',v,c,'FRAGMENT_BRANCH_COUNT')
    v=deepcopy(d);v['events'][2]['operator']='opt';semantic_reject(sid,'two-opt-branches',v,c,'FRAGMENT_BRANCH_COUNT')
    v=deepcopy(d);v['events'][2]['branches'][1]['label']=v['events'][2]['branches'][0]['label'];semantic_reject(sid,'duplicate-branch-label',v,c,'DUPLICATE_BRANCH_LABEL')
    v=deepcopy(d);v['events'].pop();semantic_reject(sid,'unclosed-root-activation',v,c,'UNCLOSED_ACTIVATION')
    v=deepcopy(d);v['events'][-1]['activation']='wrong';semantic_reject(sid,'incorrect-close',v,c,'ACTIVATION_STACK_MISMATCH')
    v=deepcopy(d);v['events'][2]['branches'][0]['events'].append(start);semantic_reject(sid,'branch-leaks-activation',v,c,'FRAGMENT_ACTIVATION_IMBALANCE')
    v=deepcopy(d);v['events'][2]['branches'][0]['events'].append({'id':'bad-close','kind':'activation-end','participant':'service','activation':'act1'});semantic_reject(sid,'branch-closes-inherited',v,c,'BRANCH_CLOSES_INHERITED_ACTIVATION')
    v=deepcopy(d);v['events'][2]['branches'][0]['events'].extend([start,end]);v['events'][2]['branches'][1]['events'].extend([{**start,'id':'other-start'},{**end,'id':'other-end'}]);semantic_reject(sid,'duplicate-activation-across-branches',v,c,'DUPLICATE_ACTIVATION_ID')
    v=deepcopy(d);v['events'].insert(1,{'id':'note','kind':'note','participants':['client','service'],'text':'A shared note'});accept(sid,'note-references-declared-participants',v,c)
    v['events'][1]['participants']=['unknown'];semantic_reject(sid,'dangling-note',v,c,'UNKNOWN_PARTICIPANT')
    v=deepcopy(d);v['events'].insert(2,start);v['events'].append(end);semantic_reject(sid,'non-lifo-close',v,c,'ACTIVATION_STACK_MISMATCH')

    sid='packet-layout';p=profiles[sid];d,c=example(sid)
    v={'fields':list(reversed(d['fields']))};accept(sid,'input-order-not-offset-order',v,c)
    v={'fields':[{'id':'single','label':'Data','offset':0,'width':1,'kind':'data'}]};accept(sid,'single-bit',v,{**c,'totalBits':1})
    v={'fields':[{'id':str(i),'label':'Bit','offset':i,'width':1,'kind':'data'} for i in range(2000)]};accept(sid,'2000-variable-fields',v,{**c,'totalBits':2000})
    for width in (1,7,16,32,64):
        def reconstruct():
            segments=packet_wrap(p,d,c,width)
            expected={f['id']:list(range(f['offset'],f['offset']+f['width'])) for f in d['fields']}
            actual={k:[] for k in expected}
            for ident,row,col,start,stop in segments:
                if row*width+col!=start or not 0<=col<width or stop<=start or stop>(row+1)*width:
                    return False
                actual[ident].extend(range(start,stop))
            return actual==expected and packet_wrap(p,{'fields':list(reversed(d['fields']))},c,width)==segments
        witness(sid,f'wrap-{width}-preserves-exact-domain',reconstruct)
    v=deepcopy(d);v['fields'][0]['width']=0;schema_reject(sid,'zero-width',v,c)
    v=deepcopy(d);v['fields'][0]['offset']=-1;schema_reject(sid,'negative-offset',v,c)
    v=deepcopy(d);v['fields'][0]['width']=6;semantic_reject(sid,'overlap',v,c,'FIELD_OVERLAP')
    v=deepcopy(d);v['fields'].pop(1);semantic_reject(sid,'undeclared-gap',v,c,'UNCOVERED_BITS')
    v=deepcopy(d);v['fields'][-1]['width']=5;semantic_reject(sid,'past-frame',v,c,'FIELD_OUT_OF_RANGE')
    v=deepcopy(d);v['fields'][-1]['width']=3;semantic_reject(sid,'trailing-gap',v,c,'UNCOVERED_BITS')
    v=deepcopy(d);v['fields'][-1]['id']='header';semantic_reject(sid,'duplicate-field',v,c,'DUPLICATE_FIELD_ID')
    reject_witness(sid,'zero-row-width',lambda: packet_wrap(p,d,c,0),'minimum')

    # Negative dispatch controls: another named profile's original data AND
    # context must not be silently admitted by this profile. Not a classifier.
    for sid in profiles:
        for other in profiles:
            if sid != other:
                d,c=example(other);schema_reject(sid,'foreign-'+other,d,c,'cross-profile-negative')

    counts=Counter(r['kind'] for r in results)
    by_profile={sid:dict(Counter(r['kind'] for r in results if r['profile']==sid)) for sid in profiles}
    report=dict(status='PASS_X02_BOUNDED_ROLE_CONTRACTS',baseline=registry['baseCommit'],profiles=len(profiles),galleryEvidence=evidence_count,galleryMechanismNeighbors=neighbor_count,plotSpecimens=len(specimen_ids),counts=dict(counts),totalCases=len(results),byProfile=by_profile,productionAdmitted=0,renderingExecuted=False,sourceAdaptersImplemented=False,layoutSolverImplemented=False,storyBoardIncluded=False,cases=results)
    print(json.dumps(report,indent=2,ensure_ascii=False))


if __name__ == '__main__':
    main()
