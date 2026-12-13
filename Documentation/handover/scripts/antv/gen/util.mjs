export const P = ['#4F46E5', '#0D9488', '#F97362', '#F59E0B', '#8B5CF6', '#0EA5E9', '#E11D48'];
export const PD = ['#818CF8', '#2DD4BF', '#FDA4AF', '#FCD34D', '#C4B5FD', '#7DD3FC', '#FB7185'];
export function rng(seed) {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6D2B79F5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
export function normal(r, mean = 0, sd = 1) {
  const u = 1 - r(), v = r();
  return mean + sd * Math.sqrt(-2 * Math.log(u)) * Math.cos(2 * Math.PI * v);
}
export const round = (x, d = 1) => Math.round(x * 10 ** d) / 10 ** d;
export const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
// example(tier, slug, title, summary, features, spec, opts)
export function ex(tier, slug, title, summary, features, spec, { darkSafe = true, size } = {}) {
  return { tier, slug, title, summary, features, spec, darkSafe, size };
}
