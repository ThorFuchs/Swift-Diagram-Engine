import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
const res = '/tmp/claude-0/s/705305749224/scratchpad/oldres';
export const asyncErrors = [];
process.on('unhandledRejection', (e) => { asyncErrors.push(String((e && e.message) || e)); if (process.env.STACK) console.log(e.stack); });
process.on('uncaughtException', (e) => { asyncErrors.push(String((e && e.message) || e)); if (process.env.STACK) console.log(e.stack); });
export function createEngine() {
  const ctx = vm.createContext({}, { codeGeneration: { strings: false, wasm: false } });
  ctx.__measureText = (font, text) => {
    const size = Number(/(\d+(?:\.\d+)?)px/.exec(font)?.[1] ?? 12);
    let w = 0;
    for (const ch of text) w += /[iljtf.,:;'|!]/.test(ch) ? 0.28 : /[mwMW]/.test(ch) ? 0.83 : /[A-Z]/.test(ch) ? 0.67 : 0.55;
    return [w * size, size * 0.72, size * 0.2, size * 0.905, size * 0.212];
  };
  for (const f of ['prelude.js', 'antv/antv.js', 'host.js']) vm.runInContext(fs.readFileSync(path.join(res, f), 'utf8'), ctx, { filename: f });
  return async (source, { width = 760, height = 480, theme = null } = {}) => {
    const state = ctx.g2Render(typeof source === 'string' ? source : JSON.stringify(source), { width, height, idPrefix: 'c-', theme });
    for (let step = 0, idle = 0; !state.done; step++) {
      if (step > 1_000_000) throw new Error('did not complete');
      await Promise.resolve();
      idle = ctx.__runTimer() ? 0 : idle + 1;
      if (idle > 8) throw new Error('stopped without a result');
    }
    // Let late rejections surface.
    for (let i = 0; i < 50; i++) { await new Promise((r) => setImmediate(r)); ctx.__runTimer(); }
    const errors = asyncErrors.splice(0);
    return Object.assign(state.result, { asyncErrors: errors });
  };
}
