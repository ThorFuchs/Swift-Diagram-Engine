// Renders every catalogue example in dark and reports near-black/dark fills and strokes by mark class.
import fs from 'node:fs'; import path from 'node:path'; import vm from 'node:vm';
const REPO='/home/user/swift-vega-lite', CAT=`${REPO}/Examples/Catalog`, res=`${REPO}/Sources/VegaLite/Resources`;
const ctx=vm.createContext({__measureText:(t,f)=>String(t).length*0.55*parseFloat((/(\d+(\.\d+)?)px/.exec(f)||[0,12])[1])},{codeGeneration:{strings:false,wasm:false}});
for (const f of ['prelude.js','vega/vega.min.js','vega/vega-lite.min.js','vega/vega-interpreter.js','engine.js']) vm.runInContext(fs.readFileSync(path.join(res,f),'utf8'),ctx,{filename:f});
async function render(src,opts){const s=ctx.vegaLiteRender(src,Object.assign({theme:'dark',fontFamily:'sans-serif',lockTheme:true,idPrefix:'c',maximumDimension:8192},opts));for(let i=0;i<400&&!s.done;i++)await new Promise(r=>setImmediate(r));return s.result;}
function lum(c){c=c.trim().toLowerCase();const named={black:'#000000',white:'#ffffff',gray:'#808080',grey:'#808080',darkgray:'#a9a9a9'};if(named[c])c=named[c];
 let m=/^#([0-9a-f]{3})$/.exec(c);if(m)c='#'+[...m[1]].map(x=>x+x).join('');m=/^#([0-9a-f]{6})/.exec(c);let r,g,b;
 if(m){r=parseInt(c.slice(1,3),16);g=parseInt(c.slice(3,5),16);b=parseInt(c.slice(5,7),16);}else{m=/rgba?\((\d+),\s*(\d+),\s*(\d+)/.exec(c);if(!m)return null;[r,g,b]=m.slice(1).map(Number);}
 const f=v=>{v/=255;return v<=0.03928?v/12.92:((v+0.055)/1.055)**2.4};return 0.2126*f(r)+0.7152*f(g)+0.0722*f(b);}
const only=process.argv[2]; const manifest=JSON.parse(fs.readFileSync(`${CAT}/catalog.json`,'utf8'));
const summary={};
for (const ex of manifest.types.flatMap(t=>t.examples)) {
  if (only && !ex.file.includes(only)) continue;
  const r=await render(fs.readFileSync(`${CAT}/${ex.file}`,'utf8'));
  if(!r.svg){console.log('ERR',ex.file,r.error);continue;}
  // walk tags tracking class stack
  const stack=[]; const hits={};
  for (const tag of r.svg.match(/<[^>]+>/g)) {
    if (tag.startsWith('</')) { stack.pop(); continue; }
    const cls=(/class="([^"]+)"/.exec(tag)||[])[1]; const self=tag.endsWith('/>');
    const ctxcls = cls || stack.filter(Boolean).slice(-1)[0] || '';
    for (const attr of ['fill','stroke']) {
      const m=new RegExp(`\\s${attr}="([^"]+)"`).exec(tag); if(!m||m[1]==='none'||m[1].startsWith('url'))continue;
      const op=new RegExp(`\\s${attr}-opacity="([^"]+)"`).exec(tag); if(op&&Number(op[1])<0.15)continue;
      const L=lum(m[1]); if(L!==null&&L<0.04){const k=`${ctxcls.split(' ')[0]} ${attr}=${m[1]}`;hits[k]=(hits[k]||0)+1;}
    }
    if (!self && /^<[a-z]/i.test(tag)) stack.push(cls||null);
  }
  const keys=Object.keys(hits); if(keys.length){console.log(ex.file,ex.darkSafe?'(darkSafe)':'',JSON.stringify(hits));for(const k of keys)summary[k.split(' ')[0]+' '+k.split(' ')[1].split('=')[0]]=(summary[k.split(' ')[0]+' '+k.split(' ')[1].split('=')[0]]||0)+1;}
}
console.log('SUMMARY',summary);
