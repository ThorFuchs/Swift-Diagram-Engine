// Prints a langium grammar from @mermaid-js/parser's generated grammar.ts in EBNF-ish form.
const fs = require('fs');
const src = fs.readFileSync(__dirname + '/../mmsrc/src/language/generated/grammar.ts', 'utf8');
const want = process.argv[2];
const re = /loadGrammarFromJson\('(.*?)'\)\)/g; let m;
while ((m = re.exec(src))) {
  const g = JSON.parse(eval("'" + m[1] + "'")); const nm = (ref) => { const i = /rules@(\d+)/.exec(ref||''); return i ? g.rules[+i[1]].name : (ref||''); };
  if (!g.name.toLowerCase().startsWith(want.toLowerCase())) continue;
  const p = (e) => {
    if (!e) return '';
    const c = e.cardinality || '';
    let s;
    switch (e.$type) {
      case 'Keyword': s = JSON.stringify(e.value); break;
      case 'Assignment': s = e.feature + e.operator + p(e.terminal); break;
      case 'RuleCall': s = nm(e.rule.$ref); break;
      case 'CrossReference': s = '[' + nm(e.type.$ref) + ']'; break;
      case 'Group': s = '(' + e.elements.map(p).join(' ') + ')'; break;
      case 'Alternatives': s = '(' + e.elements.map(p).join(' | ') + ')'; break;
      case 'UnorderedGroup': s = '(' + e.elements.map(p).join(' & ') + ')'; break;
      case 'Action': s = '{' + (e.type?.$ref||e.type||'') + '}'; break;
      case 'RegexToken': s = '/' + e.regex + '/'; break;
      case 'TerminalRuleCall': s = nm(e.rule.$ref); break;
      case 'CharacterRange': s = p(e.left) + '..' + p(e.right); break;
      case 'TerminalAlternatives': s = '(' + e.elements.map(p).join(' | ') + ')'; break;
      case 'TerminalGroup': s = '(' + e.elements.map(p).join(' ') + ')'; break;
      default: s = '<' + e.$type + '>';
    }
    return s + c;
  };
  for (const r of g.rules) console.log((r.$type === 'TerminalRule' ? 'terminal ' : '') + r.name + ' := ' + p(r.definition));
  console.log('imports', JSON.stringify(g.imports || g.usedGrammars));
}
