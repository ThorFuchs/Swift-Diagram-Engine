import { createEngine } from './engine.mjs';
const r = createEngine();
const base = (style) => ({ type:'view', data:[{x:'A',y:10},{x:'B',y:20}], children:[{type:'interval',encode:{x:'x',y:'y'}},{type:'connector',data:[{x1:'A',x2:'B',y1:20,y2:20}],encode:{x:['x1','x2'],y:['y1','y2']},style}]});
for (const st of [{}, {endMarkerSize:12,endMarkerFill:'#F00'}, {endMarker:{size:12}}]) { const o = await r(base(st)); console.log(JSON.stringify(st), o.failure, (o.svg.match(/<path[^>]*path-marker[^>]*>/)||[''])[0].replace(/id="[^"]*"/,'')); }
const t = await r({ type:'view', data:[{x:'A',y:10},{x:'B',y:20}], children:[{type:'interval',encode:{x:'x',y:'y'}},{type:'connector',data:[{x1:'A',x2:'B',y1:20,y2:20}],encode:{x:['x1','x2'],y:['y1','y2']},labels:[{text:'+100%',position:'top'}]}]});
console.log(t.failure);
