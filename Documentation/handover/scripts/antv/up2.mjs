import fs from 'node:fs';
import { createEngine } from './engine.mjs';
const r = createEngine();
const tree = (o={}) => ({ name:'root', children:[{name:'a', children:[{name:'a1'},{name:'a2'}]},{name:'b'}], ...o });
const leaf = { name:'root', children:[{name:'a',children:[{name:'a1',value:2},{name:'a2',value:3}]},{name:'b',value:4}] };
const T = {
 partNoParent: { type:'partition', data:[leaf], encode:{value:'value', name:'name'} },
 partParent: { type:'partition', data:[{name:'root',value:9,children:[{name:'a',value:5,children:[{name:'a1',value:2},{name:'a2',value:3}]},{name:'b',value:4}]}], encode:{value:'value', name:'name'} },
 treeOwnCoord: { type:'tree', coordinate:{transform:[{type:'transpose'}]}, data:{value:tree()} },
 treeViewCoord: { type:'view', coordinate:{transform:[{type:'transpose'}]}, children:[{ type:'tree', data:{value:tree()} }] },
 treeNoCoord: { type:'tree', data:{value:tree()} },
 treePolarView: { type:'view', coordinate:{type:'polar'}, children:[{ type:'tree', data:{value:tree()} }] },
 kdeInt: { type:'density', data:{type:'inline', value:[{g:'a',v:1},{g:'a',v:2},{g:'a',v:2.5},{g:'b',v:3},{g:'b',v:4}], transform:[{type:'kde', field:'v', groupBy:['g'], size:20, width:3}]}, encode:{x:'g', y:'y', size:'size', color:'g'} },
 kdeFrac: { type:'density', data:{type:'inline', value:[{g:'a',v:1},{g:'a',v:2},{g:'a',v:2.5},{g:'b',v:3},{g:'b',v:4}], transform:[{type:'kde', field:'v', groupBy:['g'], size:20, width:2.5}]}, encode:{x:'g', y:'y', size:'size', color:'g'} },
 forceNoInset: { type:'forceGraph', data:{ value:{ nodes:[{id:'a',g:'x'},{id:'b',g:'y'},{id:'c',g:'x'},{id:'d',g:'y'}], links:[{source:'a',target:'b'},{source:'b',target:'c'},{source:'c',target:'d'}] } }, encode:{nodeColor:'g'} },
 link: { type:'link', data:[{x:1,y:1,x1:2,y1:2}], encode:{x:['x','x1'],y:['y','y1']} },
 vector: { type:'vector', data:[{x:1,y:1,r:30,l:20},{x:2,y:2,r:60,l:30}], encode:{x:'x',y:'y',rotate:'r',size:'l'} },
};
fs.mkdirSync('up',{recursive:true});
for (const [k,s] of Object.entries(T)) { const o = await r(s, {width:400,height:300});
  if (o.svg) fs.writeFileSync(`up/${k}.svg`, o.svg);
  const strokes = o.svg ? [...new Set([...o.svg.matchAll(/<path[^>]*>/g)].map(m=>m[0]).filter(p=>!/fill="none"[^>]*stroke/.test(p)||1).map(p=>(p.match(/stroke="[^"]*"/)||['nostroke'])[0]))].join(' ') : '';
  console.log('##', k, o.failure || 'ok', strokes.slice(0,200)); }
