// Writes the catalogue into the repository: node gen.mjs <repo>
import fs from 'node:fs';
import path from 'node:path';
const repo = process.argv[2] || '/home/user/swift-antv';
const parts = await Promise.all(['a', 'b', 'c'].filter((p) => fs.existsSync(new URL(`./gen/${p}.mjs`, import.meta.url))).map((p) => import(`./gen/${p}.mjs`)));
const types = parts.flatMap((m) => m.default);
const root = path.join(repo, 'Examples/Catalog');
for (const t of types) fs.rmSync(path.join(root, t.id), { recursive: true, force: true });
const manifest = { schemaVersion: 1, engine: 'antv', tiers: ['simple', 'advanced', 'showcase'], types: [] };
for (const t of types) {
  fs.mkdirSync(path.join(root, t.id), { recursive: true });
  const entry = { id: t.id, title: t.title, symbol: t.symbol, summary: t.summary, examples: [] };
  for (const e of t.examples) {
    const file = `${t.id}/${e.tier}-${e.slug}.json`;
    fs.writeFileSync(path.join(root, file), JSON.stringify(e.spec, null, 2) + '\n');
    const item = { file, tier: e.tier, title: e.title, summary: e.summary, features: e.features, darkSafe: e.darkSafe };
    if (e.size) item.size = e.size;
    entry.examples.push(item);
  }
  manifest.types.push(entry);
}
fs.writeFileSync(path.join(root, 'catalog.json'), JSON.stringify(manifest, null, 2) + '\n');
console.log(`${types.length} types, ${types.reduce((n, t) => n + t.examples.length, 0)} examples`);
