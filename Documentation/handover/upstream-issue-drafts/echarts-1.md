# [Bug] Chord series: default outside labels inherit light palette colours and are unreadable in the light theme

**Version:** Apache ECharts 6.1.0 (npm `echarts@6.1.0`), SVG renderer (also seen with server-side rendering).

**Steps to reproduce**

```js
const chart = echarts.init(null, null, { renderer: 'svg', ssr: true, width: 400, height: 300 });
chart.setOption({
  animation: false,
  series: [{
    type: 'chord',
    data: [{ name: 'Alpha' }, { name: 'Beta' }, { name: 'Gamma' }],
    links: [
      { source: 'Alpha', target: 'Beta', value: 3 },
      { source: 'Beta', target: 'Gamma', value: 2 },
      { source: 'Gamma', target: 'Alpha', value: 1 }
    ]
  }]
});
console.log(chart.renderToSVGString());
```

**Expected**

With the default theme, the default labels of the chord series (shown
`outside` the ring) are readable on a light background, as with other series'
default labels: a text colour with sufficient contrast (WCAG AA asks for 4.5:1
for normal text).

**Actual**

`ChordSeriesModel.defaultOption.label` (`{ show: true, position: 'outside', distance: 5 }`)
has no colour, so each label inherits its node's palette colour. For the
default palette, `Beta` is drawn with `fill="#b6d634"` (contrast 1.7:1 on
white); the palette entries `#ffd10a` (1.5:1), `#ff994d` (2.1:1) and
`#3fbe95` (2.3:1) are similar. The dark theme sets a light grey label colour,
so it is only a light-theme problem.

**Suggestion**

Give the chord label a theme text colour by default (as the dark theme
already does), or document that `label.color` should be set for the light
theme.
