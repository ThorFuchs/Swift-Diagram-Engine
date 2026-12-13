// Usage: node grepsvg.cjs file.mmd regex  -> prints matches in rendered SVG (light, lockTheme false) and resolved themeVariables key
const { chromium } = require('/opt/node22/lib/node_modules/playwright');
const fs=require('fs');
(async()=>{const b=await chromium.launch({executablePath:'/usr/bin/google-chrome'});const p=await b.newPage();
await p.goto('file:///home/user/Swift-Mermaid/Sources/Mermaid/Resources/render.html');
const [f, re, key] = process.argv.slice(2);
const r=await p.evaluate(async ([s,k])=>{const r=await window.renderMermaid(s,{id:'x',theme:'default',fontFamily:'sans-serif',lockTheme:false}); const tv=mermaid.mermaidAPI.getConfig().themeVariables; return {r, tv: k? JSON.stringify(tv[k]):''};},[fs.readFileSync(f,'utf8'), key]);
console.log(r.r.error?JSON.stringify(r.r.error):(r.r.svg.match(new RegExp(re,'g'))||[]).slice(0,10).join('\n')); if(key) console.log(key, r.tv);
await b.close();})();
