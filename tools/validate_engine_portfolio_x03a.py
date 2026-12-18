#!/usr/bin/env python3
"""Check portfolio completeness against the frozen X01/X02 contracts."""
import csv
import json
import re
from collections import Counter
from pathlib import Path
from validate_catalog import read_yaml

ROOT=Path(__file__).resolve().parents[1]
def need(ok, message):
    if not ok:
        raise AssertionError(message)

p=read_yaml(ROOT/'catalog/architecture/engine-portfolio-x03a.yaml')
sources=json.loads((ROOT/p['sourceLock']).read_text())
g=json.loads((ROOT/p['gallerySourceLock']).read_text())['gallery']
e={r['id']:r for r in p['engines']}
need(len(e)==len(p['engines'])==11,'explicit portfolio size/identity')
need(set(e)=={'plot','vega-lite','echarts','antv-g2','mermaid','plantuml','graphviz','temporal-graphics','cartography','katex','penrose'},'named portfolio completeness')
need(p['status']=='architecture-inventory-not-admission','status')
need(p['baseCommit']=='0fadfb3fd4d04d2e80649bdfb5375250f1cd6b19','X02 base')
refs={(r['repo'],r['path'],r['commit']):r['blob'] for r in sources}
need(len(refs)==len(sources),'source identity')
need(all(re.fullmatch('[0-9a-f]{40}',r['commit']) and re.fullmatch('[0-9a-f]{40}',r['blob']) for r in sources),'source pin format')
for r in p['engines']:
    if r['repository']:
        need(any(repo==r['repository'] and path=='README.md' for repo,path,_ in refs),'missing README source pin '+r['id'])
    if r.get('gallery'):
        gid=r['gallery']['engineId']
        need(r['gallery']['examples']==g['manifestCatalogs'][gid]['examples'],'gallery manifest count: '+gid)
        with (ROOT/'catalog/external/diagram-gallery'/f'{gid}.tsv').open() as f:
            need(len(list(csv.DictReader(f,delimiter='\t')))==r['gallery']['examples'],'gallery rows '+gid)
gallery={r['gallery']['engineId']:r['gallery']['examples'] for r in e.values() if r['gallery']}
need(len(gallery)==sum(r['gallery'] is not None for r in e.values())==7,'one-to-one Gallery mapping')
need(set(gallery)==set(g['manifestCatalogs']) and sum(gallery.values())==g['examples']==501,'complete Gallery scope')
need(Counter(r['lifecycle'] for r in e.values())=={'existing-package':7,'catalogue-candidate':1,'implementation-candidate':1,'planned':1,'deliberately-deferred':1},'lifecycle partition')
router=next(r for r in p['infrastructure'] if r['id']=='swift-diagrams')
linked={r['id'] for r in e.values() if r['technicalDispatch'].startswith('linked')}
need(linked==set(router['currentManifestState']['linked'])=={'mermaid','vega-lite','echarts','antv-g2','graphviz'},'pinned active links')
need({r['id'] for r in e.values() if r['technicalDispatch']=='linked-macos-ios'}==set(router['currentManifestState']['macosIosOnly'])=={'antv-g2','graphviz'},'platform-limited links')
need(router['currentManifestState']['conditionalNotLinked']==['plantuml'] and e['plantuml']['technicalDispatch']=='conditional-adapter-not-linked','PlantUML boundary')
need(any(r['repo']==router['repository'] and r['path']=='Package.swift' for r in sources),'router manifest source')
need(e['katex']['lane']=='adjacent-specialist-notation' and e['katex']['technicalDispatch']=='separate-notation-path','KaTeX distinction')
need(e['penrose']['lifecycle']=='deliberately-deferred' and e['penrose']['technicalDispatch']=='excluded','Penrose defer')
need(e['cartography']['repository'] is None and e['cartography']['package'] is None and e['cartography']['datasets']['selectedVersion'] is None and e['cartography']['datasets']['datasetHashes'] is None,'Cartography not provisioned')
need(e['cartography']['datasets']['name']=='Natural Earth','dataset identity')
t=e['temporal-graphics']['catalogue']
need(t['designProfiles']==31 and t['atlasSpecimens']==40 and t['nativeFirstSliceProfiles']==['calendar.month-grid','calendar.month-folio'] and len(t['clockDesignProfiles'])==4,'temporal bounded state')
need(any(r['repo']==e['temporal-graphics']['repository'] and r['path']==t['source'] for r in sources),'Temporal source pin')
plot=e['plot']['catalogue']
need(len(list((ROOT/plot['source']).rglob('*.yaml')))==plot['specimens']==143,'Plot specimen count')
with (ROOT/'catalog/ontology/specimen-bindings-r3a1.tsv').open() as f:
    rows=list(csv.DictReader(f,delimiter='\t'))
need(len(rows)==143 and len({r['primary_model'] for r in rows})==plot['semanticModels']==10 and len({r['legacy_family'] for r in rows})==plot['stableFamilies']==60,'Plot binding scope')
need(set(x['id'] for x in p['infrastructure'])=={'swift-diagrams','vector-kit','diagram-gallery'},'infrastructure boundary')
need(not set(x['id'] for x in p['infrastructure'])&set(e),'infrastructure not engine')
print(json.dumps(dict(status='PASS_X03A_ENGINE_PORTFOLIO',engineEntries=len(e),galleryEngines=len(gallery),galleryExamples=sum(gallery.values()),linkedLanguageEngines=len(linked),conditionalNotLinked=1,existingGalleryPackages=7,plotCatalogues=1,temporalImplementationCandidates=1,plannedCartography=1,deferredPenrose=1,plotSpecimens=143,sourcePins=len(sources),productionAdmitted=0,runtimeVerification=False),indent=2))
