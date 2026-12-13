import fs from 'node:fs'; import vm from 'node:vm';
const res='/home/user/swift-echarts/Sources/ECharts/Resources';
const ctx = vm.createContext({ __measureText:(t,f)=>t.length*7 });
for (const f of ['engine.js','echarts/echarts.min.js']) vm.runInContext(fs.readFileSync(res+'/'+f,'utf8'),ctx);
console.log(vm.runInContext('echarts.version',ctx));
for (const t of ['line','bar','pie','scatter','effectScatter','radar','tree','treemap','sunburst','boxplot','candlestick','heatmap','graph','sankey','funnel','gauge','pictorialBar','themeRiver','parallel','lines','chord','map','custom','matrix']) {
  const r = ctx.echartsSVG(JSON.stringify({series:[{type:t}]}),{width:300,height:200,theme:'default',fontFamily:'sans-serif',lockTheme:true,idPrefix:'c'});
  console.log(t, r.error||'ok');
}
