import { createEngine } from './engine.mjs';
const r = createEngine();
const specs = {
 connector: { type: 'view', data: [{a:'A',b:3},{a:'B',b:5}], children: [{type:'interval', encode:{x:'a',y:'b'}}, {type:'connector', data:[{x1:'A',x2:'B'}], encode:{x:'x1',x2:'x2'}}]},
 badge: { type:'text', data:[{a:'A',b:3}], encode:{x:'a',y:'b',text:'a'}, style:{shape:'badge'}},
 arrow: { type:'link', data:[{x:1,y:1,x1:2,y1:2}], encode:{x:['x','x1'],y:['y','y1']}, style:{shape:'arrow'} },
 math: { type:'interval', data:[{a:'A',b:3}], encode:{x:'a',y:'{Math.max(a.b,1)}'} },
};
for (const [k,s] of Object.entries(specs)) { const o = await r(s); console.log(k, o.failure, o.svg?.length, o.asyncErrors, o.messages); }
