import { createEngine } from './engine.mjs';
const r = createEngine();
const text = { type:'text', data:[{a:'A',b:3,t:'hello'}], encode:{x:'a',y:'b',text:'t'} };
const leg = { type:'point', data:[{a:1,b:3,c:1},{a:2,b:4,c:5}], encode:{x:'a',y:'b',color:'c'}, legend:{color:{title:'Heat'}} };
for (const [k,s] of Object.entries({text,leg})) for (const th of [null,'dark']) { const o = await r(s,{theme:th}); 
 const m = k==='text' ? o.svg.match(/<text[^>]*>hello|fill="[^"]*"[^>]*>hello/g) : o.svg.match(/fill="[^"]*"[^<]*>Heat/g);
 console.log(k, th, o.failure, (o.svg.match(/<[^<]*>(hello|Heat)</g)||[]).map(x=>x.match(/fill="[^"]*"/)?.[0])); }
