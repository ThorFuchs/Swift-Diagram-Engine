const vm=require('vm'),fs=require('fs');
function mk(){const ctx=vm.createContext({}); ctx.__measureText=(t,f)=>{const m=/(\d+(?:\.\d+)?)px/.exec(f); return t.length*(m?+m[1]:12)*0.55;};
vm.runInContext(fs.readFileSync('/home/user/swift-echarts/Sources/ECharts/Resources/engine.js','utf8'),ctx); vm.runInContext(fs.readFileSync('/home/user/swift-echarts/Sources/ECharts/Resources/echarts/echarts.min.js','utf8'),ctx); return ctx;}
const a=mk(), b=mk(); const S=JSON.parse(fs.readFileSync('samples.json','utf8'));
const o={width:600,height:400,theme:'default',fontFamily:'-apple-system, sans-serif',lockTheme:true,idPrefix:'chart'};
const call=(ctx,src)=>{ctx.__s=src;ctx.__o=o;return vm.runInContext('echartsSVG(__s,__o)',ctx);};
for(const [n,src] of Object.entries(S)){ const r=call(a,src); if(r.error){console.log(n,'ERR',r.error);continue;} call(a,S.force); const r2=call(a,src), r3=call(b,src);
 console.log(n, r.svg.length, r.svg===r2.svg&&r.svg===r3.svg, /<image|<a |foreignObject|zr\d+-/.test(r.svg)); }
