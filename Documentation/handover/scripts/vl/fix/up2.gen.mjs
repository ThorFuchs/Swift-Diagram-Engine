import fs from 'node:fs'; import vm from 'node:vm';
const res='/home/user/swift-vega-lite/Sources/VegaLite/Resources';
const logs=[];const con={warn:(...a)=>logs.push(a.join(' ')),log:()=>{},error:(...a)=>logs.push(a.join(' ')),info:()=>{},debug:()=>{}};
const ctx=vm.createContext({console:con},{codeGeneration:{strings:false,wasm:false}});
for (const f of ['prelude.js','vega/vega.min.js','vega/vega-lite.min.js','vega/vega-interpreter.js','engine.js']) vm.runInContext(fs.readFileSync(`${res}/${f}`,'utf8'),ctx);
console.log('vl', ctx.vegaLite.version, 'vega', ctx.vega.version);
async function render(spec){logs.length=0;const s=ctx.vegaLiteRender(JSON.stringify(spec),{theme:'default',fontFamily:'x',lockTheme:true,idPrefix:'c',maximumDimension:9999});for(let i=0;i<100&&!s.done;i++)await new Promise(r=>setImmediate(r));return [s.result,logs.slice()];}
const vals=[{k:'a',v:1},{k:'a',v:9},{k:'a',v:9},{k:'b',v:5},{k:'b',v:5},{k:'b',v:5},{k:'c',v:3},{k:'c',v:2},{k:'c',v:30}];
const cases={
 medianBoth:{data:{values:vals},layer:[{mark:'point',encoding:{y:{field:'k',type:'nominal',sort:{op:'median',field:'v'}},x:{field:'v',type:'quantitative'}}},{mark:'tick',encoding:{y:{field:'k',type:'nominal',sort:{op:'median',field:'v'}},x:{field:'v',type:'quantitative'}}}]},
 medianOne:{data:{values:vals},layer:[{mark:'point',encoding:{y:{field:'k',type:'nominal',sort:{op:'median',field:'v'}},x:{field:'v',type:'quantitative'}}},{mark:'tick',encoding:{y:{field:'k',type:'nominal'},x:{field:'v',type:'quantitative'}}}]},
 minOne:{data:{values:vals},layer:[{mark:'point',encoding:{y:{field:'k',type:'nominal',sort:{op:'max',field:'v'}},x:{field:'v',type:'quantitative'}}},{mark:'tick',encoding:{y:{field:'k',type:'nominal'},x:{field:'v',type:'quantitative'}}}]},
 sortArrayOne:{data:{values:vals},layer:[{mark:'point',encoding:{y:{field:'k',type:'nominal',sort:['c','a','b']},x:{field:'v',type:'quantitative'}}},{mark:'tick',encoding:{y:{field:'k',type:'nominal',sort:'descending'},x:{field:'v',type:'quantitative'}}}]},
 sortXOne:{data:{values:vals},layer:[{mark:'bar',encoding:{y:{field:'k',type:'nominal',sort:'-x'},x:{field:'v',type:'quantitative',aggregate:'max'}}},{mark:'text',encoding:{y:{field:'k',type:'nominal'},x:{field:'v',type:'quantitative',aggregate:'max'},text:{field:'k'}}}]},
};
for (const [n,s] of Object.entries(cases)){const [r,l]=await render(s);const texts=r.svg?[...r.svg.matchAll(/<text[^>]*>([^<]*)<\/text>/g)].map(m=>m[1]).slice(0,40):[];console.log('==',n,r.error||'',JSON.stringify(l));console.log('  texts',JSON.stringify(texts));}
