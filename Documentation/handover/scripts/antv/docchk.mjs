import fs from 'node:fs';
import { createEngine } from './engine.mjs';
const r = createEngine();
const md = fs.readFileSync('/home/user/swift-antv/Documentation/KNOWN-UPSTREAM-ISSUES.md','utf8');
for (const m of md.matchAll(/```json\n([\s\S]*?)```/g)) { const s = JSON.parse(m[1]); for (const th of [null]) { const o = await r(s); console.log(o.failure || `ok ${o.svg.length}`, '|', m[1].slice(0,60).replace(/\n/g,' ')); } }
