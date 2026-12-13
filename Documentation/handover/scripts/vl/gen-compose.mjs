import { C, PALETTE, rng, normal, r0, r1, r2, range, MONTHS, showConfig, spec } from './gen-common.mjs';

// ---------------------------------------------------------------- layer
const layer = (() => {
  const climate = MONTHS.map((month, i) => ({
    month,
    rain: [92, 71, 64, 48, 41, 35, 28, 39, 55, 84, 101, 98][i],
    temp: [5.2, 5.8, 8.1, 10.9, 14.2, 17.3, 19.6, 19.4, 16.6, 12.8, 8.7, 6.1][i],
  }));
  const rand = rng(97);
  const visits = [];
  for (let week = 1; week <= 52; week++) {
    const season = 900 + 500 * Math.cos((week - 2) / 52 * 2 * Math.PI);
    const reopen = week >= 14 ? 380 : 0;
    const night = week >= 36 && week <= 48 ? 520 * Math.sin((week - 35) / 14 * Math.PI) : 0;
    visits.push({ week, visitors: r0(season + reopen + night + normal(rand) * 110) });
  }
  return {
    id: 'layer', title: 'Layer', symbol: 'square.3.layers.3d',
    summary: 'Several marks drawn on top of each other with shared scales: labels, dual axes and annotations.',
    examples: [
      {
        tier: 'simple', slug: 'bars-with-labels', title: 'Bars with value labels',
        summary: 'A bar layer and a text layer share one encoding block.',
        features: ['layer', 'shared encoding', 'text labels', 'dx offset'], darkSafe: true,
        spec: spec({
          title: 'Books borrowed per branch',
          data: { values: [
            { branch: 'Central', books: 1240 }, { branch: 'Riverside', books: 860 }, { branch: 'Hilltop', books: 530 }, { branch: 'Harbour', books: 710 },
          ] },
          encoding: {
            y: { field: 'branch', type: 'nominal', sort: { op: 'sum', field: 'books', order: 'descending' }, title: null },
            x: { field: 'books', type: 'quantitative', title: 'Books borrowed in May' },
          },
          layer: [
            { mark: 'bar' },
            { mark: { type: 'text', align: 'left', dx: 4 }, encoding: { text: { field: 'books', type: 'quantitative', format: ',' } } },
          ],
        }),
      },
      {
        tier: 'advanced', slug: 'climate-chart', title: 'Climate chart with two axes',
        summary: 'Rain bars and a temperature line on independent y scales, each axis coloured like its mark.',
        features: ['dual axis', 'resolve independent', 'axis on the right', 'coloured axis titles'], darkSafe: true,
        spec: spec({
          title: { text: 'Climate of Port Alder', subtitle: 'Monthly rainfall and mean temperature, 1991–2020 normals' },
          width: 480, height: 260,
          data: { values: climate },
          encoding: { x: { field: 'month', type: 'ordinal', sort: null, title: null, axis: { labelAngle: 0 } } },
          layer: [
            {
              mark: { type: 'bar', color: C.sky, opacity: 0.7, cornerRadiusEnd: 2 },
              encoding: { y: { field: 'rain', type: 'quantitative', title: 'Rainfall (mm)', axis: { titleColor: C.sky } } },
            },
            {
              mark: { type: 'line', color: C.coral, strokeWidth: 3, interpolate: 'monotone', point: { color: C.coral, size: 40 } },
              encoding: { y: { field: 'temp', type: 'quantitative', title: 'Temperature (°C)', axis: { orient: 'right', titleColor: C.coral } } },
            },
          ],
          resolve: { scale: { y: 'independent' } },
        }),
      },
      {
        tier: 'showcase', slug: 'observatory-visitors', title: 'A year at the observatory',
        summary: 'Weekly points, a moving average from a window transform, a shaded season, an event rule and annotations.',
        features: ['window moving average', 'highlighted range with rect', 'event rule', 'annotation text', 'shared palette config'], darkSafe: true,
        spec: spec({
          title: { text: 'Night tours lifted the autumn season', subtitle: 'Weekly visitors to the Hollow Hill observatory, 2026, with a five-week moving average' },
          width: 580, height: 300,
          config: showConfig({ axisX: { grid: false } }),
          layer: [
            {
              data: { values: [{ start: 36, end: 48, label: 'Night tours' }] },
              layer: [
                { mark: { type: 'rect', color: C.violet, opacity: 0.1 }, encoding: { x: { field: 'start', type: 'quantitative' }, x2: { field: 'end' } } },
                {
                  mark: { type: 'text', baseline: 'top', dy: 6, fontSize: 11, fontWeight: 'bold', color: C.violet },
                  encoding: { x: { datum: 42 }, y: { value: 0 }, text: { field: 'label' } },
                },
              ],
            },
            {
              data: { values: [{ week: 14, label: 'Dome reopens' }] },
              layer: [
                { mark: { type: 'rule', color: C.muted, strokeDash: [4, 4] }, encoding: { x: { field: 'week', type: 'quantitative' } } },
                {
                  mark: { type: 'text', align: 'left', baseline: 'top', dx: 5, dy: 6, fontSize: 11, fontStyle: 'italic' },
                  encoding: { x: { field: 'week', type: 'quantitative' }, y: { value: 0 }, text: { field: 'label' } },
                },
              ],
            },
            {
              data: { values: visits },
              transform: [{ window: [{ op: 'mean', field: 'visitors', as: 'average' }], frame: [-2, 2], sort: [{ field: 'week' }] }],
              encoding: { x: { field: 'week', type: 'quantitative', title: 'Week', scale: { domain: [1, 52], nice: false } } },
              layer: [
                { mark: { type: 'circle', color: C.indigoMark, opacity: 0.35, size: 30 }, encoding: { y: { field: 'visitors', type: 'quantitative', title: 'Visitors per week', scale: { domain: [0, 2400] } } } },
                { mark: { type: 'line', color: C.indigoMark, strokeWidth: 3, interpolate: 'monotone' }, encoding: { y: { field: 'average', type: 'quantitative' } } },
              ],
            },
          ],
        }),
      },
    ],
  };
})();

