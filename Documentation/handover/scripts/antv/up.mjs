import { createEngine } from './engine.mjs';
const r = createEngine();
const bars = (y, extra={}) => Object.assign({ type:'interval', data:[{a:'A',b:3},{a:'B',b:5}], encode:{x:'a',y} }, extra);
const T = {
 negPrec: { type:'text', data:[{a:'A',b:3}], encode:{x:'a',y:'b',text:'{-a.b}'} },
 negPrec2: { type:'text', data:[{a:'A',b:3}], encode:{x:'a',y:'b',text:'{String(-a.b)}'} },
 negPrec3: { type:'text', data:[{a:'A',b:3}], encode:{x:'a',y:'b',text:"{'v' + (-a.b)}"} },
 method: { type:'text', data:[{a:'A',b:3.14159}], encode:{x:'a',y:'b',text:'{a.b.toFixed(1)}'} },
 math: bars('{Math.max(a.b, 4)}'),
 tickFilter: bars('b', { axis:{ y:{ tickFilter:'{(d, i) => i % 2 === 0}' } } }),
 tickFilter2: bars('b', { axis:{ y:{ tickFilter:'{i % 2 === 0}' } } }),
 labelFormatter: bars('b', { axis:{ y:{ labelFormatter:"{a + ' kg'}" } } }),
 treePolar: { type:'tree', coordinate:{type:'polar'}, data:{ value:{ name:'r', children:[{name:'a'},{name:'b',children:[{name:'c'}]}] } } },
 treeTranspose: { type:'tree', coordinate:{transform:[{type:'transpose'}]}, data:{ value:{ name:'r', children:[{name:'a'},{name:'b',children:[{name:'c'}]}] } }, encode:{} },
 link: { type:'link', data:[{x:1,y:1,x1:2,y1:2}], encode:{x:['x','x1'],y:['y','y1']} },
 vector: { type:'vector', data:[{x:1,y:1,r:0.5,l:20},{x:2,y:2,r:1,l:30}], encode:{x:'x',y:'y',rotate:'r',size:'l'} },
 partition: { type:'partition', data:{ value:{ name:'r', children:[{name:'a',value:3},{name:'b',children:[{name:'c',value:2}]}] } }, encode:{value:'value'} },
 partitionFull: { type:'partition', data:{ value:{ name:'r', value:5, children:[{name:'a',value:3},{name:'b',value:2,children:[{name:'c',value:2}]}] } }, encode:{value:'value'} },
 kde: { type:'density', data:{type:'inline', value:[{g:'a',v:1},{g:'a',v:2},{g:'a',v:2.5},{g:'b',v:3},{g:'b',v:4}], transform:[{type:'kde', field:'v', groupBy:['g'], size:20}]}, encode:{x:'g', y:'y', size:'size', series:'g', color:'g'}, coordinate:{transform:[]}, style:{} },
 kdeWidth: { type:'density', data:{type:'inline', value:[{g:'a',v:1},{g:'a',v:2},{g:'a',v:2.5},{g:'b',v:3},{g:'b',v:4}], transform:[{type:'kde', field:'v', groupBy:['g'], size:20, bandwidth:0.5}]}, encode:{x:'g', y:'y', size:'size', series:'g', color:'g'} },
 force: { type:'forceGraph', data:{ value:{ nodes:[{id:'a',g:'x'},{id:'b',g:'y'},{id:'c',g:'x'}], links:[{source:'a',target:'b'},{source:'b',target:'c'}] } }, encode:{color:'g'} },
 forceInset: { type:'forceGraph', insetLeft: 40, data:{ value:{ nodes:[{id:'a',g:'x'},{id:'b',g:'y'},{id:'c',g:'x'}], links:[{source:'a',target:'b'},{source:'b',target:'c'}] } }, encode:{color:'g'} },
 connTop: { type:'view', data:[{x:'A',y:10},{x:'B',y:20}], children:[{type:'interval',encode:{x:'x',y:'y'}},{type:'connector',data:[{x1:'A',x2:'B',y1:20,y2:20}],encode:{x:['x1','x2'],y:['y1','y2']},labels:[{text:'+100%',position:'top'}]}]},
 connMarker: { type:'view', data:[{x:'A',y:10},{x:'B',y:20}], children:[{type:'interval',encode:{x:'x',y:'y'}},{type:'connector',data:[{x1:'A',x2:'B',y1:20,y2:20}],encode:{x:['x1','x2'],y:['y1','y2']},style:{endMarkerSize:12,endMarkerFill:'#F00'}}]},
};
const only = process.argv[2];
for (const [k,s] of Object.entries(T)) { if (only && k!==only) continue; const o = await r(s); 
  const texts = o.svg ? [...o.svg.matchAll(/>([^<>]+)</g)].map(m=>m[1]).filter(t=>t.trim()).slice(0,12) : [];
  console.log('##', k, o.failure || 'ok', o.svg ? `paths=${(o.svg.match(/<path/g)||[]).length}` : '', JSON.stringify(texts).slice(0,300)); }
