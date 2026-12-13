import fs from 'node:fs'; import vm from 'node:vm'; import { measure } from './render.mjs';
const res = '/home/user/swift-echarts/Sources/ECharts/Resources';
const ctx = vm.createContext({ __measureText: measure });
for (const f of ['engine.js', 'echarts/echarts.min.js']) vm.runInContext(fs.readFileSync(`${res}/${f}`, 'utf8'), ctx);
const r = (spec, theme = 'default') => ctx.echartsSVG(JSON.stringify(spec), { width: 400, height: 300, theme, fontFamily: 'sans-serif', lockTheme: true, idPrefix: 'p' }).svg;
const es = (type) => ({ xAxis: {}, yAxis: {}, series: [{ type, symbolSize: 20, data: [[1, 1], [2, 3]], rippleEffect: { scale: 4 } }] });
const a = r(es('effectScatter')), b = r(es('scatter'));
console.log('effectScatter paths', (a.match(/<path/g) || []).length, 'scatter paths', (b.match(/<path/g) || []).length);
console.log(a.match(/<path[^>]*>/g).slice(-6).join('\n'));
// chord default label colours
const chord = { series: [{ type: 'chord', label: { show: true }, data: [{ name: 'Alpha' }, { name: 'Beta' }, { name: 'Gamma' }], links: [{ source: 'Alpha', target: 'Beta', value: 3 }, { source: 'Beta', target: 'Gamma', value: 2 }, { source: 'Gamma', target: 'Alpha', value: 1 }] }] };
for (const t of ['default', 'dark']) { const s = r(chord, t); console.log(t, (s.match(/<text[^>]*>[^<]*<\/text>/g) || []).join('\n')); }
