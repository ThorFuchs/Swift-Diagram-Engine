const vm = require('vm'); const fs = require('fs');
const code = fs.readFileSync('node_modules/echarts/dist/echarts.min.js', 'utf8');
// A bare context: no window, document, setTimeout or console, like a fresh JSContext.
const ctx = vm.createContext({});
let t = Date.now(); vm.runInContext(code, ctx); const load = Date.now() - t;
const run = (opt, extra) => vm.runInContext(`(function(){
  var c = echarts.init(null, null, Object.assign({renderer:'svg', ssr:true, width:600, height:400}, ${JSON.stringify(extra||{})}));
  c.setOption(${JSON.stringify(opt)});
  var s = c.renderToSVGString(); c.dispose(); return s; })()`, ctx);
const bar = { animation:false, title:{text:'Sales Überblick'}, tooltip:{}, xAxis:{data:['Mon','Tue','Wed','Thu','Fri']}, yAxis:{}, series:[{type:'bar', data:[5,20,36,10,10]}] };
const pie = { animation:false, series:[{type:'pie', radius:'50%', data:[{value:1048,name:'Search'},{value:735,name:'Direct'},{value:580,name:'Email'}]}] };
const force = { animation:false, series:[{type:'graph', layout:'force', data:[{name:'A'},{name:'B'},{name:'C'},{name:'D'}], links:[{source:'A',target:'B'},{source:'B',target:'C'},{source:'C',target:'D'}], force:{repulsion:100}}]};
const out = {load_ms: load, globalsAdded: Object.keys(ctx).slice(0,10)};
for (const [n,o] of Object.entries({bar, pie, force})) {
  try { let t0=Date.now(); const a = run(o); const ms = Date.now()-t0; const b = run(o);
    out[n] = {ok:true, ms, bytes:a.length, deterministic: a===b, hasText: a.includes('<text'), sample: a.slice(0,140)}; }
  catch(e) { out[n] = {ok:false, err: String(e).slice(0,200)}; }
}
try { out.dark = run(bar, {}).length; out.darkTheme = vm.runInContext(`(function(){var c=echarts.init(null,'dark',{renderer:'svg',ssr:true,width:300,height:200}); c.setOption(${JSON.stringify(bar)}); var s=c.renderToSVGString(); c.dispose(); return s.slice(0,200);})()`, ctx); } catch(e) { out.dark = 'ERR '+e; }
// Does text width depend on measurement? Compare a wide and narrow label.
try { out.measure = vm.runInContext(`(function(){ return [echarts.format ? 'fmt' : 'nofmt', typeof echarts.setPlatformAPI]; })()`, ctx); } catch(e) { out.measure = String(e); }
console.log(JSON.stringify(out, null, 1));
