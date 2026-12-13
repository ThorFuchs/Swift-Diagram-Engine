import fs from 'node:fs'; import vm from 'node:vm';
const res='/home/user/swift-vega-lite/Sources/VegaLite/Resources';
const ctx=vm.createContext({},{codeGeneration:{strings:false,wasm:false}});
for (const f of ['prelude.js','vega/vega.min.js','vega/vega-lite.min.js','vega/vega-interpreter.js','engine.js']) vm.runInContext(fs.readFileSync(`${res}/${f}`,'utf8'),ctx);
const data={values:[1,2,3,4,5,6,7,8,30].map((v,i)=>({g:i%2?'a':'b',v}))};
for (const [name, spec] of Object.entries({
 boxNoTicks:{data,mark:'boxplot',encoding:{x:{field:'g',type:'nominal'},y:{field:'v',type:'quantitative'}},config:{boxplot:{ticks:{color:'#ff0000'}}}},
 boxTicks:{data,mark:{type:'boxplot',ticks:true},encoding:{x:{field:'g',type:'nominal'},y:{field:'v',type:'quantitative'}}},
 boxTicksCfg:{data,mark:{type:'boxplot',ticks:true},encoding:{x:{field:'g',type:'nominal'},y:{field:'v',type:'quantitative'}},config:{boxplot:{rule:{color:'#ff0000'}}}},
})) { const out=ctx.vegaLite.compile(spec).spec; const marks=JSON.stringify(out.marks.map(m=>[m.name,m.type,m.encode&&m.encode.update&&(m.encode.update.stroke||m.encode.update.fill)]));console.log(name,marks);}
