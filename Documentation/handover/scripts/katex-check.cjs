const fs = require('fs'), path = require('path');
const katex = require('/home/user/swift-katex/Sources/KaTeX/Resources/katex/katex.min.js');
const dir = process.argv[2]; let pass = 0; const files = fs.readdirSync(dir).filter(f => f.endsWith('.tex')).sort();
for (const f of files) {
  const src = fs.readFileSync(path.join(dir, f), 'utf8');
  try {
    if (/\\(href|url|includegraphics|htmlClass|htmlId|htmlStyle|htmlData)\b|\$/.test(src)) throw new Error('forbidden command or $');
    const html = katex.renderToString(src, { displayMode: true, throwOnError: true, strict: 'ignore' });
    if (html.includes('katex-error')) throw new Error('katex-error in output');
    pass++; console.log(`ok ${f} (${html.length} chars)`);
  } catch (e) { console.log(`FAIL ${f}: ${e.message}`); }
}
console.log(`${pass}/${files.length} passed with KaTeX ${katex.version}`);
