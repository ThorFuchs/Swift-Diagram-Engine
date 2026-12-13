// Renders every .tex under a catalogue folder (recursively) with the bundled KaTeX; fails on errors and strict warnings.
const fs = require('fs'), path = require('path');
const katex = require('/home/user/swift-katex/Sources/KaTeX/Resources/katex/katex.min.js');
const root = process.argv[2]; const files = [];
(function walk(d) { for (const e of fs.readdirSync(d, { withFileTypes: true })) { const p = path.join(d, e.name); if (e.isDirectory()) walk(p); else if (p.endsWith('.tex')) files.push(p); } })(root);
files.sort(); let pass = 0;
for (const f of files) {
  const src = fs.readFileSync(f, 'utf8'); const warns = [];
  try {
    if (/\\(href|url|includegraphics|htmlClass|htmlId|htmlStyle|htmlData|ce|pu)\b|\$/.test(src)) throw new Error('forbidden command or $');
    const html = katex.renderToString(src, { displayMode: true, throwOnError: true, strict: (c, m) => { warns.push(c + ': ' + m); return 'ignore'; } });
    if (html.includes('katex-error')) throw new Error('katex-error in output');
    if (warns.length) throw new Error('strict warnings: ' + warns.join('; '));
    pass++; console.log(`ok ${path.relative(root, f)} (${html.length} chars)`);
  } catch (e) { console.log(`FAIL ${path.relative(root, f)}: ${e.message}`); }
}
console.log(`${pass}/${files.length} passed with KaTeX ${katex.version}`); process.exit(pass === files.length ? 0 : 1);
