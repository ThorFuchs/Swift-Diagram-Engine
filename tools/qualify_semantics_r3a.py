#!/usr/bin/env python3
"""R3A prototype: selected cross-record predicates on normalized examples.

Not a general chart admission engine, recipe compiler, or Plot execution.
All adversarial fixtures must pass the existing JSON Schemas first.
"""
from collections import defaultdict, Counter, deque
from copy import deepcopy
from math import isclose, floor, fsum, isfinite
import csv
import json
from pathlib import Path
from validate_catalog import read_yaml, schema_validate, require

ROOT = Path(__file__).resolve().parents[1]
# Prototype policy only; tolerance must become a typed input/authority later.
TOL = 1e-9

def close(a,b):
    return isclose(a,b,abs_tol=TOL,rel_tol=0)

def unique(values):
    v=list(values)
    return len(v)==len(set(v))

def increasing(v):
    v=list(v)
    return all(a<b for a,b in zip(v,v[1:]))

def group(rows,key):
    result=defaultdict(list)
    for row in rows:
        result[row[key]].append(row)
    return result

def keys(rows,*fields):
    return [tuple(r[f] for f in fields) for r in rows]

def same_domain(actual,declared):
    return unique(actual) and set(actual)==set(declared)

def evaluate(sid,d,c):
    errors=set()
    def check(test,code):
        if not test: errors.add(code)
    if sid=='numeric-line':
        check(increasing(r['x'] for r in d),'X_ORDER')
    elif sid=='numeric-multiseries-line':
        g=group(d,'series')
        check(set(g)==set(c['seriesOrder']),'SERIES_DOMAIN')
        check(all(len(v)>=2 and increasing(r['x'] for r in v) for v in g.values()),'SERIES_X_ORDER')
    elif sid=='line-with-band':
        check(increasing(r['x'] for r in d),'X_ORDER')
        check(all(r['lower']<=r['center']<=r['upper'] for r in d),'BAND_ORDER')
    elif sid=='ohlc-candlestick':
        # The old context stores a comma-separated illustration, not a calendar contract.
        check(same_domain([r['period'] for r in d],c['sessionOrder'].split(',')) and
              [r['period'] for r in d]==c['sessionOrder'].split(','),'SESSION_ORDER')
        check(all(r['low']<=min(r['open'],r['close'])<=max(r['open'],r['close'])<=r['high'] for r in d),'OHLC_BOUNDS')
    elif sid=='renko-price-chart':
        idx=[r['brick'] for r in d]
        check(all(b==a+1 for a,b in zip(idx,idx[1:])),'BRICK_ORDER')
        try: brick=float(c['brickSize'])
        except (ValueError,TypeError): brick=float('nan')
        check(isfinite(brick) and brick>0 and all(close(abs(r['close']-r['open']),brick) for r in d),'BRICK_SIZE')
        # Reversal rules may allow different offsets. Only this explicitly declared rule is tested.
        if c['reversalRule']=='one-brick illustration':
            check(all(close(a['close'],b['open']) for a,b in zip(d,d[1:])),'BRICK_CONTINUITY')
    elif sid=='categorical-heatmap':
        check(unique(keys(d,'row','column')),'DUPLICATE_CELL')
    elif sid=='temporal-heatmap':
        check(unique(keys(d,'period','slot')),'DUPLICATE_SLOT')
    elif sid=='correlation-matrix':
        check(unique(keys(d,'row','column')),'DUPLICATE_CELL')
        axes={r['row'] for r in d}
        cells={(r['row'],r['column']):r['correlation'] for r in d}
        square=set(cells)=={(x,y) for x in axes for y in axes}
        check(square,'SQUARE_AXES')
        if square:
            check(all(close(cells[x,x],1) for x in axes),'DIAGONAL')
            check(all(close(cells[x,y],cells[y,x]) for x,y in cells),'SYMMETRY')
        # PSD and estimator/population provenance remain separate predicates.
    elif sid=='frequency-sequence-logo':
        check(unique(keys(d,'position','symbol')),'DUPLICATE_SYMBOL')
        check(all(r['symbol'] in c['alphabet'] for r in d),'ALPHABET')
        g=group(d,'position'); pos=sorted(g)
        check(pos[0]==c['indexOrigin'] and all(b==a+1 for a,b in zip(pos,pos[1:])),'POSITION_CONTIGUITY')
        check(all(close(fsum(r['fraction'] for r in v),1) for v in g.values()),'POSITION_MASS')
    elif sid=='ternary-composition':
        check(unique(r['id'] for r in d),'DUPLICATE_MIXTURE')
        check(unique(c[k] for k in ('partA','partB','partC')),'VERTEX_IDENTITY')
        check(all(close(fsum(r[k] for k in ('a','b','c')),1) for r in d),'SIMPLEX_MASS')
    elif sid=='grouped-column':
        actual=keys(d,'category','segment')
        check(unique(actual),'DUPLICATE_PAIR')
        check(set(actual)=={(a,b) for a in c['categoryOrder'] for b in c['segmentOrder']},'CATEGORY_SEGMENT_GRID')
    elif sid=='horizontal-ranked-bar':
        check(same_domain([r['category'] for r in d],c['categoryOrder']),'CATEGORY_DOMAIN')
    elif sid=='cumulative-distribution':
        check(increasing(r['threshold'] for r in d),'THRESHOLD_ORDER')
        check(all(a['fraction']<=b['fraction'] for a,b in zip(d,d[1:])),'CDF_MONOTONICITY')
    elif sid=='raincloud-distribution':
        g=group(d,'kind'); samples=g['sample']; density=g['density']; summary=g['summary']
        check(bool(samples) and unique(r['id'] for r in samples),'SAMPLE_IDENTITY')
        check(len(density)>=2 and increasing(r['x'] for r in density),'DENSITY_GRID')
        check(len(summary)==1,'SUMMARY_CARDINALITY')
        if len(density)>=2 and increasing(r['x'] for r in density):
            integral=fsum((b['x']-a['x'])*(a['density']+b['density'])/2 for a,b in zip(density,density[1:]))
            check(close(integral,1),'DENSITY_MASS')
        if samples:
            v=sorted(r['value'] for r in samples)
            h=c['bandwidth']
            check(all(close(r['density'],fsum(max(1-abs(r['x']-x)/h,0)/h for x in v)/len(v)) for r in density),'KDE_SAMPLE_CONSISTENCY')
            def quantile(p):
                at=(len(v)-1)*p; i=floor(at)
                return v[i]+(at-i)*(v[min(i+1,len(v)-1)]-v[i])
            if len(summary)==1:
                check(all(close(summary[0][q],quantile(p)) for q,p in [('q1',.25),('median',.5),('q3',.75)]),'QUARTILE_CONSISTENCY')
    elif sid=='prepared-sankey':
        g=group(d,'kind'); nodes=g['node']; ribbons=g['ribbon']
        check(bool(nodes) and unique(r['node'] for r in nodes),'NODE_IDENTITY')
        n={r['node']:r for r in nodes}
        check(all(r['x0']<r['x1'] and r['y0']<r['y1'] for r in nodes),'NODE_EXTENT')
        check(bool(ribbons),'EDGE_CARDINALITY')
        incoming=defaultdict(list); outgoing=defaultdict(list); nexts=defaultdict(list); indeg=Counter()
        for edge,p in group(ribbons,'edge').items():
            valid=len(p)==2 and {r['point'] for r in p}=={0,1}
            check(valid,'EDGE_ENDPOINT_CARDINALITY')
            if not valid: continue
            a,b=sorted(p,key=lambda r:r['point'])
            same=all(a[k]==b[k] for k in ('source','target','weight'))
            check(same,'EDGE_ENDPOINT_AGREEMENT')
            if not same: continue
            src,tgt=a['source'],a['target']
            valid=src in n and tgt in n
            check(valid,'EDGE_REFERENCE')
            if not valid: continue
            nexts[src].append(tgt); indeg[tgt]+=1
            for r,node,boundary in [(a,n[src],'x1'),(b,n[tgt],'x0')]:
                check(close(r['upper']-r['lower'],r['weight']),'RIBBON_WIDTH')
                check(close(r['x'],node[boundary]) and node['y0']-TOL<=r['lower']<r['upper']<=node['y1']+TOL,'RIBBON_ATTACHMENT')
            outgoing[src].append(a); incoming[tgt].append(b)
        ready=deque(k for k in n if indeg[k]==0); visited=0
        while ready:
            src=ready.popleft();visited+=1
            for tgt in nexts[src]:
                indeg[tgt]-=1
                if indeg[tgt]==0:ready.append(tgt)
        check(visited==len(n),'GRAPH_CYCLE')
        for k,r in n.items():
            i,o=incoming[k],outgoing[k]
            iw,ow=fsum(x['weight'] for x in i),fsum(x['weight'] for x in o)
            role=r['role']
            check((role=='source' and iw==0 and ow>0) or (role=='sink' and ow==0 and iw>0) or
                  (role=='internal' and iw>0 and ow>0 and close(iw,ow)),'FLOW_BALANCE')
            for side,total in [(i,iw),(o,ow)]:
                sorted_side=sorted(side,key=lambda e:e['lower'])
                check(all(a['upper']<=b['lower']+TOL for a,b in zip(sorted_side,sorted_side[1:])),'RIBBON_OVERLAP')
                if side:check(close(total,r['y1']-r['y0']),'NODE_FLOW_EXTENT')
    else:
        raise ValueError(f'No prototype predicate for {sid}')
    return sorted(errors)

