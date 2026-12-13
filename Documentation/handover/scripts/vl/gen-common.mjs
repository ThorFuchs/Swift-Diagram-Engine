// Shared helpers for the catalogue generator.
export const SCHEMA = 'https://vega.github.io/schema/vega-lite/v6.json';
export const C = {
  indigo: '#4F46E5', teal: '#0D9488', coral: '#F97362', amber: '#F59E0B', violet: '#8B5CF6', sky: '#0EA5E9',
  rose: '#E11D48', slate: '#334155', muted: '#94A3B8',
  // Lighter indigo for explicit mark colors, so a mark reads on dark backgrounds too.
  indigoMark: '#6366F1',
};
export const PALETTE = [C.indigo, C.teal, C.coral, C.amber, C.violet, C.sky, C.rose];

export function rng(seed) {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
export function normal(rand) {
  const u = Math.max(rand(), 1e-9), v = rand();
  return Math.sqrt(-2 * Math.log(u)) * Math.cos(2 * Math.PI * v);
}
export const r0 = (x) => Math.round(x);
export const r1 = (x) => Math.round(x * 10) / 10;
export const r2 = (x) => Math.round(x * 100) / 100;
export const range = (n, f) => Array.from({ length: n }, (_, i) => f(i));
export const MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
export const DAYS = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

function isObject(v) { return v && typeof v === 'object' && !Array.isArray(v); }
export function merge(a, b) {
  const out = { ...a };
  for (const [k, v] of Object.entries(b)) out[k] = isObject(out[k]) && isObject(v) ? merge(out[k], v) : v;
  return out;
}

// The showcase configuration: shared palette, typography and quiet gridlines. Text colors sit on the keys the
// package's dark theme replaces, so the charts stay readable with VegaLiteTheme.dark.
export function showConfig(extra = {}) {
  return merge({
    view: { stroke: null },
    range: { category: PALETTE },
    title: {
      anchor: 'start', fontSize: 17, fontWeight: 'bold', color: C.slate, offset: 14,
      subtitleColor: '#64748B', subtitleFontSize: 12, subtitlePadding: 6,
    },
    axis: {
      labelColor: '#64748B', titleColor: '#475569', labelFontSize: 11, titleFontSize: 11, titleFontWeight: 'normal',
      gridColor: '#E2E8F0', domainColor: '#CBD5E1', tickColor: '#CBD5E1', labelPadding: 6, titlePadding: 10,
    },
    legend: {
      labelColor: '#475569', titleColor: C.slate, labelFontSize: 11, titleFontSize: 11, titleFontWeight: 'normal',
      symbolType: 'circle',
    },
    header: { labelColor: C.slate, titleColor: C.slate },
    text: { color: C.slate },
  }, extra);
}

export function spec(body) { return { $schema: SCHEMA, ...body }; }
