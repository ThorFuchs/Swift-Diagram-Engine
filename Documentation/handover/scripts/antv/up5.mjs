import { createEngine } from './engine.mjs';
const r = createEngine();
const mk = (labels, data={x1:'A',x2:'B',y1:20,y2:20,t:'+100%'}) => ({ type:'view', data:[{x:'A',y:10},{x:'B',y:20}], children:[{type:'interval',encode:{x:'x',y:'y'}},{type:'connector',data:[data],encode:{x:['x1','x2'],y:['y1','y2']},labels}]});
for (const l of [[{text:'t',position:'top'}],[{text:'+100%',position:'top'}],[{text:'t'}]]) { const o = await r(mk(l)); console.log(JSON.stringify(l), o.failure); }
