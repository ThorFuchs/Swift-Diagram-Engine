// Renders every catalogue file with the package defaults (lockTheme true) and runs mermaid.parse on each.
const { chromium } = require('/opt/node22/lib/node_modules/playwright');
const fs = require('fs'), path = require('path');
(async () => {
  const dir = process.argv[2]; const files = [];
  (function walk(d) { for (const f of fs.readdirSync(d).sort()) { const p = path.join(d, f); if (fs.statSync(p).isDirectory()) walk(p); else if (p.endsWith('.mmd')) files.push(p); } })(dir);
  const b = await chromium.launch({ executablePath: '/usr/bin/google-chrome' }); const page = await b.newPage({ viewport: { width: 1200, height: 800 } });
  const logs = []; page.on('console', m => { if (['warning', 'error'].includes(m.type())) logs.push(m.text()); });
  await page.goto('file:///home/user/Swift-Mermaid/Sources/Mermaid/Resources/render.html');
  let parsed = 0, rendered = 0, bad = 0;
  for (const f of files) {
    const src = fs.readFileSync(f, 'utf8');
    const r = await page.evaluate(async (s) => { let p; try { p = !!(await mermaid.parse(s)); } catch (e) { p = String(e.message || e); }
      const r = await window.renderMermaid(s, { id: 'c', theme: 'default', fontFamily: 'sans-serif', lockTheme: true }); return { p, err: r.error && r.error.message }; }, src);
    if (r.p === true) parsed++; else { bad++; console.log('PARSE', f, r.p); }
    if (!r.err) rendered++; else { bad++; console.log('RENDER', f, r.err); }
  }
  console.log(`parse ok ${parsed}/${files.length}, locked render ok ${rendered}/${files.length}, console warnings/errors ${logs.length}`);
  await b.close(); process.exit(bad ? 1 : 0);
})();
