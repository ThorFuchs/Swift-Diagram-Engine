import { createEngine } from './engine.mjs';
const spec = {"type":"forceGraph","data":{"value":{"nodes":[{"id":"a"},{"id":"b"},{"id":"c"},{"id":"d"},{"id":"e"}],"links":[{"source":"a","target":"b"},{"source":"b","target":"c"},{"source":"a","target":"d"},{"source":"d","target":"e"}]}},"encode":{"color":"id"}};
const other = {"type":"interval","data":[{"x":"a","y":1}],"encode":{"x":"x","y":"y"},"transform":[{"type":"jitterX"}]};
const r1 = createEngine(), r2 = createEngine();
const a = (await r1(spec)).svg;
const b = (await r1(spec)).svg;
await r2(other); await r2(other);
const c = (await r2(spec)).svg;
console.log(a === b, a === c);