// ---------------------------------------------------------------- facet
const facet = (() => {
  const rand = rng(101);
  const beehives = [];
  for (const apiary of ['Orchard', 'Heath', 'Riverside']) for (let i = 0; i < 6; i++) {
    const frames = r0(4 + rand() * 8);
    beehives.push({ apiary, frames, honey: r1(frames * (apiary === 'Heath' ? 2.1 : 2.8) + normal(rand) * 2) });
  }
  const parks = { 'Alder wood': [12, 0.8], 'Beacon hill': [8, 1.4], 'Clearwater': [15, 1.1], 'Dunmoor': [5, 1.0], 'Eastmere': [10, 0.6], 'Foxglove': [7, 1.2] };
  const parkValues = [];
  for (const [park, [base, summer]] of Object.entries(parks)) MONTHS.forEach((month, i) => {
    parkValues.push({ park, month: i + 1, visitors: r1(base * (1 + summer * Math.sin(Math.PI * i / 11)) + ((i * 3) % 4) * 0.4) });
  });
  const cities = {
    'Port Alder': [[2, 7], [2, 8], [3, 10], [5, 13], [8, 16], [11, 19], [13, 21], [13, 21], [11, 18], [8, 14], [5, 10], [3, 8]],
    'Sunvale': [[4, 13], [5, 15], [7, 18], [10, 21], [14, 26], [18, 31], [21, 34], [21, 33], [17, 29], [13, 23], [8, 17], [5, 13]],
    'Frostfjord': [[-9, -2], [-9, -1], [-6, 3], [-1, 9], [5, 15], [9, 19], [12, 22], [11, 20], [6, 14], [1, 7], [-4, 2], [-7, -1]],
    'Mistral bay': [[7, 14], [7, 15], [9, 17], [11, 19], [14, 23], [18, 27], [21, 30], [21, 30], [18, 27], [14, 22], [10, 18], [8, 15]],
    'Highcairn': [[-5, 2], [-5, 3], [-2, 7], [1, 11], [5, 15], [8, 19], [10, 21], [10, 20], [7, 16], [3, 11], [-1, 6], [-4, 3]],
    'Lagoona': [[22, 30], [22, 31], [23, 31], [23, 30], [22, 29], [21, 28], [20, 28], [21, 29], [22, 30], [22, 31], [22, 31], [22, 30]],
  };
  const climate = [];
  for (const [city, rows] of Object.entries(cities)) rows.forEach(([low, high], i) => climate.push({ city, month: i + 1, low, high, mean: r1((low + high) / 2) }));
  return {
    id: 'facet', title: 'Facet', symbol: 'square.grid.3x2',
    summary: 'Small multiples: one chart per group, laid out in rows, columns or a wrapped grid.',
    examples: [
      {
        tier: 'simple', slug: 'beehives', title: 'Honey by apiary',
        summary: 'A column facet splits one scatter plot into three panels with shared scales.',
        features: ['column facet', 'shared scales', 'header labels'], darkSafe: true,
        spec: spec({
          title: 'Honey harvest per hive',
          data: { values: beehives },
          mark: 'point',
          width: 140, height: 140,
          encoding: {
            column: { field: 'apiary', type: 'nominal', title: null },
            x: { field: 'frames', type: 'quantitative', title: 'Brood frames' },
            y: { field: 'honey', type: 'quantitative', title: 'Honey (kg)' },
          },
        }),
      },
      {
        tier: 'advanced', slug: 'park-visitors', title: 'Monthly visitors in six parks',
        summary: 'A wrapped facet with three columns, area-and-line panels, a sorted facet order and header styling.',
        features: ['wrapped facet', 'columns', 'facet with layer', 'header styling', 'month labels from numbers'], darkSafe: true,
        spec: spec({
          title: { text: 'Visitors in six country parks', subtitle: 'Thousands per month, 2026' },
          data: { values: parkValues },
          facet: { field: 'park', type: 'nominal', title: null, header: { labelFontSize: 12, labelFontWeight: 'bold', labelAnchor: 'start' } },
          columns: 3,
          spec: {
            width: 170, height: 90,
            encoding: {
              x: { field: 'month', type: 'quantitative', title: null, scale: { domain: [1, 12] }, axis: { values: [1, 4, 7, 10], labelExpr: "['', 'Jan', '', '', 'Apr', '', '', 'Jul', '', '', 'Oct'][datum.value]" } },
              y: { field: 'visitors', type: 'quantitative', title: null, axis: { tickCount: 3 } },
            },
            layer: [
              { mark: { type: 'area', opacity: 0.25, interpolate: 'monotone' } },
              { mark: { type: 'line', interpolate: 'monotone' } },
            ],
          },
        }),
      },
      {
        tier: 'showcase', slug: 'city-climates', title: 'Climate of six cities',
        summary: 'Faceted small multiples, each a layer of a temperature range band, a mean line and a freezing rule.',
        features: ['facet with layer', 'range band with y2', 'colour per facet', 'freezing reference rule', 'header styling', 'shared palette config'], darkSafe: true,
        spec: spec({
          title: { text: 'Six cities, six climates', subtitle: 'Average daily low to high and the monthly mean, °C; the dashed line marks freezing' },
          config: showConfig({ header: { labelFontSize: 13, labelFontWeight: 'bold', labelAnchor: 'start', labelPadding: 6 }, axisX: { grid: false } }),
          data: { values: climate },
          facet: { field: 'city', type: 'nominal', title: null, sort: ['Lagoona', 'Sunvale', 'Mistral bay', 'Port Alder', 'Highcairn', 'Frostfjord'] },
          columns: 3,
          spacing: { row: 18, column: 14 },
          spec: {
            width: 170, height: 110,
            encoding: {
              x: { field: 'month', type: 'quantitative', title: null, scale: { domain: [1, 12] }, axis: { values: [1, 4, 7, 10], labelExpr: "['', 'Jan', '', '', 'Apr', '', '', 'Jul', '', '', 'Oct'][datum.value]" } },
              color: { field: 'city', type: 'nominal', legend: null },
            },
            layer: [
              {
                mark: { type: 'area', opacity: 0.25, interpolate: 'monotone' },
                encoding: { y: { field: 'low', type: 'quantitative', title: null, scale: { domain: [-10, 35] }, axis: { values: [-10, 0, 10, 20, 30] } }, y2: { field: 'high' } },
              },
              { mark: { type: 'line', strokeWidth: 2, interpolate: 'monotone' }, encoding: { y: { field: 'mean', type: 'quantitative' } } },
              { mark: { type: 'rule', color: C.muted, strokeDash: [3, 3] }, encoding: { y: { datum: 0 }, color: null } },
            ],
          },
        }),
      },
    ],
  };
})();

