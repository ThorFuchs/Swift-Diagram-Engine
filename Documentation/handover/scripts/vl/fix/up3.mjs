import fs from 'node:fs';
const src=fs.readFileSync('up.mjs','utf8').replace(/const cases=\{[^]*?\n\};/, `const cases={
 local:{data:{values:[{d:'2026-03-01T00:00',v:1},{d:'2026-03-02T00:00',v:2}]},mark:'text',encoding:{x:{field:'d',type:'ordinal',timeUnit:'monthdate'},text:{field:'d',timeUnit:'monthdate',type:'temporal'}}},
 utc:{data:{values:[{d:'2026-03-01',v:1},{d:'2026-03-02',v:2}]},mark:'text',encoding:{x:{field:'d',type:'ordinal',timeUnit:'utcmonthdate'},text:{field:'d',timeUnit:'utcmonthdate',type:'temporal'}}},
 boxCfg:{data:{values:vals},mark:'boxplot',config:{boxplot:{ticks:{color:'red'}}},encoding:{x:{field:'k',type:'nominal'},y:{field:'v',type:'quantitative'}}},
};`);
fs.writeFileSync('up3.gen.mjs',src);
