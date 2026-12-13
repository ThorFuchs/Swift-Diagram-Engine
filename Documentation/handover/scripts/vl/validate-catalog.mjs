// Validates Examples/Catalog of swift-vega-lite: manifest schema, formatting, Swift pre-checks, and renders
// every example with the bundled engine in light and dark themes. Writes SVGs and contact sheets to ./out.
//   node validate-catalog.mjs [filter]
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';

const REPO = '/home/user/swift-vega-lite';
const CAT = `${REPO}/Examples/Catalog`;
const OUT = path.join(path.dirname(new URL(import.meta.url).pathname), 'out');
const filter = process.argv[2] || '';

const externalPrefixes = ['http:', 'https:', 'file:', 'ftp:', 'blob:', 'javascript:', 'vbscript:', '//'];
function isExternal(value) {
  const text = value.trim().toLowerCase();
  if (externalPrefixes.some((p) => text.startsWith(p)) || text.includes('url(')) return true;
  if (!text.startsWith('data:')) return false;
  const rest = text.slice(5);
  return rest.startsWith(',') || rest.split(/[;,]/)[0].includes('/');
}
function precheck(node, where = '$') {
  if (typeof node === 'string') { if (isExternal(node) && where !== '$.$schema') throw new Error(`external string at ${where}`); return; }
  if (Array.isArray(node)) { node.forEach((v, i) => precheck(v, `${where}[${i}]`)); return; }
  if (node && typeof node === 'object') {
    for (const [k, v] of Object.entries(node)) {
      if (k === 'url' || k === 'href') throw new Error(`rejected key ${k} at ${where}`);
      precheck(v, `${where}.${k}`);
    }
  }
}
const measure = (text, font) => String(text).length * 0.55 * parseFloat((/(\d+(\.\d+)?)px/.exec(font) || [0, 12])[1]);
const res = `${REPO}/Sources/VegaLite/Resources`;
const warnings = [];
const ctx = vm.createContext({ __measureText: measure, console: { warn: (...a) => warnings.push(a.join(' ')), log: () => {}, error: (...a) => warnings.push(a.join(' ')), info: () => {}, debug: () => {} } }, { codeGeneration: { strings: false, wasm: false } });
for (const f of ['prelude.js', 'vega/vega.min.js', 'vega/vega-lite.min.js', 'vega/vega-interpreter.js', 'engine.js']) {
  vm.runInContext(fs.readFileSync(path.join(res, f), 'utf8'), ctx, { filename: f });
}
async function render(source, theme) {
  const state = ctx.vegaLiteRender(source, { theme, fontFamily: 'Helvetica, Arial, sans-serif', lockTheme: true, idPrefix: 'chart', maximumDimension: 8192 });
  for (let i = 0; i < 400 && !state.done; i++) await new Promise((r) => setImmediate(r));
  if (!state.done) throw new Error('render did not finish');
  if (!state.result.svg) throw new Error(state.result.error);
  return state.result;
}

let failures = 0, passes = 0;
const fail = (m) => { failures++; console.log('FAIL ' + m); };
const manifestText = fs.readFileSync(path.join(CAT, 'catalog.json'), 'utf8');
const manifest = JSON.parse(manifestText);
if (manifestText !== JSON.stringify(manifest, null, 2) + '\n') fail('catalog.json not pretty-printed');
if (manifest.engine !== 'vegalite' || manifest.schemaVersion !== 1) fail('manifest header');
const listed = new Set();
const sheet = { light: [], dark: [] };
for (const type of manifest.types) {
  if (!type.id || !type.title || !type.symbol || !type.summary) fail(`type ${type.id} fields`);
  const tiers = type.examples.map((e) => e.tier).join(',');
  if (tiers !== 'simple,advanced,showcase') fail(`type ${type.id} tiers ${tiers}`);
  for (const ex of type.examples) {
    listed.add(ex.file);
    if (!ex.file.startsWith(type.id + '/' + ex.tier + '-') || !ex.file.endsWith('.json')) fail(`${ex.file} naming`);
    if (!(ex.features?.length >= 2 && ex.features.length <= 6)) fail(`${ex.file} features count`);
    if (typeof ex.darkSafe !== 'boolean' || !ex.title || !ex.summary) fail(`${ex.file} fields`);
    if (filter && !ex.file.includes(filter)) continue;
    try {
      const source = fs.readFileSync(path.join(CAT, ex.file), 'utf8');
      const spec = JSON.parse(source);
      if (source !== JSON.stringify(spec, null, 2) + '\n') throw new Error('not pretty-printed with 2 spaces');
      precheck(spec);
      warnings.length = 0;
      const light = await render(source, 'default');
      const dark = await render(source, 'dark');
      if (warnings.length) throw new Error('warnings: ' + warnings.join(' | '));
      const svg = light.svg;
      if (/<(script|foreignObject|image)[\s>]|\son[a-z]+=/i.test(svg)) throw new Error('unsafe content');
      const marks = (svg.match(/<(path|rect|line|circle|polygon|polyline|ellipse)[\s>]/g) || []).length;
      const texts = (svg.match(/<text[\s>]/g) || []).length;
      if (marks + texts < 12) throw new Error(`only ${marks} drawing and ${texts} text elements`);
      if (/NaN|undefined|Infinity/.test(svg)) throw new Error('NaN/undefined in SVG');
      const name = ex.file.replace(/\//g, '__').replace(/\.json$/, '.svg');
      fs.mkdirSync(path.join(OUT, 'light'), { recursive: true });
      fs.mkdirSync(path.join(OUT, 'dark'), { recursive: true });
      fs.writeFileSync(path.join(OUT, 'light', name), svg);
      fs.writeFileSync(path.join(OUT, 'dark', name), dark.svg);
      sheet.light.push([ex.file, name, light.width, light.height]);
      sheet.dark.push([ex.file, name, dark.width, dark.height, ex.darkSafe]);
      passes++;
      console.log(`ok   ${ex.file} (${Math.round(light.width)}x${Math.round(light.height)}, ${marks} marks, ${texts} texts, ${source.length} bytes)`);
    } catch (e) { fail(`${ex.file}: ${e.message}`); }
  }
}
for (const dir of fs.readdirSync(CAT, { withFileTypes: true }).filter((d) => d.isDirectory())) {
  for (const f of fs.readdirSync(path.join(CAT, dir.name))) if (!listed.has(`${dir.name}/${f}`)) fail(`${dir.name}/${f} not listed`);
}
for (const mode of ['light', 'dark']) {
  const bg = mode === 'dark' ? '#1e1e1e' : '#ffffff', fg = mode === 'dark' ? '#ddd' : '#333';
  const html = `<html><body style="background:${bg};color:${fg};font:12px sans-serif;margin:8px">` +
    sheet[mode].map(([f, n, w, h, safe]) => `<div style="display:inline-block;vertical-align:top;margin:6px;border:1px solid #8884"><div>${f}${safe === false ? ' (not darkSafe)' : ''}</div><img src="${mode}/${n}" width="${w}" height="${h}"></div>`).join('') + '</body></html>';
  fs.writeFileSync(path.join(OUT, `${mode}.html`), html);
}
console.log(`${passes} passed, ${failures} failed`);
process.exit(failures ? 1 : 0);
