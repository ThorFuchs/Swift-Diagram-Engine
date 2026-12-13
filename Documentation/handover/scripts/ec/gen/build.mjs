// node build.mjs  -> writes /home/user/swift-echarts/Examples/Catalog
import fs from 'node:fs'; import path from 'node:path';
const OUT = '/home/user/swift-echarts/Examples/Catalog';
const parts = ['a', 'b', 'c', 'd'].filter((p) => fs.existsSync(new URL(`./${p}.mjs`, import.meta.url)));
const order = ['line', 'bar', 'pie', 'scatter', 'grids', 'dataset', 'radar', 'heatmap', 'gauge', 'funnel', 'candlestick', 'boxplot',
  'treemap', 'sunburst', 'tree', 'sankey', 'graph', 'polar-bar', 'calendar', 'effect-scatter', 'pictorial-bar', 'parallel',
  'theme-river', 'lines', 'chord', 'matrix'];
const all = {};
for (const p of parts) Object.assign(all, Object.fromEntries(Object.values(await import(`./${p}.mjs`)).filter((t) => t && t.id).map((t) => [t.id, t])));
for (const id of Object.keys(all)) if (!order.includes(id)) throw new Error('unordered ' + id);
fs.rmSync(OUT, { recursive: true, force: true });
const types = [];
for (const id of order) {
  const t = all[id]; if (!t) continue;
  const examples = t.examples.map((e) => {
    if (e.spec.title && !Array.isArray(e.spec.title) && e.spec.title.left === undefined) e.spec.title = { left: 16, ...e.spec.title };
    const file = `${id}/${e.tier}-${e.slug}.json`;
    fs.mkdirSync(path.join(OUT, id), { recursive: true });
    fs.writeFileSync(path.join(OUT, file), JSON.stringify(e.spec, null, 2) + '\n');
    const entry = { file, tier: e.tier, title: e.title, summary: e.summary, features: e.features, darkSafe: e.darkSafe };
    entry.size = e.size;
    return entry;
  });
  types.push({ id, title: t.title, symbol: t.symbol, summary: t.summary, examples });
}
const manifest = { schemaVersion: 1, engine: 'echarts', tiers: ['simple', 'advanced', 'showcase'], types };
fs.writeFileSync(path.join(OUT, 'catalog.json'), JSON.stringify(manifest, null, 2) + '\n');
console.log(types.length, 'types', types.reduce((n, t) => n + t.examples.length, 0), 'examples');
