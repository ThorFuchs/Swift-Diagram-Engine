import fs from 'node:fs'; import vm from 'node:vm'; import { measure } from './render.mjs';
const res = '/home/user/swift-echarts/Sources/ECharts/Resources';
const ctx = vm.createContext({ __measureText: measure });
for (const f of ['engine.js', 'echarts/echarts.min.js']) vm.runInContext(fs.readFileSync(`${res}/${f}`, 'utf8'), ctx);
const r = (src, o = {}) => { const x = ctx.echartsSVG(src, Object.assign({ width: 600, height: 400, theme: 'default', fontFamily: 'sans-serif', lockTheme: true, idPrefix: 'p' }, o)); if (x.error) throw new Error(x.error); return x.svg; };
const locked = '{"backgroundColor": "#00ff00", "textStyle": {"color": "#00fe00"}, "darkMode": true, "title": {"text": "t"}, "legend": {}, "xAxis": {"data": ["a", "b"]}, "yAxis": {}, "series": [{"type": "bar", "name": "s", "data": [1, 2]}]}';
let s = r(locked); console.log('locked', !s.includes('#00ff00') && !s.includes('#00fe00'));
s = r(locked, { lockTheme: false }); console.log('unlocked', s.includes('#00ff00'), s.includes('#00fe00'));
const pal = '{"color": ["#ff0000", "#00aa00"], "xAxis": {"data": ["a", "b"]}, "yAxis": {}, "series": [{"type": "bar", "data": [1, 2]}, {"type": "bar", "data": [2, 1]}]}';
for (const theme of ['default', 'dark']) { s = r(pal, { theme }); console.log(theme, s.includes('#ff0000'), s.includes('#00aa00')); }
const colors = { palette: ['#123456'], background: '#fefefe', text: '#abcdef', axis: '#654321' };
s = r(pal, { theme: 'custom', colors }); console.log('custom', s.includes('#ff0000'), !s.includes('#123456'), ['#fefefe', '#abcdef', '#654321'].map((c) => s.includes(c)));
s = r('{"title": {"text": "Weekly sales"}, "xAxis": {"data": ["Mon", "Tue"]}, "yAxis": {}, "series": [{"type": "bar", "data": [5, 20]}]}', { theme: 'custom', colors }); console.log('themed', s.includes('#123456'));
const ap = '{"axisPointer": {"link": [{"xAxisIndex": "all"}]}, "grid": [{"bottom": "55%"}, {"top": "55%"}], "xAxis": [{"data": ["a", "b"]}, {"data": ["a", "b"], "gridIndex": 1}], "yAxis": [{}, {"gridIndex": 1}], "series": [{"type": "line", "data": [1, 2]}, {"type": "bar", "data": [2, 1], "xAxisIndex": 1, "yAxisIndex": 1}]}';
s = r(ap); console.log('axisPointer.link', s.includes('<path'), s.length);
