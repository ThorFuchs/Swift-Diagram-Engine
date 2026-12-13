// node palette-move.mjs file...  -- moves series palettes to a top-level `color`, checks the SVG is unchanged, writes back.
import fs from 'node:fs'; import vm from 'node:vm'; import { measure } from './render.mjs';
const res = '/home/user/swift-echarts/Sources/ECharts/Resources';
const ctx = vm.createContext({ __measureText: measure });
for (const f of ['engine.js', 'echarts/echarts.min.js']) vm.runInContext(fs.readFileSync(`${res}/${f}`, 'utf8'), ctx);
const cat = JSON.parse(fs.readFileSync('/home/user/swift-echarts/Examples/Catalog/catalog.json', 'utf8'));
const size = {}; for (const t of cat.types) for (const e of t.examples) size[e.file] = e.size || [760, 480];
const render = (src, file, theme) => { const [width, height] = size[file]; const r = ctx.echartsSVG(src, { width, height, theme, fontFamily: 'sans-serif', lockTheme: true, idPrefix: 'p' }); if (r.error) throw new Error(r.error); return r.svg; };
const [palette, ...files] = process.argv.slice(2);
for (const file of files) {
  const p = '/home/user/swift-echarts/Examples/Catalog/' + file;
  const src = fs.readFileSync(p, 'utf8'); const spec = JSON.parse(src);
  const color = JSON.parse(palette);
  const out = { color };
  for (const [k, v] of Object.entries(spec)) out[k] = v;
  out.series = spec.series.map((s, i) => {
    const c = s.color; const same = JSON.stringify(c) === JSON.stringify(color) || c === color[i % color.length];
    if (!same) return s; const { color: _, ...rest } = s; return rest;
  });
  const next = JSON.stringify(out, null, 2) + '\n';
  const same = ['default', 'dark'].every((t) => render(src, file, t) === render(next, file, t));
  console.log(file, same ? 'identical' : 'DIFFERENT');
  if (same) fs.writeFileSync(p, next);
}
