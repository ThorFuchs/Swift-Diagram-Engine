// node sheet.mjs <light-dir> <dark-dir> <type> <out.html>
import fs from 'node:fs'; import path from 'node:path';
const [light, dark, type, out] = process.argv.slice(2);
const files = fs.readdirSync(light).filter(f => f.startsWith(type + '__')).sort((a,b)=>{const o={simple:0,advanced:1,showcase:2};return o[a.split('__')[1].split('-')[0]]-o[b.split('__')[1].split('-')[0]];});
let html = '<html><body style="margin:0;background:#888;font:12px sans-serif">';
for (const f of files) html += `<div style="display:flex;gap:8px;padding:6px;align-items:flex-start"><div>${f}<br><img style="background:white;max-width:1100px" src="${path.resolve(light,f)}"></div><div>dark<br><img style="max-width:1100px;background:#1e1e1e" src="${path.resolve(dark,f)}"></div></div>`;
fs.writeFileSync(out, html + '</body></html>');
