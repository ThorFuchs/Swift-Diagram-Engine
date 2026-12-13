import fs from 'node:fs';
import path from 'node:path';
const CAT = '/home/user/swift-vega-lite/Examples/Catalog';
const parts = ['./gen-marks1.mjs', './gen-marks2.mjs', './gen-compose.mjs'].filter((p) => fs.existsSync(new URL(p, import.meta.url)));
const types = [];
for (const p of parts) types.push(...(await import(p)).default);
for (const dir of fs.readdirSync(CAT, { withFileTypes: true })) if (dir.isDirectory()) fs.rmSync(path.join(CAT, dir.name), { recursive: true });
const manifest = { schemaVersion: 1, engine: 'vegalite', tiers: ['simple', 'advanced', 'showcase'], types: [] };
for (const t of types) {
  const entry = { id: t.id, title: t.title, symbol: t.symbol, summary: t.summary, examples: [] };
  fs.mkdirSync(path.join(CAT, t.id), { recursive: true });
  for (const e of t.examples) {
    const file = `${t.id}/${e.tier}-${e.slug}.json`;
    fs.writeFileSync(path.join(CAT, file), JSON.stringify(e.spec, null, 2) + '\n');
    entry.examples.push({ file, tier: e.tier, title: e.title, summary: e.summary, features: e.features, darkSafe: e.darkSafe });
  }
  manifest.types.push(entry);
}
fs.writeFileSync(path.join(CAT, 'catalog.json'), JSON.stringify(manifest, null, 2) + '\n');
console.log(`${types.length} types, ${types.reduce((s, t) => s + t.examples.length, 0)} examples`);
