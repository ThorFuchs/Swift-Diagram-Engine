const fs=require('fs'),path=require('path');const katex=require('/home/user/swift-katex/Sources/KaTeX/Resources/katex/katex.min.js');
const root=process.argv[2], dark=process.argv[3]==='dark';const cat=JSON.parse(fs.readFileSync(path.join(root,'catalog.json')));
let h=`<html><head><meta charset=utf-8><link rel=stylesheet href="file:///home/user/swift-katex/Sources/KaTeX/Resources/katex/katex.min.css"><style>body{font-family:sans-serif;background:${dark?'#1c1c1e':'#fff'};color:${dark?'#eee':'#000'};width:1000px} .c{border:1px solid #888;margin:8px;padding:4px} .katex{font-size:1.2em}</style></head><body>`;
for(const t of cat.types)for(const e of t.examples){h+=`<div class=c><b>${e.file}</b>`+katex.renderToString(fs.readFileSync(path.join(root,e.file),'utf8'),{displayMode:true,strict:'ignore'})+'</div>'}
fs.writeFileSync(process.argv[4],h+'</body></html>');
