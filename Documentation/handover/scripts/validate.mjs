// Renders every gallery example of one or all engines with the bundled engines, the way the Swift packages do,
// and fails on a pre-check violation, an engine error, or an SVG without real marks.
//   node validate.mjs [vegalite|echarts|antv ...]   (SVGs go to ./out/<engine>/)
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';

const HOME = '/home/user';
const EXAMPLES = `${HOME}/swift-diagram-gallery/Sources/DiagramGallery/Resources/Examples`;
const OUT = path.join(path.dirname(new URL(import.meta.url).pathname), 'out');

// The Swift pre-checks (ChartSource / G2Spec), mirrored.
const externalPrefixes = ['http:', 'https:', 'file:', 'ftp:', 'blob:', 'javascript:', 'vbscript:', '//'];
function isExternal(value, engine) {
  const text = value.trim().toLowerCase();
  const prefixes = engine === 'echarts' ? ['image://', 'http:', 'https:', 'data:', 'file:', 'ftp:', 'blob:', 'javascript:', '//'] : externalPrefixes;
  if (prefixes.some((p) => text.startsWith(p)) || text.includes('url(')) return true;
  if (engine === 'echarts' || !text.startsWith('data:')) return false;
  const rest = text.slice(5);
  return rest.startsWith(',') || rest.split(/[;,]/)[0].includes('/');
}
const rejectedKeys = { vegalite: ['url', 'href'], echarts: ['link', 'sublink'],
  antv: ['src', 'imageMask', 'url', 'href', 'innerHTML', 'render'] };
const rejectedTypes = { antv: ['fetch', 'custom', 'image', 'html', 'shape', 'heatmap', 'wordCloud'] };
function precheck(engine, node, where = '$') {
  if (typeof node === 'string') { if (isExternal(node, engine) && where !== '$.$schema') throw new Error(`external string at ${where}`); return; }
  if (Array.isArray(node)) { node.forEach((v, i) => precheck(engine, v, `${where}[${i}]`)); return; }
  if (node && typeof node === 'object') {
    for (const [k, v] of Object.entries(node)) {
      if ((rejectedKeys[engine] || []).includes(k)) throw new Error(`rejected key ${k} at ${where}`);
      if (k === 'type' && (rejectedTypes[engine] || []).includes(v)) throw new Error(`rejected type ${v} at ${where}`);
      precheck(engine, v, `${where}.${k}`);
    }
  }
}

const measure = (text, font) => String(text).length * 0.55 * parseFloat((/(\d+(\.\d+)?)px/.exec(font) || [0, 12])[1]);

function vegaLite() {
  const res = `${HOME}/swift-vega-lite/Sources/VegaLite/Resources`;
  const ctx = vm.createContext({ __measureText: measure }, { codeGeneration: { strings: false, wasm: false } });
  for (const f of ['prelude.js', 'vega/vega.min.js', 'vega/vega-lite.min.js', 'vega/vega-interpreter.js', 'engine.js']) {
    vm.runInContext(fs.readFileSync(path.join(res, f), 'utf8'), ctx, { filename: f });
  }
  return async (source, width, height) => {
    const state = ctx.vegaLiteRender(source, { theme: 'default', fontFamily: 'sans-serif', lockTheme: true, idPrefix: 'chart', maximumDimension: 8192 });
    for (let i = 0; i < 200 && !state.done; i++) await new Promise((r) => setImmediate(r));
    if (!state.done) throw new Error('render did not finish');
    if (!state.result.svg) throw new Error(state.result.error);
    return state.result.svg;
  };
}

function echarts() {
  const res = `${HOME}/swift-echarts/Sources/ECharts/Resources`;
  const ctx = vm.createContext({ __measureText: measure }, { codeGeneration: { strings: false, wasm: false } });
  for (const f of ['engine.js', 'echarts/echarts.min.js']) vm.runInContext(fs.readFileSync(path.join(res, f), 'utf8'), ctx, { filename: f });
  return async (source, width, height) => {
    const r = ctx.echartsSVG(source, { width, height, theme: 'default', fontFamily: 'sans-serif', lockTheme: true, idPrefix: 'chart' });
    if (!r.svg) throw new Error(r.error);
    return r.svg;
  };
}

