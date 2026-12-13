import fs from 'node:fs'; import vm from 'node:vm';
const res='/home/user/swift-vega-lite/Sources/VegaLite/Resources';
const ctx=vm.createContext({},{codeGeneration:{strings:false,wasm:false}});
for (const f of ['prelude.js','vega/vega.min.js','vega/vega-lite.min.js','vega/vega-interpreter.js','engine.js']) vm.runInContext(fs.readFileSync(`${res}/${f}`,'utf8'),ctx);
const data={values:[1,2,3,4,5,6,7,8,30].map((v,i)=>({g:i%2?'a':'b',v}))};
const enc={x:{field:'g',type:'nominal'},y:{field:'v',type:'quantitative'}};
const cfg={rule:{color:'#ff0000'}};
for (const [name, spec] of Object.entries({
 boxMarkTicks:{data,mark:{type:'boxplot',ticks:{color:'#00ff00'}},encoding:enc},
 boxCfgRule:{data,mark:{type:'boxplot',ticks:true},encoding:enc,config:cfg},
 errbar:{data,mark:{type:'errorbar',ticks:true},encoding:{x:enc.x,y:{field:'v',type:'quantitative'}},config:cfg},
 errband:{data,mark:{type:'errorband',borders:true},encoding:{x:enc.x,y:{field:'v',type:'quantitative'}},config:cfg},
 rule:{data,mark:'rule',encoding:{y:{field:'v',type:'quantitative'}},config:cfg},
 tick:{data,mark:'tick',encoding:{y:{field:'v',type:'quantitative'}},config:cfg},
})) { const out=ctx.vegaLite.compile(spec).spec; const flat=[];(function w(ms){for(const m of ms||[]){if(m.type==='group')w(m.marks);else flat.push([m.type,m.encode&&m.encode.update&&(m.encode.update.stroke||m.encode.update.fill)]);}})(out.marks);console.log(name,JSON.stringify(flat));}
