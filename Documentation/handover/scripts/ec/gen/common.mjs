export const C = { indigo: '#4F46E5', teal: '#0D9488', coral: '#F97362', amber: '#F59E0B', violet: '#8B5CF6', sky: '#0EA5E9', rose: '#E11D48', slate: '#334155' };
export const D = { indigo: '#818CF8', teal: '#2DD4BF', coral: '#FDA4AF', amber: '#FCD34D', violet: '#C4B5FD', sky: '#7DD3FC', rose: '#FB7185' };
export const PALETTE = [C.indigo, C.teal, C.coral, C.amber, C.violet, C.sky, C.rose];
export const vgrad = (top, bottom, x2 = 0, y2 = 1) => ({ type: 'linear', x: 0, y: 0, x2, y2, colorStops: [{ offset: 0, color: top }, { offset: 1, color: bottom }] });
export const hgrad = (left, right) => vgrad(left, right, 1, 0);
export const rgba = (hex, a) => { const n = parseInt(hex.slice(1), 16); return `rgba(${n >> 16}, ${(n >> 8) & 255}, ${n & 255}, ${a})`; };
export function rng(seed) { let s = seed | 0; return () => { s = (s + 0x6D2B79F5) | 0; let t = s; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }
export const round = (v, d = 0) => Math.round(v * 10 ** d) / 10 ** d;
export const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
export const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
export const tip = (trigger = 'axis') => ({ trigger });
// A neutral, mode-independent hairline color.
export const hair = 'rgba(128, 128, 128, 0.25)';
export const ex = (tier, slug, title, summary, features, spec, opts = {}) => ({ tier, slug, title, summary, features, spec, darkSafe: opts.darkSafe ?? true, size: opts.size ?? [760, 480] });
