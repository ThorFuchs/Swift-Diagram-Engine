// node validate-catalog.mjs [repo]  -- validates Examples/Catalog of Swift-ECharts like validate.mjs, light and dark
import fs from 'node:fs'; import path from 'node:path';
import { makeEngine } from './render.mjs';
const ROOT = (process.argv[2] || '/home/user/swift-echarts') + '/Examples/Catalog';
const render = makeEngine();
const prefixes = ['image://', 'http:', 'https:', 'data:', 'file:', 'ftp:', 'blob:', 'javascript:', '//'];
function precheck(node, where = '$', parent = null) {
  if (typeof node === 'string') { const t = node.trim().toLowerCase(); if (prefixes.some((p) => t.startsWith(p)) || t.includes('url(')) throw new Error(`external string at ${where}`); return; }
  if (Array.isArray(node)) return node.forEach((v, i) => precheck(v, `${where}[${i}]`, parent));
  if (node && typeof node === 'object') for (const [k, v] of Object.entries(node)) {
    const axisLink = k === 'link' && parent === 'axisPointer' && v !== null && typeof v === 'object';
    if ((k === 'link' || k === 'sublink') && !axisLink) throw new Error(`link key at ${where}`);
    precheck(v, `${where}.${k}`, k);
  }
}
const LOCKED = ['backgroundColor', 'darkMode', 'textStyle'];
const cat = JSON.parse(fs.readFileSync(path.join(ROOT, 'catalog.json'), 'utf8'));
let pass = 0, fail = 0; const listed = new Set();
const err = (m) => { fail++; console.log('FAIL ' + m); };
if (cat.schemaVersion !== 1 || cat.engine !== 'echarts' || JSON.stringify(cat.tiers) !== '["simple","advanced","showcase"]') err('manifest header');
for (const t of cat.types) {
  if (JSON.stringify(t.examples.map((e) => e.tier)) !== JSON.stringify(cat.tiers)) err(`${t.id}: tiers`);
  for (const e of t.examples) {
    listed.add(e.file);
    try {
      if (!e.file.startsWith(t.id + '/' + e.tier + '-') || !e.file.endsWith('.json')) throw new Error('file name');
      if (!(e.features.length >= 2 && e.features.length <= 6)) throw new Error('features count ' + e.features.length);
      const src = fs.readFileSync(path.join(ROOT, e.file), 'utf8'); const spec = JSON.parse(src);
      if (src !== JSON.stringify(spec, null, 2) + '\n') throw new Error('not 2-space pretty');
      precheck(spec);
      for (const k of LOCKED) if (k in spec) throw new Error(`top-level ${k} is ignored under lockTheme`);
      const [w, h] = e.size;
      for (const theme of ['default', 'dark']) {
        const svg = render(src, w, h, theme);
        if (/<(script|foreignObject|image)[\s>]|\son[a-z]+=/i.test(svg)) throw new Error('unsafe content');
        const marks = (svg.match(/<(path|rect|line|circle|polygon|polyline|ellipse)[\s>]/g) || []).length;
        if (marks < 10) throw new Error(`${theme}: only ${marks} marks`);
        if (/NaN|undefined|Infinity/.test(svg)) throw new Error(`${theme}: NaN/undefined in SVG`);
        if (/\{[a-z]+\|/.test(svg)) throw new Error(`${theme}: unresolved rich text in SVG`);
      }
      pass++; console.log(`ok   ${e.file}`);
    } catch (x) { err(`${e.file}: ${x.message}`); }
  }
}
for (const d of fs.readdirSync(ROOT, { withFileTypes: true })) if (d.isDirectory()) for (const f of fs.readdirSync(path.join(ROOT, d.name))) if (!listed.has(`${d.name}/${f}`)) err(`${d.name}/${f}: not listed`);
console.log(`${pass} passed, ${fail} failed`); process.exit(fail ? 1 : 0);
