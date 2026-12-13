const { chromium } = require('playwright');
(async () => { const b = await chromium.launch(); const p = await b.newPage({ viewport: { width: 1340, height: 1300 } });
await p.goto('file://' + process.cwd() + '/sheet.html'); await p.screenshot({ path: 'sheet.png', fullPage: true }); await b.close(); })();