# Each mutation is a distinct schema-valid but semantically invalid counterexample.
# Test entries (data or context edit, expected diagnostic).
CASES={
    'numeric-line':[('d',1,'x',1,'X_ORDER')],
    'numeric-multiseries-line':[('d',1,'x',1,'SERIES_X_ORDER'),('d',0,'series','Unknown','SERIES_DOMAIN')],
    'line-with-band':[('d',0,'lower',5,'BAND_ORDER'),('d',1,'x',0,'X_ORDER')],
    'ohlc-candlestick':[('d',0,'high',11,'OHLC_BOUNDS'),('d',1,'period','D1','SESSION_ORDER')],
    'renko-price-chart':[('d',1,'brick',3,'BRICK_ORDER'),('d',0,'close',13,'BRICK_SIZE'),('c',None,'brickSize','nonsense','BRICK_SIZE')],
    'categorical-heatmap':[('d',1,'column','N','DUPLICATE_CELL')],
    'temporal-heatmap':[('d',1,'slot',1,'DUPLICATE_SLOT')],
    'correlation-matrix':[('d',0,'correlation',.9,'DIAGONAL'),('d',1,'correlation',.6,'SYMMETRY'),('d',1,'column','X','DUPLICATE_CELL')],
    'frequency-sequence-logo':[('d',0,'fraction',.5,'POSITION_MASS'),('d',0,'symbol','Z','ALPHABET'),('d',1,'symbol','I','DUPLICATE_SYMBOL'),('c',None,'indexOrigin',2,'POSITION_CONTIGUITY')],
    'ternary-composition':[('d',0,'c',.3,'SIMPLEX_MASS'),('d',1,'id','M1','DUPLICATE_MIXTURE'),('c',None,'partB','A','VERTEX_IDENTITY')],
    'grouped-column':[('d',0,'segment','Partner','DUPLICATE_PAIR'),('d',0,'category','West','CATEGORY_SEGMENT_GRID')],
    'horizontal-ranked-bar':[('d',2,'category','Research','CATEGORY_DOMAIN')],
    'cumulative-distribution':[('d',2,'fraction',.1,'CDF_MONOTONICITY'),('d',2,'threshold',2,'THRESHOLD_ORDER')],
    'raincloud-distribution':[('d',5,'density',.35,'DENSITY_MASS'),('d',9,'median',.2,'QUARTILE_CONSISTENCY'),('d',0,'id','s2','SAMPLE_IDENTITY'),('d',5,'x',-2,'DENSITY_GRID'),('c',None,'bandwidth',2,'KDE_SAMPLE_CONSISTENCY')],
    'prepared-sankey':[('d',4,'source','Unknown','EDGE_ENDPOINT_AGREEMENT'),('d',4,'upper',5,'RIBBON_WIDTH'),('d',5,'x',.5,'RIBBON_ATTACHMENT'),('d',1,'role','source','FLOW_BALANCE'),('d',8,'lower',3,'RIBBON_OVERLAP'),('d',0,'node','Hub','NODE_IDENTITY'),('d',5,'point',0,'EDGE_ENDPOINT_CARDINALITY')],
}

