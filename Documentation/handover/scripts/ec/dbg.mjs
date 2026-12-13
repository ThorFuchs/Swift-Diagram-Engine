import fs from 'node:fs'; import { makeEngine } from './render.mjs';
const r = makeEngine(); const spec = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
const mod = eval('(' + (process.argv[3] || 's=>s') + ')'); mod(spec);
const svg = r(JSON.stringify(spec), 760, 480); console.log((svg.match(/<path/g)||[]).length, 'paths');
