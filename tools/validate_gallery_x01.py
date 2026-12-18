#!/usr/bin/env python3
"""Verify frozen X01 sidecar invariants; no engine/network execution."""
import csv, json, pathlib, re
from collections import Counter, defaultdict
ROOT=pathlib.Path(__file__).resolve().parents[1]
D=ROOT/'catalog/external/diagram-gallery'
L=json.loads((D/'source-lock.json').read_text())
models={'keyed-measures','sample-populations','multivariate-observations','indexed-series','indexed-grids','role-structured','trees','graphs','geography','fields'}
extra={'cross-model-composition','presentation-technique','outside-scope'}
role={'none','typed-relations','profile-typed-open','framework-fixed','framework-fixed-axis','rule-derived','declared-domain'}
specimens={r['specimen_id']:r['primary_model'] for r in csv.DictReader((ROOT/'catalog/ontology/specimen-bindings-r3a1.tsv').open(),delimiter='\t')}
assert len(specimens)==L['plotSpecimens']==143
keys=set(); tiers=defaultdict(set); counts=Counter(); rc=Counter(); neighbors=set(); overlap=0
for engine, meta in L['gallery']['manifestCatalogs'].items():
    rows=list(csv.DictReader((D/(engine+'.tsv')).open(),delimiter='\t'))
    assert len(rows)==meta['examples']
    assert re.fullmatch('[0-9a-f]{40}',meta['manifestBlob'])
    for row in rows:
        k=(engine,row['example'])
        assert k not in keys and row['example'].startswith(row['gallery_type']+'/')
        keys.add(k)
        assert row['tier'] in {'simple','advanced','showcase'}
        assert row['tier'] not in tiers[engine,row['gallery_type']]
        tiers[engine,row['gallery_type']].add(row['tier'])
        assert re.fullmatch('[0-9a-f]{40}',row['source_blob_sha'])
        m=row['primary_model']; p=row['role_contract']; f=row['profile_candidate']
        assert m in models|extra and p in role and f and row['observation'] and row['source_signature'] and row['classification_basis']
        if m=='role-structured':
            assert p in {'profile-typed-open','framework-fixed','framework-fixed-axis','rule-derived'}
        else:
            assert p not in {'profile-typed-open','framework-fixed','framework-fixed-axis','rule-derived'}
        if p=='typed-relations': assert m in {'graphs','trees','indexed-series'}
        if row['plot_neighbor']:
            assert specimens[row['plot_neighbor']]==m and row['plot_neighbor']==f
            overlap+=1;neighbors.add(f)
        counts[m]+=1;rc[p]+=1
assert len(keys)==L['gallery']['examples']==501
assert len(tiers)==L['gallery']['engineTypes']==167
assert all(t=={'simple','advanced','showcase'} for t in tiers.values())
assert counts==Counter({'keyed-measures':52,'sample-populations':23,'multivariate-observations':35,'indexed-series':64,'indexed-grids':18,'role-structured':40,'trees':53,'graphs':125,'geography':3,'fields':8,'cross-model-composition':14,'presentation-technique':7,'outside-scope':59})
assert rc['typed-relations']==100 and rc['framework-fixed']==3 and rc['framework-fixed-axis']==3 and rc['rule-derived']==3
assert overlap==166 and len(neighbors)==54
assert len(list((ROOT/'catalog/specimens').rglob('*.yaml')))==143
print(f'GALLERY_X01_PASS examples={len(keys)} types={len(tiers)} plotSpecimens={len(specimens)} roleStructured={counts["role-structured"]} typedRelations={rc["typed-relations"]} plotNeighbors={overlap}/{len(neighbors)}')
