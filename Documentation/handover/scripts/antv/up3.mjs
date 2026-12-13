import fs from 'node:fs';
import { createEngine } from './engine.mjs';
const r = createEngine();
const data = { value:{ nodes:[{id:'Ana',g:'x'},{id:'Ben',g:'y'},{id:'Cleo',g:'x'},{id:'Dev',g:'y'},{id:'Eli',g:'x'}], links:[{source:'Ana',target:'Ben'},{source:'Ben',target:'Cleo'},{source:'Cleo',target:'Dev'},{source:'Dev',target:'Eli'}] } };
const T = {
 force: { type:'forceGraph', data, encode:{nodeColor:'g'}, nodeLabels:[{text:'id'}] },
 forceInset: { type:'forceGraph', data, encode:{nodeColor:'g'}, insetLeft:40, insetRight:40, insetTop:40, insetBottom:40, nodeLabels:[{text:'id'}] },
 forceLegendFalse: { type:'forceGraph', data, encode:{nodeColor:'g'}, legend:false, nodeLabels:[{text:'id'}] },
 forceLegendTitle: { type:'forceGraph', data, encode:{nodeColor:'g'}, legend:{color:{title:'Group', position:'right'}}, nodeLabels:[{text:'id'}] },
};
for (const [k,s] of Object.entries(T)) { const o = await r(s, {width:400,height:300}); fs.writeFileSync(`up/${k}.svg`, o.svg||''); fs.writeFileSync(`up/${k}-dark.svg`, o.svg||''); console.log(k, o.failure||'ok', (o.svg.match(/>([^<>]+)</g)||[]).join(' ').slice(0,200)); }
