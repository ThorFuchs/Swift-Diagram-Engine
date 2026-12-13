// SPDX-License-Identifier: Apache-2.0
// Renders a G2 chart specification to SVG with the bundled G2, G and SVG renderer. Loaded after the bundle.
'use strict';
(function () {
  const g = globalThis;
  const { Chart, Canvas, SVGRenderer } = g.__antv;

  // Turns off animation on every mark and view, recursively.
  function withoutAnimation(node) {
    if (Array.isArray(node)) return node.map(withoutAnimation);
    if (!node || typeof node !== 'object') return node;
    const copy = {};
    for (const [key, value] of Object.entries(node)) copy[key] = key === 'children' ? withoutAnimation(value) : value;
    if (typeof copy.type === 'string') copy.animate = false;
    return copy;
  }

  g.g2Render = (specJSON, options) => {
    const state = { done: false, result: null };
    g.__reseed();
    g.__resetTimers();
    g.__messages.length = 0;
    const settle = (result) => {
      if (state.done) return;
      state.done = true;
      state.result = Object.assign(result, { messages: g.__messages.slice() });
    };
    try {
      const spec = withoutAnimation(JSON.parse(specJSON));
      const width = Number(spec.width) || Number(options.width) || 640;
      const height = Number(spec.height) || Number(options.height) || 480;
      const container = g.document.createElement('div');
      g.document.body.appendChild(container);
      const renderer = new SVGRenderer();
      const canvas = new Canvas({
        container,
        width,
        height,
        renderer,
        document: g.document,
        offscreenCanvas: g.document.createElement('canvas'),
        devicePixelRatio: 1,
        requestAnimationFrame: g.requestAnimationFrame,
        cancelAnimationFrame: g.cancelAnimationFrame,
        supportsPointerEvents: false,
        supportsTouchEvents: false,
      });
      const chart = new Chart({ canvas, width, height, autoFit: false });
      chart.options(Object.assign({}, spec, { width, height, autoFit: false }));
      chart.render().then(
        () => {
          try {
            const svg = container.firstChild ? new g.XMLSerializer().serializeToString(container.firstChild) : '';
            settle({ svg, width, height });
          } catch (e) {
            settle({ failure: String(e && e.stack || e) });
          } finally {
            try { chart.destroy(); } catch (e) { /* ignore */ }
            container.remove();
          }
        },
        (e) => { settle({ failure: String(e && e.stack || e) }); container.remove(); },
      );
    } catch (e) {
      settle({ failure: String(e && e.stack || e) });
    }
    return state;
  };
})();
