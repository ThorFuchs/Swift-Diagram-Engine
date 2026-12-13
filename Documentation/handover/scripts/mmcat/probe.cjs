const { chromium } = require('/opt/node22/lib/node_modules/playwright');
(async () => {
  const b = await chromium.launch({ executablePath: '/usr/bin/google-chrome' });
  const p = await b.newPage();
  await p.goto('file:///home/user/Swift-Mermaid/Sources/Mermaid/Resources/render.html');
  const kws = process.argv.slice(2);
  for (const k of kws) console.log(k.padEnd(22), JSON.stringify(await p.evaluate(s => window.detectMermaidType(s), k + '\n')));
  await b.close();
})();
