// Validates Examples/Catalog of Swift-AntV: schema, pre-checks, light and dark renders, XML well-formedness.
//   node validate-catalog.mjs [repo] [filter]
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { createEngine } from './engine.mjs';

const repo = process.argv[2] || '/home/user/swift-antv';
const filter = process.argv[3] || '';
const root = path.join(repo, 'Examples/Catalog');
const OUT = new URL('./out/', import.meta.url).pathname;
fs.mkdirSync(OUT, { recursive: true });

const externalPrefixes = ['http:', 'https:', 'file:', 'ftp:', 'blob:', 'javascript:', 'vbscript:', '//'];
function isExternal(value) {
  const text = value.trim().toLowerCase();
  if (externalPrefixes.some((p) => text.startsWith(p)) || text.includes('url(')) return true;
  if (!text.startsWith('data:')) return false;
  const rest = text.slice(5);
  return rest.startsWith(',') || rest.split(/[;,]/)[0].includes('/');
}
const rejectedKeys = ['src', 'imageMask', 'url', 'href', 'innerHTML', 'render'];
const rejectedTypes = ['fetch', 'custom', 'image', 'html', 'shape', 'heatmap', 'wordCloud'];
function precheck(node, where = '$') {
  if (typeof node === 'string') { if (isExternal(node)) throw new Error(`external string at ${where}`); return; }
  if (Array.isArray(node)) { node.forEach((v, i) => precheck(v, `${where}[${i}]`)); return; }
  if (node && typeof node === 'object') {
    for (const [k, v] of Object.entries(node)) {
      if (rejectedKeys.includes(k)) throw new Error(`rejected key ${k} at ${where}`);
      if (k === 'type' && rejectedTypes.includes(v)) throw new Error(`rejected type ${v} at ${where}`);
      precheck(v, `${where}.${k}`);
    }
  }
}

let failures = 0, passes = 0;
const fail = (what, msg) => { failures++; console.log(`FAIL ${what}: ${msg}`); };

// Schema.
const manifestText = fs.readFileSync(path.join(root, 'catalog.json'), 'utf8');
const manifest = JSON.parse(manifestText);
if (manifestText !== JSON.stringify(manifest, null, 2) + '\n') fail('catalog.json', 'not pretty-printed with 2 spaces');
if (manifest.schemaVersion !== 1 || manifest.engine !== 'antv' || JSON.stringify(manifest.tiers) !== '["simple","advanced","showcase"]') fail('catalog.json', 'header');
const listed = new Set();
const ids = new Set();
for (const t of manifest.types) {
  if (ids.has(t.id)) fail(t.id, 'duplicate id'); ids.add(t.id);
  for (const k of ['id', 'title', 'symbol', 'summary']) if (typeof t[k] !== 'string' || !t[k]) fail(t.id, `missing ${k}`);
  if (JSON.stringify(t.examples.map((e) => e.tier)) !== '["simple","advanced","showcase"]') fail(t.id, 'tiers must be simple, advanced, showcase once each');
  for (const e of t.examples) {
    if (listed.has(e.file)) fail(e.file, 'listed twice'); listed.add(e.file);
    if (!e.file.startsWith(`${t.id}/${e.tier}-`) || !e.file.endsWith('.json')) fail(e.file, 'file name must be <type>/<tier>-<slug>.json');
    if (!Array.isArray(e.features) || e.features.length < 2 || e.features.length > 6) fail(e.file, 'features must have 2-6 entries');
    if (typeof e.darkSafe !== 'boolean' || !e.title || !e.summary) fail(e.file, 'title, summary, darkSafe');
    if (e.size && !(Array.isArray(e.size) && e.size.length === 2)) fail(e.file, 'size');
  }
}
for (const dir of fs.readdirSync(root, { withFileTypes: true }).filter((d) => d.isDirectory())) {
  for (const f of fs.readdirSync(path.join(root, dir.name))) if (!listed.has(`${dir.name}/${f}`)) fail(`${dir.name}/${f}`, 'not in catalog.json');
}

function xmlCheck(file) {
  try { execFileSync('xmllint', ['--noout', '--nonet', file], { stdio: 'pipe' }); } catch (e) { throw new Error('ill-formed XML: ' + String(e.stderr).split('\n')[0]); }
}

const render = createEngine();
for (const t of manifest.types) {
  for (const e of t.examples) {
    if (filter && !e.file.includes(filter)) continue;
    try {
      const source = fs.readFileSync(path.join(root, e.file), 'utf8');
      const spec = JSON.parse(source);
      if (source !== JSON.stringify(spec, null, 2) + '\n') throw new Error('not pretty-printed with 2 spaces');
      precheck(spec);
      const [width, height] = e.size || [760, 480];
      const stats = [];
      for (const theme of [null, 'dark']) {
        const r = await render(source, { width, height, theme });
        if (!r.svg) throw new Error(`${theme || 'light'}: ${r.failure} ${JSON.stringify(r.messages || [])}`);
        if (r.asyncErrors.length) throw new Error(`${theme || 'light'}: async error ${r.asyncErrors.join('; ')}`);
        if ((r.messages || []).length) throw new Error(`${theme || 'light'}: messages ${JSON.stringify(r.messages)}`);
        const svg = r.svg;
        if (!svg.startsWith('<svg')) throw new Error('no root');
        if (/<(script|foreignObject|image)[\s>]|\son[a-z]+=/i.test(svg)) throw new Error('unsafe content');
        if (/\sstyle="/.test(svg)) throw new Error('CSS left in the SVG');
        if (/<[A-Za-z][^<>]*\s[\w:-]+=[^"'\s>]/.test(svg)) throw new Error('unquoted attribute');
        for (const m of svg.matchAll(/url\(([^)]*)\)/g)) if (!m[1].startsWith('#c-')) throw new Error('external url ' + m[1]);
        if (/NaN|undefined|\[object|function |native code/.test(svg)) throw new Error('NaN/undefined/function text in SVG');
        const marks = (svg.match(/<(path|rect|line|circle|polygon|polyline|ellipse)[\s>]/g) || []).length;
        if (marks < 10) throw new Error(`only ${marks} drawing elements`);
        const name = e.file.replace(/\//g, '__').replace(/\.json$/, '') + (theme ? '-dark' : '');
        const out = path.join(OUT, name + '.svg');
        fs.writeFileSync(out, svg);
        xmlCheck(out);
        stats.push(`${marks} marks`);
      }
      passes++;
      console.log(`ok   ${e.file} (${stats.join(', ')})`);
    } catch (err) {
      fail(e.file, err.message.slice(0, 300));
    }
  }
}
console.log(`${passes} passed, ${failures} failed`);
process.exit(failures ? 1 : 0);