def main():
    specimens={p.stem:read_yaml(p) for p in (ROOT/'catalog/specimens').rglob('*.yaml')}
    results=[]
    for sid,cases in CASES.items():
        s=specimens[sid];e=s['example'];data=e['data'];context=e['context']
        def structural(d,c):
            schema_validate(s['input']['dataSchema'],d)
            schema_validate(s['input']['contextSchema'],c)
        structural(data,context)
        require(not evaluate(sid,data,context),f'{sid} positive fixture: {evaluate(sid,data,context)}')
        tests=[]
        for scope,i,key,value,expected in cases:
            d,c=deepcopy(data),deepcopy(context)
            if scope=='d':d[i][key]=value
            else:c[key]=value
            structural(d,c)
            errors=evaluate(sid,d,c)
            require(expected in errors,f'{sid}: expected {expected}, got {errors}')
            tests.append(dict(mutation=[scope,i,key,value],expected=expected,observed=errors))
        results.append(dict(specimen=sid,positive='PASS',negative=tests))
    # Extra composite mutation: coherent endpoint identities, but a cycle.
    s=specimens['prepared-sankey']; d=deepcopy(s['example']['data']); c=s['example']['context']
    for r in d:
        if r.get('edge')=='e2':r['target']='Supply'
    schema_validate(s['input']['dataSchema'],d);schema_validate(s['input']['contextSchema'],c)
    errors=evaluate('prepared-sankey',d,c);require('GRAPH_CYCLE' in errors,errors)
    next(r for r in results if r['specimen']=='prepared-sankey')['negative'].append(dict(mutation='e2 target Supply at both endpoints',expected='GRAPH_CYCLE',observed=errors))
    matrix=list(csv.DictReader((ROOT/'catalog/qualification/specimen-review-r3a.tsv').open(),delimiter='\t'))
    require({r['specimen_id'] for r in matrix if r['predicate_status']=='selected-r3a-prototype'}==set(CASES),'prototype coverage mismatch')
    print(json.dumps(dict(status='PASS_SELECTED_PREDICATES',specimens=len(results),positive=len(results),schema_valid_negative=sum(len(r['negative']) for r in results),tolerance=TOL,full_semantic_admission=False,plot_runtime=False,results=results),indent=2))

if __name__=='__main__':main()
