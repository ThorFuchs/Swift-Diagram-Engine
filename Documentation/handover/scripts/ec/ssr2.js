const vm = require('vm'); const fs = require('fs');
const code = fs.readFileSync('node_modules/echarts/dist/echarts.min.js', 'utf8');
function fresh(measure) {
  const ctx = vm.createContext({});
  // Minimal host shims: timers are never needed for synchronous SSR output.
  vm.runInContext(`var __timers=[]; this.setTimeout=function(f){__timers.push(f);return __timers.length;}; this.clearTimeout=function(){}; this.setInterval=this.setTimeout; this.clearInterval=function(){};`, ctx);
  vm.runInContext(code, ctx);
  if (measure) vm.runInContext(`echarts.setPlatformAPI({ measureText: function(text, font){ return { width: text.length * 100 }; } });`, ctx);
  return ctx;
}
const run = (ctx, opt, theme) => vm.runInContext(`(function(){
  var c = echarts.init(null, ${JSON.stringify(theme||null)}, {renderer:'svg', ssr:true, width:600, height:400});
  c.setOption(${JSON.stringify(opt)});
  var s = c.renderToSVGString(); c.dispose(); return s; })()`, ctx);
const opts = {
 bar: { animation:false, title:{text:'Sales Überblick'}, xAxis:{data:['Mon','Tue','Wed','Thu','Fri']}, yAxis:{}, series:[{type:'bar', data:[5,20,36,10,10]}] },
 pie: { animation:false, legend:{}, series:[{type:'pie', radius:'50%', data:[{value:1048,name:'Search Engine'},{value:735,name:'Direct'},{value:580,name:'Email'}]}] },
 force: { animation:false, series:[{type:'graph', layout:'force', data:[{name:'A'},{name:'B'},{name:'C'},{name:'D'}], links:[{source:'A',target:'B'},{source:'B',target:'C'},{source:'C',target:'D'}], force:{repulsion:100}}]},
 line: { animation:false, xAxis:{type:'category', data:['a','b','c']}, yAxis:{type:'value'}, series:[{type:'line', smooth:true, data:[1,3,2]}] },
};
const out = {};
const c1 = fresh(false), c2 = fresh(false);
for (const [n,o] of Object.entries(opts)) {
  try { let t0=Date.now(); const a = run(c1,o); const ms=Date.now()-t0; const b = run(c1,o); const c = run(c2,o);
    out[n] = {ms, bytes:a.length, sameInContext:a===b, sameAcrossContexts:a===c, foreignObject:a.includes('foreignObject'), text:(a.match(/<text/g)||[]).length}; }
  catch(e) { out[n] = 'ERR ' + String(e).slice(0,160); }
}
out.dark = run(c1, opts.bar, 'dark').match(/fill="([^"]+)"/)[1];
// Text measurement: does a custom measureText change the layout (legend positions)?
const cm = fresh(true);
out.measureMatters = run(c1, opts.pie) !== run(cm, opts.pie);
// Randomness in force layout across contexts?
console.log(JSON.stringify(out, null, 1));
console.log(run(c1, opts.bar).slice(0, 300));
function firstDiff(a,b){ let i=0; while(i<a.length && a[i]===b[i]) i++; return [a.slice(i-80,i+60), b.slice(i-80,i+60)]; }
console.log('LINE', JSON.stringify(firstDiff(run(c1,opts.line), run(c1,opts.line))));
console.log('PIE', JSON.stringify(firstDiff(run(c1,opts.pie), run(c2,opts.pie))));
console.log('FORCE', JSON.stringify(firstDiff(run(c1,opts.force), run(c2,opts.force))));
// Reseed Math.random + fresh ids per render?
const c3 = fresh(false), c4 = fresh(false);
for (const c of [c3,c4]) vm.runInContext(`var __s=0; Math.random=function(){__s=(__s+0x6D2B79F5)|0;var t=__s;t=Math.imul(t^(t>>>15),t|1);t^=t+Math.imul(t^(t>>>7),t|61);return((t^(t>>>14))>>>0)/4294967296;}; function __reseed(){__s=0x5eed;}`, c);
const runR = (ctx,o) => { vm.runInContext('__reseed()', ctx); return run(ctx,o); };
const strip = s => s.replace(/zr\d+-[a-z]\d+/g, 'ID');
for (const n of ['line','pie','force','bar']) console.log(n, 'reseeded same across ctx:', runR(c3,opts[n])===runR(c4,opts[n]), ' same in ctx after id-normalize:', strip(runR(c3,opts[n]))===strip(runR(c3,opts[n])));
// Canonicalize per-instance names (zr<N>-cls-<M>, zr<N>-c<M>, …) in document order, as Swift-Mermaid does with IDs.
function canon(svg, prefix) { const map = new Map(); return svg.replace(/zr\d+-[A-Za-z]+-?\d+/g, m => { if (!map.has(m)) map.set(m, prefix + '-' + (map.size + 1)); return map.get(m); }); }
const c5 = fresh(false), c6 = fresh(false);
for (const c of [c5,c6]) vm.runInContext(`var __s=0; Math.random=function(){__s=(__s+0x6D2B79F5)|0;var t=__s;t=Math.imul(t^(t>>>15),t|1);t^=t+Math.imul(t^(t>>>7),t|61);return((t^(t>>>14))>>>0)/4294967296;}; function __reseed(){__s=0x5eed;}`, c);
const res = {};
for (const n of Object.keys(opts)) {
  const a = canon(runR(c5,opts[n]),'ec'); run(c5, opts.bar); const b = canon(runR(c5,opts[n]),'ec'); const c = canon(runR(c6,opts[n]),'ec');
  res[n] = a===b && a===c;
}
console.log('canonical+reseeded deterministic:', JSON.stringify(res));