// ---------------------------------------------------------------- repeat
const repeat = (() => {
  const rand = rng(113);
  const apples = range(40, () => {
    const weight = r0(150 + normal(rand) * 25);
    return { weight, diameter: r0(62 + (weight - 150) * 0.12 + normal(rand) * 3), sugar: r1(12 + normal(rand) * 1.4) };
  });
  const beaches = { 'Shell cove': [38, 26, 30], 'Black sands': [24, 19, 11], 'Long strand': [52, 31, 58] };
  const pebbles = [];
  for (const [beach, [l, w, g]] of Object.entries(beaches)) for (let i = 0; i < 14; i++) {
    const k = Math.min(1.35, Math.max(0.7, 1 + normal(rand) * 0.16));
    pebbles.push({ beach, length: r0(l * k), width: r0(w * k * (1 + normal(rand) * 0.08)), weight: r0(g * k * k * (1 + normal(rand) * 0.12)) });
  }
  const usage = MONTHS.map((month, i) => ({
    month,
    'Energy (MWh)': r1(42 + 18 * Math.cos(i / 11 * 2 * Math.PI) + ((i * 7) % 3)),
    'Water (m³)': r0(380 + 140 * Math.sin(Math.PI * i / 11) + ((i * 5) % 4) * 6),
    'Waste (t)': r1(9.5 - i * 0.28 + ((i * 3) % 4) * 0.3),
  }));
  return {
    id: 'repeat', title: 'Repeat', symbol: 'repeat',
    summary: 'One chart template repeated over a list of fields: histogram rows, scatter matrices and metric panels.',
    examples: [
      {
        tier: 'simple', slug: 'apple-measures', title: 'Three apple measurements',
        summary: 'A column repeat draws the same histogram for three fields.',
        features: ['repeat column', 'field from repeat', 'bin', 'count aggregate'], darkSafe: true,
        spec: spec({
          title: 'Forty apples from one tree',
          data: { values: apples },
          repeat: { column: ['weight', 'diameter', 'sugar'] },
          spec: {
            width: 150, height: 120,
            mark: 'bar',
            encoding: {
              x: { field: { repeat: 'column' }, type: 'quantitative', bin: { maxbins: 10 } },
              y: { aggregate: 'count', type: 'quantitative', title: 'Apples' },
            },
          },
        }),
      },
      {
        tier: 'advanced', slug: 'pebble-matrix', title: 'Scatter plot matrix of pebbles',
        summary: 'A row and column repeat builds a 3 by 3 scatter plot matrix with a shared colour legend.',
        features: ['repeat row and column', 'scatter plot matrix', 'color legend', 'scale zero false'], darkSafe: true,
        spec: spec({
          title: { text: 'Pebbles from three beaches', subtitle: 'Length and width in mm, weight in g' },
          data: { values: pebbles },
          repeat: { row: ['length', 'width', 'weight'], column: ['weight', 'width', 'length'] },
          spec: {
            width: 120, height: 120,
            mark: { type: 'point', filled: true, size: 24, opacity: 0.8 },
            encoding: {
              x: { field: { repeat: 'column' }, type: 'quantitative', scale: { zero: false } },
              y: { field: { repeat: 'row' }, type: 'quantitative', scale: { zero: false } },
              color: { field: 'beach', type: 'nominal', title: 'Beach' },
            },
          },
        }),
      },
      {
        tier: 'showcase', slug: 'resource-panels', title: 'Neighbourhood resource use',
        summary: 'Three metric panels from one layered template; each takes its colour, title and average label from the repeated field.',
        features: ['repeat with layer', 'datum from repeat for colour and titles', 'average rule and label', 'independent y', 'shared palette config'], darkSafe: true,
        spec: spec({
          title: { text: 'Brookvale community centre, resource use in 2026', subtitle: 'Monthly totals; the dashed line and label show the yearly average' },
          config: showConfig({ axisX: { grid: false }, axisY: { domain: false, ticks: false } }),
          data: { values: usage },
          repeat: { column: ['Energy (MWh)', 'Water (m³)', 'Waste (t)'] },
          spacing: 26,
          spec: {
            width: 190, height: 140,
            layer: [
              {
                mark: { type: 'area', opacity: 0.18, interpolate: 'monotone' },
                encoding: {
                  x: { field: 'month', type: 'ordinal', sort: null, title: null, scale: { padding: 0 }, axis: { values: ['Jan', 'Apr', 'Jul', 'Oct'], labelAngle: 0 } },
                  y: { field: { repeat: 'column' }, type: 'quantitative', title: null, axis: { tickCount: 4 } },
                  color: { datum: { repeat: 'column' }, legend: null },
                },
              },
              {
                mark: { type: 'line', strokeWidth: 2.5, interpolate: 'monotone' },
                encoding: {
                  x: { field: 'month', type: 'ordinal', sort: null },
                  y: { field: { repeat: 'column' }, type: 'quantitative' },
                  color: { datum: { repeat: 'column' }, legend: null },
                },
              },
              {
                mark: { type: 'rule', color: C.muted, strokeDash: [4, 4] },
                encoding: { y: { aggregate: 'mean', field: { repeat: 'column' }, type: 'quantitative' } },
              },
              {
                mark: { type: 'text', align: 'left', baseline: 'bottom', fontSize: 13, fontWeight: 'bold', x: 0, y: -12 },
                encoding: { text: { datum: { repeat: 'column' } } },
              },
              {
                mark: { type: 'text', align: 'right', baseline: 'bottom', dy: -4, fontSize: 11, fontWeight: 'bold', x: 'width' },
                encoding: {
                  y: { aggregate: 'mean', field: { repeat: 'column' }, type: 'quantitative' },
                  text: { aggregate: 'mean', field: { repeat: 'column' }, type: 'quantitative', format: ',.1f' },
                },
              },
            ],
          },
          resolve: { scale: { y: 'independent', color: 'shared' } },
        }),
      },
    ],
  };
})();

