import { createEngine } from './engine.mjs';
const r = createEngine();
const leg = { type:'point', data:[{a:1,b:3,c:1},{a:2,b:4,c:5}], encode:{x:'a',y:'b',color:'c'}, legend:{color:{title:'Heat'}} };
const d = (await r(leg,{theme:'dark'})).svg; console.log(d.includes('rgba(44,53,66,1)'), d.includes('rgba(255,255,255,1)'));
const badge = { type:'text', data:[{a:'A',b:3}], encode:{x:'a',y:'b',text:'a'}, style:{shape:'badge'}}; const b = await r(badge); console.log(b.failure, b.svg?.length);
const conn = {"type": "view", "data": [{"x": "A", "y": 10}, {"x": "B", "y": 20}], "children": [{"type": "interval", "encode": {"x": "x", "y": "y"}}, {"type": "connector", "data": [{"x1": "A", "x2": "B", "y1": 10, "y2": 20}], "encode": {"x": ["x1", "x2"], "y": ["y1", "y2"]}, "labels": [{"text": "+100%"}]}]};
const c = await r(conn); console.log(c.failure, c.svg.includes('+100%'));
