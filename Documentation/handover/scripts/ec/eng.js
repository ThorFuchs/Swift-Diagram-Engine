const vm=require('vm'),fs=require('fs');
function fresh(measure){ const ctx=vm.createContext({}); if(measure) ctx.__measureText=(t,f)=>{const m=/(\d+(?:\.\d+)?)px/.exec(f); return t.length*(m?+m[1]:12)*0.55;};
 vm.runInContext(fs.readFileSync('/home/user/swift-echarts/Sources/ECharts/Resources/engine.js','utf8'),ctx); vm.runInContext(fs.readFileSync('node_modules/echarts/dist/echarts.min.js','utf8'),ctx); return ctx; }
const o={width:600,height:400,theme:'default',fontFamily:'-apple-system, sans-serif',lockTheme:true,idPrefix:'chart'};
const call=(ctx,src,opts)=>{ ctx.__src=src; ctx.__opts=opts; return vm.runInContext('echartsSVG(__src, __opts)',ctx); };
const charts={
 bar:{title:{text:'Sales'},xAxis:{data:['Mon','Tue','Wed']},yAxis:{},series:[{type:'bar',data:[5,20,36]}]},
 pie:{legend:{},series:[{type:'pie',radius:'50%',data:[{value:1048,name:'Search'},{value:735,name:'Direct'}]}]},
 force:{series:[{type:'graph',layout:'force',data:[{name:'A'},{name:'B'},{name:'C'}],links:[{source:'A',target:'B'},{source:'B',target:'C'}]}]},
 line:{color:['#ff0000'],backgroundColor:'#000',xAxis:{type:'category',data:['a','b']},yAxis:{},series:[{type:'line',data:[1,3]}]},
 sankey:{series:[{type:'sankey',data:[{name:'a'},{name:'b'}],links:[{source:'a',target:'b',value:1}]}]},
 radar:{radar:{indicator:[{name:'x',max:5},{name:'y',max:5},{name:'z',max:5}]},series:[{type:'radar',data:[{value:[1,2,3]}]}]},
};
const a=fresh(true), b=fresh(true), res={};
for(const [n,c] of Object.entries(charts)){ const src=JSON.stringify(c); const r1=call(a,src,o); call(a,JSON.stringify(charts.bar),o); const r2=call(a,src,o); const r3=call(b,src,o);
  res[n]= r1.error ? r1.error : {det: r1.svg===r2.svg && r1.svg===r3.svg, bytes:r1.svg.length, red:r1.svg.includes('#ff0000')||r1.svg.includes('rgb(255,0,0)'), id:r1.svg.slice(0,60).includes('id="chart"'), zr:/zr\d/.test(r1.svg)}; }
res.unknown=call(a,JSON.stringify({series:[{type:'nope',data:[1]}]}),o);
res.noAxis=call(a,JSON.stringify({series:[{type:'bar',data:[1]}]}),o);
res.notObject=call(a,'[1,2]',o);
res.unlockedRed = call(a,JSON.stringify(charts.line),Object.assign({},o,{lockTheme:false})).svg.includes('#ff0000');
res.custom = call(a,JSON.stringify(charts.bar),Object.assign({},o,{theme:'custom',colors:{palette:['#123456'],text:'#abcdef',background:'#fefefe'}})).svg.match(/#123456|#abcdef|#fefefe/g);
res.dark = call(a,JSON.stringify(charts.bar),Object.assign({},o,{theme:'dark'})).svg.slice(0,400).includes('transparent') ;
res.measureMatters = call(fresh(true),JSON.stringify(charts.pie),o).svg !== call(fresh(false),JSON.stringify(charts.pie),o).svg;
console.log(JSON.stringify(res,null,1));
