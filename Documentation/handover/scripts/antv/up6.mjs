import { createEngine } from './engine.mjs';
const r = createEngine();
const mk = (d, enc) => ({ type:'view', data:[{x:'A',y:10},{x:'B',y:20}], children:[{type:'interval',encode:{x:'x',y:'y'}},{type:'connector',data:[d],encode:enc,labels:[{text:'c',position:'top'}]}]});
console.log((await r(mk({x1:'A',x2:'B',y1:20,y2:20,c:'+1'},{x:['x1','x2'],y:['y1','y2']}))).failure);
console.log((await r(mk({x1:'A',x2:'B',top:20,c:'+1'},{x:['x1','x2'],y:['top','top']}))).failure);
console.log((await r(mk({x1:'A',x2:'B',m:20,c:'+1'},{x:['x1','x2'],y:['m','m']}))).failure);
