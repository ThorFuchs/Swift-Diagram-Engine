import { chromium } from '/opt/node-tools/node_modules/playwright/index.mjs';
const b = await chromium.launch({executablePath:'/usr/bin/google-chrome'}); const p = await b.newPage({viewport:{width:1020,height:800}});
for (const n of ['light','dark']) { await p.goto('file:///tmp/claude-0/s/705305749224/scratchpad/kcat/'+n+'.html'); await p.waitForTimeout(800); await p.screenshot({path:'/tmp/claude-0/s/705305749224/scratchpad/kcat/'+n+'.png', fullPage:true}); }
await b.close();
