import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
import { execFileSync } from 'node:child_process';

const resources = '/home/user/swift-plantuml/Sources/PlantUML/Resources';
const gv = '/tmp/claude-0/s/705305749224/scratchpad/gvcheck/target/debug/gvcheck';
const [dir, out, mode, darkArg] = process.argv.slice(2); const dark = darkArg === 'dark';
const useGraphviz = mode !== 'smetana';
let gvCalls = 0;

function measureText(font, text) {
  const size = Number(/(\d+(?:\.\d+)?)px/.exec(font)?.[1] ?? 12);
  let width = 0;
  for (const ch of text) width += /[iljtf.,:;'|!]/.test(ch) ? 0.28 : /[mwMW]/.test(ch) ? 0.83 : /[A-Z]/.test(ch) ? 0.67 : 0.55;
  return [width * size, size * 0.72, size * 0.2, size * 0.905, size * 0.212];
}
function createEngine() {
  const context = vm.createContext({}, { codeGeneration: { strings: false, wasm: false } });
  context.__measureText = measureText;
  context.__loadBundled = (name) => {
    if (!['themes.js', 'openiconic.js', 'emoji.js'].includes(name)) return false;
    vm.runInContext(fs.readFileSync(path.join(resources, 'plantuml', name), 'utf8'), context, { filename: name });
    return true;
  };
  if (useGraphviz) context.__graphviz = (dot, engine) => {
    gvCalls++;
    try { return { svg: execFileSync(gv, ['-', engine], { input: dot, encoding: 'utf8', stdio: ['pipe', 'pipe', 'pipe'] }) }; }
    catch (e) { return { error: String(e.stderr || e) }; }
  };
  for (const script of ['prelude.js', 'plantuml/plantuml.js', 'host.js']) {
    vm.runInContext(fs.readFileSync(path.join(resources, script), 'utf8'), context, { filename: script });
  }
  return context;
}
async function render(context, source) {
  const state = context.plantumlRender(source, { dark, idPrefix: 'p-', maximumDimension: 16384 });
  for (let step = 0, idle = 0; !state.done; step++) {
    if (step > 1_000_000) throw new Error('did not complete');
    await Promise.resolve();
    idle = context.__runTimer() ? 0 : idle + 1;
    if (idle > 8) throw new Error('stopped without result');
  }
  return state.result;
}
// Mirrors PlantUMLSource.prepare checks.
function precheck(src) {
  const starts = [];
  for (const line of src.split(/\r\n|\r|\n/)) {
    const t = line.trimStart().toLowerCase();
    if (t.startsWith('@start')) starts.push(t);
    if (t.startsWith('!include') || t.startsWith('!import')) return 'include';
    if (t.startsWith('!theme') && / from /i.test(t)) return 'theme from';
    if (/%load_json|<img:/i.test(t)) return 'load_json/img';
  }
  if (starts.length !== 1) return 'start count ' + starts.length;
  return null;
}
const engine = createEngine();
let pass = 0, files = fs.readdirSync(dir, { recursive: true }).filter(f => f.endsWith('.puml')).sort();
for (const f of files) {
  const src = fs.readFileSync(path.join(dir, f), 'utf8');
  const pre = precheck(src);
  if (pre) { console.log(`FAIL ${f}: precheck ${pre}`); continue; }
  const before = gvCalls;
  const r = await render(engine, src);
  if (typeof r.svg !== 'string') { console.log(`FAIL ${f}: ${r.failure}`); continue; }
  const err = /\[From [^<]*\(line \d+\)/.exec(r.svg) || /Syntax Error|cannot include|An error has occured|not available|not supported|not recognized|Unsupported/i.exec(r.svg);
  if (out) { fs.mkdirSync(out, { recursive: true }); fs.writeFileSync(path.join(out, f.replaceAll('/', '__').replace('.puml', '.svg')), r.svg); }
  const dims = /width="([\d.]+)px"[^>]*height="([\d.]+)px"|viewBox="0 0 ([\d.]+) ([\d.]+)"/.exec(r.svg);
  if (err) {
    const texts = [...r.svg.matchAll(/<text[^>]*>([^<]*)<\/text>/g)].map(m => m[1]).slice(0, 12).join(' | ');
    console.log(`FAIL ${f}: ${texts}`);
  } else { pass++; console.log(`ok ${f} ${r.svg.length}B ${dims ? dims.slice(1).filter(Boolean).join('x') : ''} graphviz-calls=${gvCalls - before} ${r.messages.length ? 'messages=' + JSON.stringify(r.messages).slice(0, 200) : ''}`); }
}
console.log(`${pass}/${files.length} passed (${useGraphviz ? 'Graphviz via graphviz-pure' : 'Smetana fallback'})`);