// ---------------------------------------------------------------- concat
const concat = (() => {
  const bakery = [
    { day: 'Mon', loaves: 64, revenue: 290 }, { day: 'Tue', loaves: 58, revenue: 262 }, { day: 'Wed', loaves: 71, revenue: 318 },
    { day: 'Thu', loaves: 69, revenue: 305 }, { day: 'Fri', loaves: 92, revenue: 431 }, { day: 'Sat', loaves: 118, revenue: 566 },
  ];
  const rand = rng(127);
  const river = [];
  let level = 1.2;
  const rainDays = { 4: 18, 5: 26, 6: 9, 12: 6, 18: 31, 19: 22, 20: 4, 26: 12 };
  for (let day = 1; day <= 30; day++) {
    const rain = rainDays[day] || (rand() < 0.2 ? r0(rand() * 4) : 0);
    level = Math.max(0.9, level * 0.93 + rain * 0.022 + 0.07);
    river.push({ day, rain, level: r2(level) });
  }
  const rand2 = rng(131);
  const weekly = range(26, (i) => ({ week: i + 1, visitors: r0(1400 + i * 42 + 260 * Math.sin(i / 3) + normal(rand2) * 90) }));
  const stalls = [
    { category: 'Ceramics', sales: 18.4 }, { category: 'Bread and cakes', sales: 15.1 }, { category: 'Woodwork', sales: 11.8 },
    { category: 'Textiles', sales: 9.6 }, { category: 'Plants', sales: 7.2 },
  ];
  const kpis = [
    { kpi: 'Visitors', value: '48,900', change: '▲ 14% on spring 2025' },
    { kpi: 'Stall sales', value: '62.1k', change: '▲ 9% on spring 2025' },
    { kpi: 'Stallholders', value: '87', change: '▲ 12 new this season' },
  ];
  const kpiTile = (k, color) => ({
    width: 190, height: 70,
    data: { values: [k] },
    layer: [
      { mark: { type: 'text', align: 'left', baseline: 'top', fontSize: 11, opacity: 0.7, x: 0, y: 0 }, encoding: { text: { field: 'kpi' } } },
      { mark: { type: 'text', align: 'left', baseline: 'top', fontSize: 30, fontWeight: 'bold', color, x: 0, y: 16 }, encoding: { text: { field: 'value' } } },
      { mark: { type: 'text', align: 'left', baseline: 'top', fontSize: 11, x: 0, y: 54 }, encoding: { text: { field: 'change' } } },
    ],
  });
  return {
    id: 'concat', title: 'Concatenation', symbol: 'rectangle.split.2x2',
    summary: 'Independent charts placed side by side or stacked: comparisons and dashboards.',
    examples: [
      {
        tier: 'simple', slug: 'bakery-week', title: 'A bakery week in two charts',
        summary: 'Horizontal concatenation of a bar chart and a line chart from the same data.',
        features: ['hconcat', 'top-level data', 'two views'], darkSafe: true,
        spec: spec({
          title: 'A week at the corner bakery',
          data: { values: bakery },
          hconcat: [
            { width: 200, height: 160, mark: 'bar', encoding: { x: { field: 'day', type: 'ordinal', sort: null, title: null, axis: { labelAngle: 0 } }, y: { field: 'loaves', type: 'quantitative', title: 'Loaves sold' } } },
            { width: 200, height: 160, mark: { type: 'line', point: true }, encoding: { x: { field: 'day', type: 'ordinal', sort: null, title: null, axis: { labelAngle: 0 } }, y: { field: 'revenue', type: 'quantitative', title: 'Revenue' } } },
          ],
        }),
      },
      {
        tier: 'advanced', slug: 'rain-and-river', title: 'Rain and river level',
        summary: 'Vertical concatenation with a shared x scale, so the river line sits under the rain bars that fill it.',
        features: ['vconcat', 'shared x scale', 'resolve', 'per-view titles', 'axis hiding'], darkSafe: true,
        spec: spec({
          title: { text: 'Rain on the hills, water in the river', subtitle: 'Daily rainfall upstream and the river level at Mill bridge, April 2026' },
          data: { values: river },
          spacing: 8,
          vconcat: [
            {
              width: 520, height: 110,
              title: { text: 'Rainfall (mm)', fontSize: 11, anchor: 'start', fontWeight: 'normal' },
              mark: { type: 'bar', color: C.sky },
              encoding: {
                x: { field: 'day', type: 'ordinal', axis: null },
                y: { field: 'rain', type: 'quantitative', title: null, axis: { tickCount: 3 } },
              },
            },
            {
              width: 520, height: 150,
              title: { text: 'River level (m)', fontSize: 11, anchor: 'start', fontWeight: 'normal' },
              mark: { type: 'line', color: C.teal, strokeWidth: 2.5, interpolate: 'monotone', point: { color: C.teal, size: 20 } },
              encoding: {
                x: { field: 'day', type: 'ordinal', title: 'Day of April', axis: { labelAngle: 0, values: [1, 5, 10, 15, 20, 25, 30] } },
                y: { field: 'level', type: 'quantitative', title: null, scale: { zero: false } },
              },
            },
          ],
          resolve: { scale: { x: 'shared' } },
        }),
      },
      {
        tier: 'showcase', slug: 'market-report', title: "Makers' market season report",
        summary: 'A one-page dashboard: a row of number tiles, a donut and ranked bars, and a full-width trend, all with one palette.',
        features: ['nested hconcat and vconcat', 'KPI tiles from text marks', 'independent colour scales', 'donut and bars', 'shared palette config'], darkSafe: true,
        spec: spec({
          title: { text: "Makers' market, spring season 2026", subtitle: 'Twenty-six Saturdays on Brookvale square' },
          config: showConfig({ axisX: { grid: false }, concat: { spacing: 28 } }),
          vconcat: [
            { hconcat: [kpiTile(kpis[0], C.indigoMark), kpiTile(kpis[1], C.teal), kpiTile(kpis[2], C.coral)] },
            {
              hconcat: [
                {
                  width: 220, height: 180,
                  title: { text: 'Sales by category (k)', fontSize: 13 },
                  data: { values: stalls },
                  encoding: {
                    theta: { field: 'sales', type: 'quantitative', stack: true },
                    color: { field: 'category', type: 'nominal', title: null, sort: null, legend: { orient: 'right' } },
                  },
                  layer: [
                    { mark: { type: 'arc', innerRadius: 52, outerRadius: 86, padAngle: 0.02, cornerRadius: 3 } },
                    { mark: { type: 'text', radius: 102, fontSize: 11 }, encoding: { text: { field: 'sales', type: 'quantitative', format: '.1f' } } },
                  ],
                },
                {
                  width: 220, height: 180,
                  title: { text: 'Average spend per visit', fontSize: 13 },
                  data: { values: [
                    { group: 'Families', spend: 31 }, { group: 'Couples', spend: 27 }, { group: 'Solo', spend: 14 }, { group: 'Groups', spend: 42 },
                  ] },
                  encoding: {
                    y: { field: 'group', type: 'nominal', sort: { op: 'sum', field: 'spend', order: 'descending' }, title: null, axis: { domain: false, ticks: false } },
                    x: { field: 'spend', type: 'quantitative', title: null, axis: null },
                  },
                  layer: [
                    { mark: { type: 'bar', color: C.amber, cornerRadiusEnd: 4, height: { band: 0.6 } } },
                    { mark: { type: 'text', align: 'left', dx: 5, fontSize: 11, fontWeight: 'bold' }, encoding: { text: { field: 'spend', type: 'quantitative', format: '$.0f' } } },
                  ],
                },
              ],
              resolve: { scale: { color: 'independent' } },
            },
            {
              width: 640, height: 150,
              title: { text: 'Visitors per Saturday', fontSize: 13 },
              data: { values: weekly },
              encoding: {
                x: { field: 'week', type: 'quantitative', title: 'Market day', scale: { domain: [1, 26], nice: false } },
                y: { field: 'visitors', type: 'quantitative', title: null, axis: { tickCount: 4 } },
              },
              layer: [
                {
                  mark: {
                    type: 'area', interpolate: 'monotone', line: { color: C.indigoMark, strokeWidth: 2 },
                    color: { gradient: 'linear', x1: 1, y1: 1, x2: 1, y2: 0, stops: [{ offset: 0, color: 'rgba(99, 102, 241, 0.02)' }, { offset: 1, color: 'rgba(99, 102, 241, 0.35)' }] },
                  },
                },
                { mark: { type: 'rule', color: C.muted, strokeDash: [4, 4] }, encoding: { x: null, y: { aggregate: 'mean', field: 'visitors', type: 'quantitative' } } },
              ],
            },
          ],
        }),
      },
    ],
  };
})();