function antv() {
  const res = `${HOME}/swift-antv/Sources/AntV/Resources`;
  const ctx = vm.createContext({}, { codeGeneration: { strings: false, wasm: false } });
  ctx.__measureText = (font, text) => {
    const size = Number(/(\d+(?:\.\d+)?)px/.exec(font)?.[1] ?? 12);
    let w = 0;
    for (const ch of text) w += /[iljtf.,:;'|!]/.test(ch) ? 0.28 : /[mwMW]/.test(ch) ? 0.83 : /[A-Z]/.test(ch) ? 0.67 : 0.55;
    return [w * size, size * 0.72, size * 0.2, size * 0.905, size * 0.212];
  };
  for (const f of ['prelude.js', 'antv/antv.js', 'host.js']) vm.runInContext(fs.readFileSync(path.join(res, f), 'utf8'), ctx, { filename: f });
  return async (source, width, height) => {
    const state = ctx.g2Render(source, { width, height, idPrefix: 'c-', theme: null });
    for (let step = 0, idle = 0; !state.done; step++) {
      if (step > 1_000_000) throw new Error('did not complete');
      await Promise.resolve();
      idle = ctx.__runTimer() ? 0 : idle + 1;
      if (idle > 8) throw new Error('stopped without a result');
    }
    if (!state.result.svg) throw new Error(state.result.failure + ' ' + JSON.stringify(state.result.messages || []));
    return state.result.svg;
  };
}

const engines = { vegalite: [vegaLite, 0, 0], echarts: [echarts, 720, 480], antv: [antv, 720, 480] };
const selected = process.argv.slice(2).length ? process.argv.slice(2) : Object.keys(engines);
let failures = 0, passes = 0;
for (const engine of selected) {
  const [make, width, height] = engines[engine];
  const render = make();
  const dir = path.join(EXAMPLES, engine);
  const manifest = JSON.parse(fs.readFileSync(path.join(dir, 'sections.json'), 'utf8'));
  const listed = manifest.sections.flatMap((s) => s.examples.map((e) => e.file));
  const onDisk = fs.readdirSync(dir).filter((f) => f.endsWith('.json') && f !== 'sections.json');
  for (const f of onDisk) if (!listed.includes(f)) { failures++; console.log(`FAIL ${engine}/${f}: not in sections.json`); }
  fs.mkdirSync(path.join(OUT, engine), { recursive: true });
  for (const file of listed) {
    try {
      const source = fs.readFileSync(path.join(dir, file), 'utf8');
      const spec = JSON.parse(source);
      if (source !== JSON.stringify(spec, null, 2) + '\n') throw new Error('not pretty-printed with 2 spaces');
      precheck(engine, spec);
      const svg = await render(source, width, height);
      if (!svg.startsWith('<svg')) throw new Error('no root');
      if (/<(script|foreignObject|image)[\s>]|\son[a-z]+=/i.test(svg)) throw new Error('unsafe content');
      const marks = (svg.match(/<(path|rect|line|circle|polygon|polyline|ellipse)[\s>]/g) || []).length;
      const texts = (svg.match(/<text[\s>]/g) || []).length;
      if (marks < 10) throw new Error(`only ${marks} drawing elements`);
      if (/NaN|undefined/.test(svg)) throw new Error('NaN/undefined in SVG');
      fs.writeFileSync(path.join(OUT, engine, file.replace(/\.json$/, '.svg')), svg);
      passes++;
      console.log(`ok   ${engine}/${file} (${marks} marks, ${texts} texts, ${svg.length} bytes)`);
    } catch (e) {
      failures++;
      console.log(`FAIL ${engine}/${file}: ${e.message}`);
    }
  }
}
console.log(`${passes} passed, ${failures} failed`);
process.exit(failures ? 1 : 0);
