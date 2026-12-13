// Usage: node harness.cjs <catalogDir> <outDir> [filter]
// Renders every .mmd with the repo's render.html in Chrome (light, lockTheme false; dark too) and screenshots.
const { chromium } = require('/opt/node22/lib/node_modules/playwright');
const fs = require('fs'), path = require('path');
const RES = '/home/user/Swift-Mermaid/Sources/Mermaid/Resources/render.html';
const FONT = '-apple-system, "Helvetica Neue", Helvetica, Arial, sans-serif';
(async () => {
  const [dir, out, filter] = process.argv.slice(2);
  fs.mkdirSync(out, { recursive: true });
  const files = [];
  (function walk(d) { for (const f of fs.readdirSync(d).sort()) { const p = path.join(d, f); if (fs.statSync(p).isDirectory()) walk(p); else if (p.endsWith('.mmd')) files.push(p); } })(dir);
  const browser = await chromium.launch({ executablePath: '/usr/bin/google-chrome' });
  const page = await browser.newPage({ deviceScaleFactor: 1, viewport: { width: 1200, height: 800 } });
  let logs = [];
  page.on('console', m => { if (['warning', 'error'].includes(m.type())) logs.push(m.type() + ': ' + m.text()); });
  page.on('pageerror', e => logs.push('pageerror: ' + e.message));
  await page.goto('file://' + RES);
  let ok = 0, bad = 0;
  for (const f of files) {
    const rel = path.relative(dir, f);
    if (filter && !rel.includes(filter)) continue;
    const src = fs.readFileSync(f, 'utf8');
    for (const theme of ['default', 'dark']) {
      logs = [];
      const r = await page.evaluate(([s, t, font]) => window.renderMermaid(s, { id: 'cat', theme: t, fontFamily: font, lockTheme: false }), [src, theme, FONT]);
      const name = rel.replace(/[\/]/g, '__').replace('.mmd', '') + (theme === 'dark' ? '.dark' : '');
      if (r.error || r.optionsError) { bad++; console.log('FAIL', rel, theme, JSON.stringify(r.error || r.optionsError)); continue; }
      const warn = logs.filter(l => !/Download the React DevTools/.test(l));
      ok++;
      console.log('ok  ', rel, theme, r.width + 'x' + r.height, warn.length ? 'LOGS: ' + warn.join(' | ').slice(0, 400) : '');
      await page.evaluate((t) => { document.body.style.background = t === 'dark' ? '#1e1e1e' : '#ffffff'; }, theme);
      const el = await page.$('#box');
      await el.screenshot({ path: path.join(out, name + '.png') });
    }
  }
  console.log(`rendered ${ok}, failed ${bad}`);
  await browser.close();
  process.exit(bad ? 1 : 0);
})();