// ---------------------------------------------------------------- transforms
const transforms = (() => {
  const orders = [
    { item: 'Scone', quantity: 14, price: 2.5 }, { item: 'Muffin', quantity: 9, price: 3 }, { item: 'Scone', quantity: 11, price: 2.5 },
    { item: 'Brownie', quantity: 7, price: 3.5 }, { item: 'Muffin', quantity: 12, price: 3 }, { item: 'Tart', quantity: 4, price: 4.5 },
    { item: 'Brownie', quantity: 10, price: 3.5 }, { item: 'Tart', quantity: 6, price: 4.5 },
  ];
  const rainfall = MONTHS.map((month, i) => ({
    month: i + 1,
    'Hill station': [142, 118, 104, 76, 64, 52, 47, 61, 88, 131, 158, 150][i],
    'Coast station': [71, 58, 52, 41, 36, 29, 22, 30, 46, 69, 82, 77][i],
  }));
  const rand = rng(139);
  const loaves = range(80, () => {
    const hydration = r1(64 + rand() * 18);
    return { hydration, openness: r1(Math.max(1, 1.2 + (hydration - 64) * 0.32 + 0.012 * (hydration - 72) ** 2 + normal(rand) * 0.9)) };
  });
  return {
    id: 'transforms', title: 'Transforms', symbol: 'function',
    summary: 'Data reshaped inside the chart: calculate, aggregate, window, fold, bin, density, regression and loess.',
    examples: [
      {
        tier: 'simple', slug: 'cafe-revenue', title: 'Café revenue per item',
        summary: 'A calculate transform multiplies two fields; an aggregate transform sums them per item.',
        features: ['calculate', 'aggregate transform', 'sort by value'], darkSafe: true,
        spec: spec({
          title: 'Café revenue per item on Saturday',
          width: 280,
          data: { values: orders },
          transform: [
            { calculate: 'datum.quantity * datum.price', as: 'revenue' },
            { aggregate: [{ op: 'sum', field: 'revenue', as: 'total' }], groupby: ['item'] },
          ],
          mark: 'bar',
          encoding: {
            x: { field: 'item', type: 'nominal', sort: '-y', title: null, axis: { labelAngle: 0 } },
            y: { field: 'total', type: 'quantitative', title: 'Revenue' },
          },
        }),
      },
      {
        tier: 'advanced', slug: 'cumulative-rain', title: 'Cumulative rainfall at two stations',
        summary: 'Fold turns wide columns into rows, a window sums them over the year and joinaggregate labels the totals.',
        features: ['fold', 'window running sum', 'joinaggregate', 'filter', 'end labels'], darkSafe: true,
        spec: spec({
          title: { text: 'Rain adds up faster in the hills', subtitle: 'Cumulative rainfall through 2026, mm' },
          width: 460, height: 260,
          data: { values: rainfall },
          transform: [
            { fold: ['Hill station', 'Coast station'], as: ['station', 'rain'] },
            { window: [{ op: 'sum', field: 'rain', as: 'cumulative' }], groupby: ['station'], sort: [{ field: 'month' }] },
            { joinaggregate: [{ op: 'sum', field: 'rain', as: 'total' }], groupby: ['station'] },
          ],
          encoding: {
            x: { field: 'month', type: 'quantitative', title: null, scale: { domain: [1, 12] }, axis: { tickCount: 12, labelExpr: "['', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][datum.value]" } },
            y: { field: 'cumulative', type: 'quantitative', title: 'Rainfall so far (mm)' },
            color: { field: 'station', type: 'nominal', legend: null },
          },
          layer: [
            { mark: { type: 'line', strokeWidth: 2.5, point: true } },
            {
              transform: [{ filter: 'datum.month == 12' }, { calculate: "datum.station + ': ' + format(datum.total, ',') + ' mm'", as: 'label' }],
              mark: { type: 'text', align: 'right', dy: -12, fontSize: 11, fontWeight: 'bold' },
              encoding: { text: { field: 'label' } },
            },
          ],
        }),
      },
      {
        tier: 'showcase', slug: 'sourdough-marginals', title: 'Sourdough hydration study',
        summary: 'A scatter plot with linear regression and loess trends, a binned histogram above and a density curve on the side.',
        features: ['regression', 'loess', 'bin', 'density', 'marginal plots with concat', 'shared palette config'], darkSafe: true,
        spec: spec({
          title: { text: 'Wetter dough, more open crumb', subtitle: '80 sourdough loaves; crumb openness scored by image analysis, 0–10' },
          config: showConfig({ concat: { spacing: 6 } }),
          data: { values: loaves },
          vconcat: [
            {
              width: 420, height: 70,
              mark: { type: 'bar', color: C.muted, opacity: 0.6, cornerRadiusEnd: 2 },
              encoding: {
                x: { field: 'hydration', type: 'quantitative', bin: { maxbins: 18, extent: [62, 84] }, axis: null, scale: { domain: [62, 84] } },
                y: { aggregate: 'count', type: 'quantitative', title: null, axis: { tickCount: 2, grid: false } },
              },
            },
            {
              hconcat: [
                {
                  width: 420, height: 300,
                  encoding: {
                    x: { field: 'hydration', type: 'quantitative', title: 'Hydration (% water to flour)', scale: { domain: [62, 84] } },
                    y: { field: 'openness', type: 'quantitative', title: 'Crumb openness', scale: { domain: [0, 12] } },
                  },
                  layer: [
                    { mark: { type: 'circle', color: C.indigoMark, opacity: 0.55, size: 40 } },
                    { transform: [{ regression: 'openness', on: 'hydration' }], mark: { type: 'line', color: C.coral, strokeWidth: 2.5, strokeDash: [6, 4] } },
                    { transform: [{ loess: 'openness', on: 'hydration', bandwidth: 0.5 }], mark: { type: 'line', color: C.teal, strokeWidth: 3 } },
                    {
                      data: { values: [{ x: 62.6, y: 11.2, note: '— loess trend', color: 'teal' }, { x: 62.6, y: 10.3, note: '- - linear fit', color: 'coral' }] },
                      mark: { type: 'text', align: 'left', fontSize: 11, fontWeight: 'bold' },
                      encoding: {
                        x: { field: 'x', type: 'quantitative' }, y: { field: 'y', type: 'quantitative' }, text: { field: 'note' },
                        color: { field: 'color', type: 'nominal', scale: { domain: ['coral', 'teal'], range: [C.coral, C.teal] }, legend: null },
                      },
                    },
                  ],
                },
                {
                  width: 70, height: 300,
                  transform: [{ density: 'openness', extent: [0, 12], steps: 60 }],
                  mark: { type: 'area', orient: 'horizontal', color: C.muted, opacity: 0.6, interpolate: 'monotone' },
                  encoding: {
                    y: { field: 'value', type: 'quantitative', axis: null, scale: { domain: [0, 12] } },
                    x: { field: 'density', type: 'quantitative', title: null, axis: null },
                  },
                },
              ],
            },
          ],
        }),
      },
    ],
  };
})();

export default [layer, facet, repeat, concat, transforms];
