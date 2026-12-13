import fs from 'node:fs';
import { createEngine } from './engine.mjs';
const r = createEngine();
const p2 = JSON.parse(fs.readFileSync('p2.json','utf8'));
for (const k of ['conn1','conn2']) { const o = await r(p2[k]); console.log(k, o.failure, o.svg?.length, o.asyncErrors); }
