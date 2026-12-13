import fs from 'node:fs'; import vm from 'node:vm'; import path from 'node:path';
const res = '/home/user/swift-vega-lite/Sources/VegaLite/Resources';
const warnings=[];
const ctx = vm.createContext({ __measureText: (t,f)=>String(t).length*0.55*parseFloat(/(\d+(\.\d+)?)px/.exec(f)[1]), console:{warn:(...a)=>warnings.push(a.join(' ')),log(){},error:(...a)=>warnings.push(a.join(' ')),info(){},debug(){}} }, { codeGeneration: { strings: false, wasm: false } });
for (const f of ['prelude.js','vega/vega.min.js','vega/vega-lite.min.js','vega/vega-interpreter.js','engine.js']) vm.runInContext(fs.readFileSync(path.join(res,f),'utf8'), ctx);
for (const file of process.argv.slice(2)) {
  const st = ctx.vegaLiteRender(fs.readFileSync(file,'utf8'), {theme:'default',fontFamily:'sans-serif',lockTheme:true,idPrefix:'c',maximumDimension:8192});
  for (let i=0;i<400&&!st.done;i++) await new Promise(r=>setImmediate(r));
  console.log(file, st.result.error || ('ok '+st.result.width+'x'+st.result.height), warnings.splice(0).join('|'));
  if (st.result.svg) fs.writeFileSync(file.replace(/\.json$/,'.svg'), st.result.svg);
}
