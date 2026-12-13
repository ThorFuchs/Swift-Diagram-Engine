// Synthetic charts with every mark type and guide, no colours of their own, scanned in the dark theme.
import fs from 'node:fs'; import vm from 'node:vm';
const res='/home/user/swift-vega-lite/Sources/VegaLite/Resources';
const ctx=vm.createContext({},{codeGeneration:{strings:false,wasm:false}});
for (const f of ['prelude.js','vega/vega.min.js','vega/vega-lite.min.js','vega/vega-interpreter.js','engine.js']) vm.runInContext(fs.readFileSync(`${res}/${f}`,'utf8'),ctx);
async function render(spec,opts){const s=ctx.vegaLiteRender(JSON.stringify(spec),Object.assign({theme:'dark',fontFamily:'sans-serif',lockTheme:true,idPrefix:'c',maximumDimension:8192},opts));for(let i=0;i<400&&!s.done;i++)await new Promise(r=>setImmediate(r));return s.result;}
function lum(c){c=c.trim().toLowerCase();const named={black:'#000000',white:'#ffffff'};if(named[c])c=named[c];let m=/^#([0-9a-f]{3})$/.exec(c);if(m)c='#'+[...m[1]].map(x=>x+x).join('');m=/^#([0-9a-f]{6})/.exec(c);let r,g,b;if(m){r=parseInt(c.slice(1,3),16);g=parseInt(c.slice(3,5),16);b=parseInt(c.slice(5,7),16);}else{m=/rgba?\((\d+),\s*(\d+),\s*(\d+)/.exec(c);if(!m)return null;[r,g,b]=m.slice(1).map(Number);}const f=v=>{v/=255;return v<=0.03928?v/12.92:((v+0.055)/1.055)**2.4};return 0.2126*f(r)+0.7152*f(g)+0.0722*f(b);}
const d={values:Array.from({length:24},(_,i)=>({g:'abc'[i%3],h:'xy'[i%2],v:(i*7)%13+1,w:(i*5)%11,t:`2026-01-${String(i+1).padStart(2,'0')}`}))};
const xy={x:{field:'w',type:'quantitative'},y:{field:'v',type:'quantitative'}};
const S={
 rule:{data:d,mark:'rule',encoding:{y:{field:'v',type:'quantitative'}}},
 text:{data:d,mark:'text',encoding:{...xy,text:{field:'g'}}},
 tick:{data:d,mark:'tick',encoding:{y:{field:'v',type:'quantitative'}}},
 trail:{data:d,mark:'trail',encoding:{...xy,size:{field:'v',type:'quantitative'}}},
 boxplotTicks:{data:d,mark:{type:'boxplot',ticks:true},encoding:{x:{field:'g'},y:{field:'v',type:'quantitative'}}},
 errorbarTicks:{data:d,mark:{type:'errorbar',ticks:true},encoding:{x:{field:'g'},y:{field:'v',type:'quantitative'}}},
 errorbandBorders:{data:d,mark:{type:'errorband',borders:true},encoding:{x:{field:'w',type:'ordinal'},y:{field:'v',type:'quantitative'}}},
 heatmap:{data:d,mark:'rect',encoding:{x:{field:'g'},y:{field:'h'},color:{field:'v',type:'quantitative',aggregate:'sum'}}},
 ordinal:{data:d,mark:'bar',encoding:{x:{field:'g'},y:{field:'v',type:'quantitative'},color:{field:'w',type:'ordinal'}}},
 legendSymbols:{data:d,mark:'point',encoding:{...xy,shape:{field:'g'},size:{field:'v',type:'quantitative'}}},
 facetTitle:{title:{text:'T',subtitle:'S'},data:d,mark:'point',encoding:{...xy,row:{field:'h'},column:{field:'g'}}},
 geoshape:{data:{values:[{type:'Feature',geometry:{type:'Polygon',coordinates:[[[0,0],[1,0],[1,1],[0,0]]]},properties:{}}]},mark:'geoshape',projection:{type:'identity'}},
 arc:{data:d,mark:{type:'arc',stroke:null},encoding:{theta:{field:'v',type:'quantitative',aggregate:'sum'},color:{field:'g'}}},
 timeAxis:{data:d,mark:'line',encoding:{x:{field:'t',type:'temporal'},y:{field:'v',type:'quantitative'}}},
 rectStroke:{data:d,mark:{type:'rect',filled:false},encoding:{x:{field:'g'},y:{field:'h'}}},
 brush:{data:d,mark:'point',params:[{name:'b',select:'interval',value:{x:[1,5]}}],encoding:xy},
 bins:{data:d,mark:'bar',encoding:{x:{field:'v',bin:true},y:{aggregate:'count'}}},
};
for (const theme of ['dark','custom']) for (const [n,s] of Object.entries(S)) {
  const r=await render(s, theme==='custom'?{theme:'custom',colors:{background:'#101418',text:'#dddddd',axis:'#888888',grid:'#333333'}}:{});
  if(!r.svg){console.log(theme,n,'ERR',r.error);continue;}
  const hits={};const stack=[];
  for (const tag of r.svg.match(/<[^>]+>/g)){ if(tag.startsWith('</')){stack.pop();continue;} const cls=(/class="([^"]+)"/.exec(tag)||[])[1];const c=(cls||stack.filter(Boolean).slice(-1)[0]||'').split(' ')[0];
    for (const a of ['fill','stroke']){const m=new RegExp(`\\s${a}="([^"]+)"`).exec(tag);if(!m||m[1]==='none'||m[1].startsWith('url'))continue;const L=lum(m[1]);if(L!==null&&L<0.04){hits[`${c} ${a}=${m[1]}`]=(hits[`${c} ${a}=${m[1]}`]||0)+1;}}
    if(!tag.endsWith('/>'))stack.push(cls||null);}
  for (const m of r.svg.matchAll(/<stop offset="[^"]+" stop-color="([^"]+)"/g)){const L=lum(m[1]);if(L<0.04)hits['gradient stop '+m[1]]=1;}
  console.log(theme.padEnd(6),n.padEnd(17),JSON.stringify(hits));
}
