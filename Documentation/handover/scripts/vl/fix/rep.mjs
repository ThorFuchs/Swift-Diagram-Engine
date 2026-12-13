import fs from 'node:fs'; import vm from 'node:vm';
const res='/home/user/swift-vega-lite/Sources/VegaLite/Resources';
const logs=[];const ctx=vm.createContext({console:{warn:(...a)=>logs.push(a.join(' ')),log(){},error:(...a)=>logs.push(a.join(' '))}},{codeGeneration:{strings:false,wasm:false}});
for (const f of ['prelude.js','vega/vega.min.js','vega/vega-lite.min.js','vega/vega-interpreter.js','engine.js']) vm.runInContext(fs.readFileSync(`${res}/${f}`,'utf8'),ctx);
for (const b of JSON.parse(fs.readFileSync('blocks.json','utf8'))){logs.length=0;
 const s=ctx.vegaLiteRender(b,{theme:'default',fontFamily:'x',lockTheme:false,idPrefix:'c',maximumDimension:9999});for(let i=0;i<100&&!s.done;i++)await new Promise(r=>setImmediate(r));
 const svg=s.result.svg; const c=ctx.vegaLite.compile(JSON.parse(b)).spec;
 console.log('--',logs,[...svg.matchAll(/<text[^>]*>([^<]*)</g)].map(m=>m[1]).join('|'), JSON.stringify((c.marks||[]).filter(m=>String(m.style).includes('ticks')).map(m=>m.encode.update.fill)));}
