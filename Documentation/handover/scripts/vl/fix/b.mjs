import fs from 'node:fs'; import vm from 'node:vm';
const res='/home/user/swift-vega-lite/Sources/VegaLite/Resources';
const ctx=vm.createContext({},{codeGeneration:{strings:false,wasm:false}});
for (const f of ['prelude.js','vega/vega.min.js','vega/vega-lite.min.js','vega/vega-interpreter.js','engine.js']) vm.runInContext(fs.readFileSync(`${res}/${f}`,'utf8'),ctx);
const s=ctx.vegaLiteRender(JSON.stringify({ data: { values: [{ x: 1, y: 2 }, { x: 5, y: 3 }] }, mark: 'point', encoding: {x:{field:'x',type:'quantitative'},y:{field:'y',type:'quantitative'}},
    params: [{ name: 'b', select: 'interval', value: { x: [1, 3] } }] }),{theme:process.argv[2]||'dark',fontFamily:'x',lockTheme:true,idPrefix:'c',maximumDimension:9999});
await new Promise(r=>setTimeout(r,50)); console.log(s.result.svg.match(/<g class="mark-rect[^]*?<\/g>/)[0]);
