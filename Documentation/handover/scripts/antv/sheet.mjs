// node sheet.mjs <svgdir> <name1,name2,...> <out.png>  — light SVG left on white, dark SVG right on #111827
import fs from 'node:fs';
import { execFileSync } from 'node:child_process';
const [dir, names, out] = process.argv.slice(2);
const list = names.split(',');
let html = '<html><body style="margin:0;font:12px sans-serif">';
for (const n of list) {
  const l = fs.readFileSync(`${dir}/${n}.svg`, 'utf8'), d = fs.readFileSync(`${dir}/${n}-dark.svg`, 'utf8');
  const fix = (s) => `<img style="width:560px" src="data:image/svg+xml;base64,${Buffer.from(s).toString('base64')}">`;
  html += `<div style="display:flex"><div style="background:#fff;padding:4px">${fix(l)}<div>${n}</div></div><div style="background:#111827;padding:4px;color:#ccc">${fix(d)}</div></div>`;
}
html += '</body></html>';
fs.writeFileSync('/tmp/claude-0/s/705305749224/scratchpad/antv/sheet.html', html);
execFileSync('google-chrome', ['--headless=new', '--no-sandbox', '--disable-gpu', `--screenshot=${out}`, `--window-size=1140,${list.length * 480}`, 'file:///tmp/claude-0/s/705305749224/scratchpad/antv/sheet.html'], { stdio: 'ignore' });
