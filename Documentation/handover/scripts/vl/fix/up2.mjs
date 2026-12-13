import fs from 'node:fs';
const src=fs.readFileSync('up.mjs','utf8').replace(/const cases=\{[^]*?\n\};/, `const cases={
 medianBoth:{data:{values:vals},layer:[{mark:'point',encoding:{y:{field:'k',type:'nominal',sort:{op:'median',field:'v'}},x:{field:'v',type:'quantitative'}}},{mark:'tick',encoding:{y:{field:'k',type:'nominal',sort:{op:'median',field:'v'}},x:{field:'v',type:'quantitative'}}}]},
 medianOne:{data:{values:vals},layer:[{mark:'point',encoding:{y:{field:'k',type:'nominal',sort:{op:'median',field:'v'}},x:{field:'v',type:'quantitative'}}},{mark:'tick',encoding:{y:{field:'k',type:'nominal'},x:{field:'v',type:'quantitative'}}}]},
 minOne:{data:{values:vals},layer:[{mark:'point',encoding:{y:{field:'k',type:'nominal',sort:{op:'max',field:'v'}},x:{field:'v',type:'quantitative'}}},{mark:'tick',encoding:{y:{field:'k',type:'nominal'},x:{field:'v',type:'quantitative'}}}]},
 sortArrayOne:{data:{values:vals},layer:[{mark:'point',encoding:{y:{field:'k',type:'nominal',sort:['c','a','b']},x:{field:'v',type:'quantitative'}}},{mark:'tick',encoding:{y:{field:'k',type:'nominal',sort:'descending'},x:{field:'v',type:'quantitative'}}}]},
 sortXOne:{data:{values:vals},layer:[{mark:'bar',encoding:{y:{field:'k',type:'nominal',sort:'-x'},x:{field:'v',type:'quantitative',aggregate:'max'}}},{mark:'text',encoding:{y:{field:'k',type:'nominal'},x:{field:'v',type:'quantitative',aggregate:'max'},text:{field:'k'}}}]},
};`);
fs.writeFileSync('up2.gen.mjs',src);
