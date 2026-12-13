import fs from 'node:fs'; import vm from 'node:vm'; import { measure } from './render.mjs';
const res = '/home/user/swift-echarts/Sources/ECharts/Resources';
const ctx = vm.createContext({ __measureText: measure });
for (const f of ['engine.js', 'echarts/echarts.min.js']) vm.runInContext(fs.readFileSync(`${res}/${f}`, 'utf8'), ctx);
const r = (spec) => ctx.echartsSVG(JSON.stringify(spec), { width: 400, height: 300, theme: 'default', fontFamily: 'sans-serif', lockTheme: true, idPrefix: 'p' }).svg;
const base = (effect) => ({ xAxis: { type: 'value' }, yAxis: { type: 'value' }, series: [{ type: 'lines', coordinateSystem: 'cartesian2d', effect, data: [{ coords: [[0, 0], [10, 10]] }] }] });
const a = r(base({ show: true, symbol: 'arrow', symbolSize: 12, color: '#ff0000', trailLength: 0.5 })), b = r(base({ show: false }));
console.log(a.length, b.length, a.includes('#ff0000'));
console.log(a.match(/<path[^>]*ff0000[^>]*>/g));
