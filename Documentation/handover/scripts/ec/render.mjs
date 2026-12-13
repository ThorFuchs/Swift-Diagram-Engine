// render.mjs: shared engine loader. render(source, w, h, theme) -> svg
import fs from 'node:fs'; import vm from 'node:vm';
const res = '/home/user/swift-echarts/Sources/ECharts/Resources';
// rough Helvetica-ish width measure
export const measure = (text, font) => {
  const size = Number(/(\d+(?:\.\d+)?)px/.exec(font)?.[1] ?? 12);
  let w = 0; for (const ch of String(text)) w += /[\u2E80-\u9FFF]/.test(ch) ? 1 : /[iljtf.,:;'|!]/.test(ch) ? 0.28 : /[mwMW]/.test(ch) ? 0.83 : /[A-Z]/.test(ch) ? 0.67 : 0.55;
  return w * size;
};
export function makeEngine() {
  const ctx = vm.createContext({ __measureText: measure }, { codeGeneration: { strings: false, wasm: false } });
  for (const f of ['engine.js', 'echarts/echarts.min.js']) vm.runInContext(fs.readFileSync(`${res}/${f}`, 'utf8'), ctx, { filename: f });
  return (source, width, height, theme = 'default') => {
    const r = ctx.echartsSVG(source, { width, height, theme, fontFamily: '-apple-system, "Helvetica Neue", Helvetica, Arial, sans-serif', lockTheme: true, idPrefix: 'c' + Math.random().toString(36).slice(2, 8) });
    if (!r.svg) throw new Error(r.error);
    return r.svg;
  };
}
