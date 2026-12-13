const { chromium } = require('playwright'); const fs = require('fs');
(async () => {
  const b = await chromium.launch(); const p = await b.newPage();
  await p.setContent('<html><body></body></html>');
  await p.addScriptTag({ content: fs.readFileSync('antv.js', 'utf8') });
  const specs = JSON.parse(fs.readFileSync('gallery.json', 'utf8'));
  fs.mkdirSync('ref', { recursive: true });
  for (const [name, spec] of Object.entries(specs)) {
    const svg = await p.evaluate(async (spec) => {
      const { Chart, Canvas, SVGRenderer } = window.__antv;
      const strip = (n) => Array.isArray(n) ? n.map(strip) : (n && typeof n === 'object') ? Object.fromEntries(Object.entries(n).map(([k, v]) => [k, k === 'children' ? strip(v) : v]).concat(typeof n.type === 'string' ? [['animate', false]] : [])) : n;
      const div = document.createElement('div'); document.body.appendChild(div);
      const canvas = new Canvas({ container: div, width: 640, height: 480, renderer: new SVGRenderer(), devicePixelRatio: 1 });
      const chart = new Chart({ canvas, width: 640, height: 480, autoFit: false });
      chart.options(Object.assign({}, strip(spec), { width: 640, height: 480, autoFit: false }));
      await chart.render(); const s = new XMLSerializer().serializeToString(div.firstChild); chart.destroy(); div.remove(); return s;
    }, spec);
    fs.writeFileSync(`ref/${name}.svg`, svg);
  }
  await b.close();
})();
