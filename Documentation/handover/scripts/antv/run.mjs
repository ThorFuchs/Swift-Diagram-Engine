import fs from 'node:fs'; import vm from 'node:vm'; import path from 'node:path';
const isBun = typeof Bun !== 'undefined';
const out = (l) => process.stdout.write(l + '\n');
function measureText(font, text) {
  const size = Number(/(\d+(?:\.\d+)?)px/.exec(font)?.[1] ?? 12); let w = 0;
  for (const ch of text) w += /[iljtf.,:;'|!]/.test(ch) ? 0.28 : /[mwMW]/.test(ch) ? 0.83 : /[A-Z]/.test(ch) ? 0.67 : 0.55;
  return [w * size, size * 0.72, size * 0.2, size * 0.905, size * 0.212];
}
let ctx;
const files = ['prelude.js', 'antv.js', 'host.js'];
if (isBun) { ctx = globalThis; globalThis.__measureText = measureText; for (const f of files) (0, eval)(fs.readFileSync(f, 'utf8')); }
else { ctx = vm.createContext({ __measureText: measureText }, { codeGeneration: { strings: false, wasm: false } }); for (const f of files) vm.runInContext(fs.readFileSync(f, 'utf8'), ctx, { filename: f }); }
async function render(spec) {
  const st = ctx.g2Render(JSON.stringify(spec), {});
  for (let i = 0, idle = 0; !st.done; i++) { if (i > 200000) return { failure: 'no completion' }; await Promise.resolve(); idle = ctx.__runTimer() ? 0 : idle + 1; if (idle > 20) return { failure: 'stalled; messages: ' + ctx.__messages.join(' | ') }; }
  return st.result;
}
fs.mkdirSync('out', { recursive: true });
const specs = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
for (const [name, spec] of Object.entries(specs)) {
  const t = performance.now(); const r = await render(spec); const ms = (performance.now() - t).toFixed(0);
  if (r.svg) { fs.writeFileSync(`out/${name}${isBun ? '.bun' : ''}.svg`, r.svg); out(`OK   ${name} ${ms} ms ${r.svg.length} B`); }
  else out(`FAIL ${name}: ${String(r.failure).split('\n').slice(0, 4).join(' / ')}`);
  for (const m of r.messages || []) out(`     ${m.slice(0, 200)}`);
}
