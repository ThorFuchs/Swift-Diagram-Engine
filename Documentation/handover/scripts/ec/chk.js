const vm=require('vm'),fs=require('fs');
const ctx=vm.createContext({}); ctx.__measureText=(t,f)=>{const m=/(\d+(?:\.\d+)?)px/.exec(f); return t.length*(m?+m[1]:12)*0.55;};
vm.runInContext(fs.readFileSync('/home/user/swift-echarts/Sources/ECharts/Resources/engine.js','utf8'),ctx); vm.runInContext(fs.readFileSync('/home/user/swift-echarts/Sources/ECharts/Resources/echarts/echarts.min.js','utf8'),ctx);
const base={width:600,height:400,theme:'default',fontFamily:'-apple-system, sans-serif',lockTheme:true,idPrefix:'chart'};
const call=(src,o)=>{ctx.__s=src;ctx.__o=Object.assign({},base,o||{});return vm.runInContext('echartsSVG(__s,__o)',ctx);};
const bar='{"title": {"text": "Weekly sales"}, "xAxis": {"data": ["Mon", "Tue", "Wed", "Thu", "Fri"]}, "yAxis": {}, "series": [{"type": "bar", "data": [5, 20, 36, 10, 10]}]}';
const custom=call(bar,{theme:'custom',colors:{palette:['#123456'],background:'#fefefe',text:'#abcdef',axis:'#654321',grid:'#eeeeee'}}).svg;
console.log('custom', ['#123456','#fefefe','#abcdef','#654321','#eeeeee'].map(c=>c+':'+custom.includes(c)).join(' '));
const dark=call(bar,{theme:'dark'}).svg; console.log('dark bg', (dark.match(/<rect[^>]*>/)||[''])[0], dark.toLowerCase().includes('#100c2a'));
const lockSrc='{"color": ["#ff0000"], "backgroundColor": "#00ff00", "xAxis": {"data": ["a", "b"]}, "yAxis": {}, "series": [{"type": "bar", "data": [1, 2]}]}';
const L=call(lockSrc).svg, U=call(lockSrc,{lockTheme:false}).svg; console.log('lock', L.includes('#ff0000'), L.includes('#00ff00'), 'unlock', U.includes('#ff0000'), U.includes('#00ff00'));
const S=call('{"xAxis": {"data": ["a"]}, "yAxis": {}, "series": [{"type": "bar", "data": [1], "itemStyle": {"color": "#0000ff"}}]}').svg; console.log('series color', S.includes('#0000ff'));
console.log('head', call(bar).svg.slice(0,80));
const h1=call('{"xAxis": {"type": "category", "data": ["a", "b"]}, "yAxis": {"type": "category", "data": ["x", "y"]}, "visualMap": {"min": 0, "max": 10, "show": false}, "series": [{"type": "heatmap", "data": [[0, 0, 1], [0, 1, 5], [1, 0, 7], [1, 1, 10]]}]}',{idPrefix:'first'}).svg;
const names=[...h1.matchAll(/(?:id|class)="([^"]+)"/g)].map(m=>m[1]); console.log('names', names.slice(0,5), names.every(n=>n.startsWith('first')));
console.log('zr left', /zr\d+-/.test(h1), 'image', h1.includes('<image'), '<a ', h1.includes('<a '));
console.log('courier', call('{"legend": {}, "series": [{"type": "pie", "radius": "50%", "data": [{"value": 1048, "name": "Search"}]}]}',{fontFamily:'Courier'}).svg.includes('Courier'));
for (const t of ['gauge','treemap','candlestick','funnel']) {}
