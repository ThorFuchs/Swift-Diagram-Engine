import fs from 'node:fs';
import { createEngine } from './engine.mjs';
const root = '/home/user/swift-antv/Examples/Catalog';
const m = JSON.parse(fs.readFileSync(`${root}/catalog.json`, 'utf8'));
const list = m.types.flatMap((t) => t.examples);
const a = createEngine(), b = createEngine();
const first = {};
for (const e of list) { const [w, h] = e.size || [760, 480]; first[e.file] = (await a(fs.readFileSync(`${root}/${e.file}`, 'utf8'), { width: w, height: h })).svg; }
let diff = 0;
for (const e of [...list].reverse()) { const [w, h] = e.size || [760, 480]; const s = (await b(fs.readFileSync(`${root}/${e.file}`, 'utf8'), { width: w, height: h })).svg; if (s !== first[e.file]) { diff++; console.log('DIFF', e.file); } }
console.log(`${list.length} checked, ${diff} differ`);
