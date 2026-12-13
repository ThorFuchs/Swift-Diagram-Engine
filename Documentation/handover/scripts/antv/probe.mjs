import { createEngine } from './engine.mjs';
import fs from 'node:fs';
const render = createEngine();
const specs = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
fs.mkdirSync('probe-out', { recursive: true });
for (const [name, spec] of Object.entries(specs)) {
  for (const theme of [null, 'dark']) {
    const r = await render(spec, { theme });
    if (!r.svg) { console.log('FAIL', name, theme, r.failure, JSON.stringify(r.messages||[])); break; }
    const marks = (r.svg.match(/<(path|rect|line|circle|polygon|polyline|ellipse)[\s>]/g) || []).length;
    fs.writeFileSync(`probe-out/${name}${theme?'-dark':''}.svg`, r.svg);
    console.log(r.asyncErrors.length ? 'ASYNC-ERR ' + r.asyncErrors.join('; ').slice(0,150) : 'ok', name, theme, marks, r.svg.length, JSON.stringify(r.messages||[]).slice(0,200));
  }
}
