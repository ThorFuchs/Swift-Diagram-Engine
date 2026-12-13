// node shot.mjs out.png file1.json[:w:h] ...  renders light+dark side by side and screenshots
import fs from 'node:fs'; import { chromium } from '/opt/node22/lib/node_modules/playwright/index.mjs';
import { makeEngine } from './render.mjs';
const render = makeEngine();
const [out, ...files] = process.argv.slice(2);
const cat = JSON.parse(fs.readFileSync('/home/user/swift-echarts/Examples/Catalog/catalog.json','utf8'));
const sizes = Object.fromEntries(cat.types.flatMap(t => t.examples.map(e => [e.file, e.size])));
let html = '<html><body style="margin:0;font:12px sans-serif">';
for (const arg of files) {
  let [f, w, h] = arg.split(':'); const sz = sizes[f.split('/').slice(-2).join('/')] || [760, 480]; w = w || sz[0]; h = h || sz[1];
  const src = fs.readFileSync(f, 'utf8');
  let l, d; try { l = render(src, +w, +h, 'default'); d = render(src, +w, +h, 'dark'); } catch (e) { l = d = `<pre>${e.message}</pre>`; }
  html += `<div style="padding:4px">${f.split('/').slice(-2).join('/')}</div><div style="display:flex"><div style="background:#fff;width:${w}px;height:${h}px">${l}</div><div style="background:#1c1c1e;width:${w}px;height:${h}px">${d}</div></div>`;
}
html += '</body></html>';
const browser = await chromium.launch({ executablePath: '/usr/bin/google-chrome' });
const page = await browser.newPage({ viewport: { width: 1600, height: 600 } });
await page.setContent(html);
await page.screenshot({ path: out, fullPage: true });
await browser.close();
