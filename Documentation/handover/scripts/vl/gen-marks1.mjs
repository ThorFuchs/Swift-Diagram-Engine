import { C, PALETTE, rng, normal, r0, r1, range, MONTHS, DAYS, showConfig, spec } from './gen-common.mjs';

// ---------------------------------------------------------------- bar
const bar = {
  id: 'bar', title: 'Bar', symbol: 'chart.bar',
  summary: 'Rectangles whose length shows a value, for comparing categories.',
  examples: [
    {
      tier: 'simple', slug: 'market-stall', title: 'Crates sold at a market stall',
      summary: 'Five vertical bars from a nominal and a quantitative field.',
      features: ['bar mark', 'nominal x', 'quantitative y', 'inline values'], darkSafe: true,
      spec: spec({
        title: 'Crates sold at the market stall',
        width: 300,
        data: { values: [
          { fruit: 'Apples', crates: 28 }, { fruit: 'Pears', crates: 17 }, { fruit: 'Plums', crates: 22 },
          { fruit: 'Cherries', crates: 9 }, { fruit: 'Figs', crates: 12 },
        ] },
        mark: 'bar',
        encoding: {
          x: { field: 'fruit', type: 'nominal', sort: null, title: 'Fruit', axis: { labelAngle: 0 } },
          y: { field: 'crates', type: 'quantitative', title: 'Crates' },
        },
      }),
    },
    (() => {
      const lines = ['Line 1', 'Line 2', 'Line 4', 'Line 7'];
      const seasons = ['Winter', 'Spring', 'Summer', 'Autumn'];
      const base = [42, 35, 28, 19], factor = [0.92, 1.04, 0.86, 1.1];
      const values = [];
      lines.forEach((line, i) => seasons.forEach((season, j) => values.push({ line, season, boardings: r1(base[i] * factor[j] + (i * 3 + j * 5) % 4) })));
      return {
        tier: 'advanced', slug: 'tram-boardings', title: 'Tram boardings by line and season',
        summary: 'Grouped bars with an x-offset channel, an ordered colour legend and axis titles.',
        features: ['xOffset grouping', 'color legend', 'explicit sort order', 'title with subtitle'], darkSafe: true,
        spec: spec({
          title: { text: 'Tram boardings by line and season', subtitle: 'Average weekday boardings, thousands' },
          width: 480, height: 280,
          data: { values },
          mark: { type: 'bar', cornerRadiusEnd: 2 },
          encoding: {
            x: { field: 'line', type: 'nominal', title: null, axis: { labelAngle: 0 } },
            xOffset: { field: 'season', type: 'nominal', sort: seasons },
            y: { field: 'boardings', type: 'quantitative', title: 'Boardings (thousands)' },
            color: { field: 'season', type: 'nominal', sort: seasons, title: 'Season' },
          },
        }),
      };
    })(),
    (() => {
      const responses = ['Strongly disagree', 'Disagree', 'Neutral', 'Agree', 'Strongly agree'];
      const rows = [
        ['The new trail signs are easy to read', [3, 6, 11, 42, 38]],
        ['Rest areas are where I need them', [6, 14, 22, 37, 21]],
        ['The trail app helps me plan a walk', [9, 17, 25, 31, 18]],
        ['Parking at trailheads is sufficient', [21, 31, 18, 20, 10]],
        ['I would recommend the park to a friend', [2, 4, 9, 35, 50]],
      ];
      const values = [];
      for (const [question, shares] of rows) shares.forEach((share, i) => values.push({ question, response: responses[i], order: i + 1, share }));
      const colors = [C.rose, '#FDA4AF', '#CBD5E1', '#5EEAD4', C.teal];
      return {
        tier: 'showcase', slug: 'visitor-survey', title: 'Park visitor survey',
        summary: 'A diverging stacked bar chart for Likert answers, centred on the neutral answer with window transforms.',
        features: ['diverging stack', 'window and joinaggregate', 'in-bar labels', 'custom colour range', 'top legend'], darkSafe: true,
        spec: spec({
          title: {
            text: 'What visitors think of the park',
            subtitle: 'Share of 1,240 survey answers, centred on the neutral answer',
          },
          width: 460, height: 230,
          config: showConfig({ axis: { grid: false }, axisX: { grid: true } }),
          data: { values },
          transform: [
            { calculate: 'datum.order < 3 ? datum.share : datum.order == 3 ? datum.share / 2 : 0', as: 'negative' },
            { joinaggregate: [{ op: 'sum', field: 'negative', as: 'offset' }], groupby: ['question'] },
            { window: [{ op: 'sum', field: 'share', as: 'cumulative' }], groupby: ['question'], sort: [{ field: 'order' }] },
            { calculate: 'datum.cumulative - datum.share - datum.offset', as: 'start' },
            { calculate: 'datum.cumulative - datum.offset', as: 'end' },
            { calculate: '(datum.start + datum.end) / 2', as: 'middle' },
          ],
          encoding: {
            y: { field: 'question', type: 'nominal', sort: null, title: null, axis: { domain: false, ticks: false, labelPadding: 10, labelLimit: 260 } },
          },
          layer: [
            {
              mark: { type: 'bar', height: { band: 0.7 } },
              encoding: {
                x: { field: 'start', type: 'quantitative', title: null, scale: { domain: [-60, 100] },
                  axis: { labelExpr: "abs(datum.value) + '%'", tickCount: 8 } },
                x2: { field: 'end' },
                color: {
                  field: 'response', type: 'nominal', title: null,
                  scale: { domain: responses, range: colors },
                  legend: { orient: 'top', direction: 'horizontal', symbolType: 'square', labelFontSize: 11 },
                },
              },
            },
            {
              transform: [{ filter: 'datum.share >= 9' }],
              mark: { type: 'text', fontSize: 10, fontWeight: 'bold' },
              encoding: {
                x: { field: 'middle', type: 'quantitative' },
                text: { field: 'share', type: 'quantitative', format: '.0f' },
                color: { condition: { test: 'datum.order == 1 || datum.order == 5', value: '#FFFFFF' }, value: '#1E293B' },
              },
            },
            {
              mark: { type: 'rule', color: C.muted, strokeWidth: 1 },
              encoding: { x: { datum: 0 } },
            },
          ],
        }),
      };
    })(),
  ],
};

// ---------------------------------------------------------------- line
const line = (() => {
  const harbours = { 'North Quay': [7.1, 6.6, 7.0, 8.4, 10.6, 13.2, 15.4, 16.1, 14.8, 12.5, 10.0, 8.2],
    'Saltmarsh': [8.0, 7.6, 8.1, 9.6, 11.9, 14.6, 17.0, 17.6, 16.2, 13.8, 11.2, 9.2],
    'Cape Lantern': [10.2, 9.8, 10.3, 11.4, 13.4, 15.9, 18.3, 19.2, 18.1, 15.9, 13.4, 11.4] };
  const seaValues = [];
  for (const [harbour, temps] of Object.entries(harbours)) temps.forEach((t, i) => seaValues.push({ month: MONTHS[i], harbour, temperature: t }));

  const rand = rng(11);
  const members = [];
  const platforms = { 'Phone app': [46, 1.9], 'Website': [61, 0.35], 'Tablet app': [18, 0.55] };
  for (let m = 0; m < 36; m++) {
    const year = 2024 + Math.floor(m / 12), month = (m % 12) + 1;
    const date = `${year}-${String(month).padStart(2, '0')}-01T00:00`;
    for (const [platform, [start, slope]] of Object.entries(platforms)) {
      let value = start + slope * m + 3 * Math.sin(m / 2) + normal(rand) * 1.2;
      if (platform === 'Phone app' && m >= 15) value += 9 * (1 - Math.exp(-(m - 14) / 2)) + (m - 15) * 0.9;
      if (platform === 'Website' && m >= 15) value -= 2 + (m - 15) * 0.25;
      members.push({ month: date, platform, members: r1(value) });
    }
  }
  return {
    id: 'line', title: 'Line', symbol: 'chart.line.uptrend.xyaxis',
    summary: 'Points joined in order, for trends over time or along any ordered axis.',
    examples: [
      {
        tier: 'simple', slug: 'weekly-steps', title: 'Steps walked this week',
        summary: 'A single line with point markers over seven ordered days.',
        features: ['line mark', 'point markers', 'ordinal x', 'sort null keeps data order'], darkSafe: true,
        spec: spec({
          title: 'Steps walked this week',
          data: { values: [
            { day: 'Mon', steps: 6200 }, { day: 'Tue', steps: 7400 }, { day: 'Wed', steps: 5100 }, { day: 'Thu', steps: 8800 },
            { day: 'Fri', steps: 7900 }, { day: 'Sat', steps: 12400 }, { day: 'Sun', steps: 9600 },
          ] },
          mark: { type: 'line', point: true },
          encoding: {
            x: { field: 'day', type: 'ordinal', sort: null, title: null, axis: { labelAngle: 0 } },
            y: { field: 'steps', type: 'quantitative', title: 'Steps' },
          },
        }),
      },
      {
        tier: 'advanced', slug: 'sea-temperature', title: 'Sea temperature at three harbours',
        summary: 'Three series coloured by harbour, with points, a non-zero scale and a titled legend.',
        features: ['multiple series', 'color legend', 'scale zero false', 'monotone interpolation'], darkSafe: true,
        spec: spec({
          title: { text: 'Average sea temperature at three harbours', subtitle: 'Monthly means, °C' },
          width: 480, height: 260,
          data: { values: seaValues },
          mark: { type: 'line', point: true, interpolate: 'monotone', strokeWidth: 2 },
          encoding: {
            x: { field: 'month', type: 'ordinal', sort: null, title: null, axis: { labelAngle: 0 } },
            y: { field: 'temperature', type: 'quantitative', title: 'Temperature (°C)', scale: { zero: false } },
            color: { field: 'harbour', type: 'nominal', title: 'Harbour', sort: ['Cape Lantern', 'Saltmarsh', 'North Quay'] },
          },
        }),
      },
      {
        tier: 'showcase', slug: 'library-members', title: 'Library members by platform',
        summary: 'Direct end labels replace the legend; a dashed rule and a note mark the redesign.',
        features: ['direct labels', 'annotation rule and text', 'temporal axis', 'shared palette config', 'layer'], darkSafe: true,
        spec: spec({
          title: {
            text: 'The redesigned phone app pulled ahead',
            subtitle: 'Monthly active members of the city library service, thousands, 2024–2026',
          },
          width: 560, height: 300,
          config: showConfig({ axisX: { grid: false }, axisY: { domain: false, ticks: false } }),
          data: { values: members },
          encoding: {
            x: { field: 'month', type: 'temporal', title: null, axis: { format: '%b %Y', tickCount: { interval: 'month', step: 6 } } },
            y: { field: 'members', type: 'quantitative', title: null },
            color: { field: 'platform', type: 'nominal', legend: null },
          },
          layer: [
            { mark: { type: 'line', strokeWidth: 2.5, interpolate: 'monotone' } },
            {
              transform: [{ filter: { field: 'month', equal: { year: 2026, month: 12, date: 1 } } }],
              mark: { type: 'circle', size: 70, opacity: 1 },
            },
            {
              transform: [{ filter: { field: 'month', equal: { year: 2026, month: 12, date: 1 } } }],
              mark: { type: 'text', align: 'left', dx: 9, fontSize: 12, fontWeight: 'bold' },
              encoding: { text: { field: 'platform' } },
            },
            {
              data: { values: [{ month: '2025-04-01T00:00', note: 'Phone app redesign' }] },
              layer: [
                { mark: { type: 'rule', color: C.muted, strokeDash: [4, 4] }, encoding: { x: { field: 'month', type: 'temporal' }, color: { value: C.muted }, y: null } },
                {
                  mark: { type: 'text', align: 'left', baseline: 'top', dx: 6, dy: 2, fontSize: 11, fontStyle: 'italic' },
                  encoding: { x: { field: 'month', type: 'temporal' }, y: { value: 0 }, text: { field: 'note' }, color: null },
                },
              ],
            },
          ],
        }),
      },
    ],
  };
})();

// ---------------------------------------------------------------- area
const area = (() => {
  const solar = range(15, (i) => {
    const hour = 6 + i;
    return { hour, output: r1(Math.max(0, 4.6 * Math.sin(Math.PI * (hour - 6) / 14)) ) };
  });
  const sources = ['Solar', 'Wind', 'Hydro', 'Diesel'];
  const mix = [];
  MONTHS.forEach((month, i) => {
    const summer = Math.sin(Math.PI * i / 11);
    const values = { Solar: 8 + 30 * summer, Wind: 38 - 16 * summer, Hydro: 24 + 4 * Math.cos(i), Diesel: 22 - 12 * summer };
    for (const s of sources) mix.push({ month, source: s, gwh: r1(values[s]) });
  });
  // Elevation profile of a loop walk.
  const rand = rng(7);
  const profile = [];
  let elevation = 720;
  for (let km = 0; km <= 24; km += 0.5) {
    const target = 720 + 1100 * Math.exp(-((km - 11.5) ** 2) / 22) + 180 * Math.exp(-((km - 4) ** 2) / 3) + 90 * Math.sin(km / 1.7);
    elevation = 0.5 * elevation + 0.5 * target + normal(rand) * 8;
    profile.push({ km, elevation: r0(km === 0 ? 720 : elevation) });
  }
  const at = (km) => profile.find((p) => p.km === km).elevation;
  const landmarks = [
    { km: 0.5, name: 'Mill bridge', elevation: at(0.5) },
    { km: 4, name: 'Pine saddle', elevation: at(4) },
    { km: 11.5, name: 'Summit hut', elevation: at(11.5) },
    { km: 17, name: 'Lake camp', elevation: at(17) },
  ];
  let climb = 0;
  for (let i = 1; i < profile.length; i++) climb += Math.max(0, profile[i].elevation - profile[i - 1].elevation);
  return {
    id: 'area', title: 'Area', symbol: 'mountain.2',
    summary: 'A filled region under a line, for volumes, stacked shares and profiles.',
    examples: [
      {
        tier: 'simple', slug: 'solar-output', title: 'Solar output on a sunny day',
        summary: 'One filled area over a quantitative hour axis.',
        features: ['area mark', 'quantitative x', 'axis titles'], darkSafe: true,
        spec: spec({
          title: 'Rooftop solar output on a sunny day',
          data: { values: solar },
          mark: 'area',
          encoding: {
            x: { field: 'hour', type: 'quantitative', title: 'Hour of day', scale: { domain: [6, 20] } },
            y: { field: 'output', type: 'quantitative', title: 'Output (kW)' },
          },
        }),
      },
      {
        tier: 'advanced', slug: 'island-energy-mix', title: 'Energy mix of an island grid',
        summary: 'A normalised stacked area chart with an ordered custom colour range and percentage axis.',
        features: ['normalize stack', 'percent axis format', 'custom colour range', 'monotone interpolation'], darkSafe: true,
        spec: spec({
          title: { text: 'Energy mix of an island grid', subtitle: 'Share of monthly generation by source, 2026' },
          width: 480, height: 260,
          data: { values: mix },
          mark: { type: 'area', interpolate: 'monotone' },
          encoding: {
            x: { field: 'month', type: 'ordinal', sort: null, title: null, scale: { padding: 0 }, axis: { labelAngle: 0 } },
            y: { field: 'gwh', type: 'quantitative', stack: 'normalize', title: null, axis: { format: '.0%' } },
            color: {
              field: 'source', type: 'nominal', title: 'Source', sort: sources,
              scale: { domain: sources, range: ['#F59E0B', '#0EA5E9', '#0D9488', '#94A3B8'] },
            },
            order: { field: 'source', sort: 'descending' },
          },
        }),
      },
      {
        tier: 'showcase', slug: 'trail-elevation', title: 'Elevation profile of a loop walk',
        summary: 'A gradient-filled area with a crisp edge line, landmark markers, guide rules and labels.',
        features: ['linear gradient fill', 'area with line', 'layer-level data', 'annotation labels', 'shared palette config'], darkSafe: true,
        spec: spec({
          title: {
            text: 'Ridge loop from Mill bridge',
            subtitle: `24 km round trip with about ${Math.round(climb / 10) * 10} m of climbing`,
          },
          width: 560, height: 260,
          config: showConfig({ axisX: { grid: false } }),
          layer: [
            {
              data: { values: profile },
              mark: {
                type: 'area', interpolate: 'monotone', clip: true,
                line: { color: C.teal, strokeWidth: 2 },
                color: {
                  gradient: 'linear', x1: 1, y1: 1, x2: 1, y2: 0,
                  stops: [{ offset: 0, color: 'rgba(13, 148, 136, 0.04)' }, { offset: 1, color: 'rgba(13, 148, 136, 0.5)' }],
                },
              },
              encoding: {
                x: { field: 'km', type: 'quantitative', title: 'Distance (km)', scale: { domain: [0, 24], nice: false } },
                y: { field: 'elevation', type: 'quantitative', title: 'Elevation (m)', scale: { domain: [600, 2000] } },
              },
            },
            {
              data: { values: landmarks },
              encoding: {
                x: { field: 'km', type: 'quantitative' },
                y: { field: 'elevation', type: 'quantitative' },
              },
              layer: [
                { mark: { type: 'rule', color: C.muted, strokeDash: [2, 3] }, encoding: { y2: { datum: 600 } } },
                { mark: { type: 'circle', size: 60, color: C.coral, opacity: 1 } },
                {
                  mark: { type: 'text', dy: -24, fontSize: 11, fontWeight: 'bold' },
                  encoding: { text: { field: 'name' } },
                },
                {
                  mark: { type: 'text', dy: -11, fontSize: 10, opacity: 0.7 },
                  encoding: { text: { field: 'elevation', type: 'quantitative', format: ',.0f' } },
                },
              ],
            },
          ],
        }),
      },
    ],
  };
})();

// ---------------------------------------------------------------- point
const point = (() => {
  const rand = rng(23);
  const roasts = { Light: [7.4, 4.2], Medium: [6.1, 5.8], Dark: [4.3, 7.6] };
  const coffee = [];
  for (const [roast, [acid, body]] of Object.entries(roasts)) {
    for (let i = 0; i < 10; i++) coffee.push({ roast, acidity: r1(acid + normal(rand) * 0.7), body: r1(body + normal(rand) * 0.7) });
  }
  const trails = [
    ['Fern gully', 6.5, 240, 31, 'Lake district'], ['Heron walk', 4.2, 60, 54, 'Lake district'], ['Two lakes', 13.8, 410, 22, 'Lake district'],
    ['Birch circuit', 9.1, 330, 18, 'Lake district'], ['Granite stairs', 7.9, 880, 14, 'North ridge'], ['Eagle crest', 16.5, 1240, 9, 'North ridge'],
    ['Saddle traverse', 21.0, 1460, 6, 'North ridge'], ['Cloud meadow', 11.2, 720, 17, 'North ridge'], ['Lookout spur', 3.6, 410, 26, 'North ridge'],
    ['Dune path', 5.4, 90, 47, 'Coast'], ['Lighthouse loop', 8.8, 180, 38, 'Coast'], ['Cliff top', 14.6, 520, 19, 'Coast'],
    ['Seal bay', 3.1, 40, 41, 'Coast'], ['Smugglers cove', 18.2, 690, 8, 'Coast'],
  ].map(([trail, length, gain, visitors, region]) => ({ trail, length, gain, visitors, region }));
  return {
    id: 'point', title: 'Point', symbol: 'chart.dots.scatter',
    summary: 'Symbols placed by two values, for relationships, clusters and outliers.',
    examples: [
      {
        tier: 'simple', slug: 'sunflower-height', title: 'Sunflower height and sunshine',
        summary: 'A plain scatter plot of eight plants.',
        features: ['point mark', 'two quantitative axes'], darkSafe: true,
        spec: spec({
          title: 'Sunflower height and hours of sunshine',
          data: { values: [
            { sun: 4.5, height: 92 }, { sun: 5.2, height: 118 }, { sun: 6.0, height: 131 }, { sun: 6.4, height: 127 },
            { sun: 7.1, height: 152 }, { sun: 7.8, height: 166 }, { sun: 8.3, height: 158 }, { sun: 9.0, height: 181 },
          ] },
          mark: 'point',
          encoding: {
            x: { field: 'sun', type: 'quantitative', title: 'Sunshine per day (h)', scale: { zero: false } },
            y: { field: 'height', type: 'quantitative', title: 'Height (cm)' },
          },
        }),
      },
      {
        tier: 'advanced', slug: 'coffee-tasting', title: 'Coffee tasting notes',
        summary: 'Colour and shape both encode the roast, with filled points and a fixed scale domain.',
        features: ['color and shape channels', 'filled points', 'scale domain', 'legend title'], darkSafe: true,
        spec: spec({
          title: { text: 'Coffee tasting notes', subtitle: 'Thirty cups scored by the tasting panel, 0–10' },
          width: 420, height: 300,
          data: { values: coffee },
          mark: { type: 'point', filled: true, size: 70, opacity: 0.85 },
          encoding: {
            x: { field: 'acidity', type: 'quantitative', title: 'Acidity', scale: { domain: [2, 10] } },
            y: { field: 'body', type: 'quantitative', title: 'Body', scale: { domain: [2, 10] } },
            color: { field: 'roast', type: 'nominal', title: 'Roast', sort: ['Light', 'Medium', 'Dark'] },
            shape: { field: 'roast', type: 'nominal', title: 'Roast', sort: ['Light', 'Medium', 'Dark'] },
          },
        }),
      },
      {
        tier: 'showcase', slug: 'hiking-trails', title: 'Hiking trails at a glance',
        summary: 'A bubble chart with median guide rules, quadrant notes, selective labels and two top legends.',
        features: ['size channel', 'aggregate median rules', 'quadrant annotations', 'selective labels', 'top legends'], darkSafe: true,
        spec: spec({
          title: { text: 'Fourteen trails, three landscapes', subtitle: 'Length against climbing; bubble area shows visitors per summer weekend' },
          width: 520, height: 320,
          config: showConfig({ legend: { orient: 'top' } }),
          data: { values: trails },
          layer: [
            { mark: { type: 'rule', color: C.muted, strokeDash: [4, 4] }, encoding: { x: { aggregate: 'median', field: 'length', type: 'quantitative' } } },
            { mark: { type: 'rule', color: C.muted, strokeDash: [4, 4] }, encoding: { y: { aggregate: 'median', field: 'gain', type: 'quantitative' } } },
            {
              mark: { type: 'circle', opacity: 0.8 },
              encoding: {
                x: { field: 'length', type: 'quantitative', title: 'Length (km)', scale: { domain: [0, 24] } },
                y: { field: 'gain', type: 'quantitative', title: 'Total climb (m)', scale: { domain: [0, 1600] } },
                size: { field: 'visitors', type: 'quantitative', title: 'Visitors (hundreds)', scale: { range: [40, 900] }, legend: { values: [10, 30, 50], symbolFillColor: C.muted, symbolStrokeColor: C.muted } },
                color: { field: 'region', type: 'nominal', title: null, sort: ['Lake district', 'North ridge', 'Coast'] },
              },
            },
            {
              transform: [{ filter: { field: 'trail', oneOf: ['Saddle traverse', 'Eagle crest', 'Granite stairs', 'Smugglers cove', 'Lighthouse loop', 'Two lakes'] } }],
              mark: { type: 'text', align: 'left', dx: 10, dy: -8, fontSize: 11 },
              encoding: {
                x: { field: 'length', type: 'quantitative' },
                y: { field: 'gain', type: 'quantitative' },
                text: { field: 'trail' },
              },
            },
            {
              data: { values: [{ x: 23.5, y: 1560, note: 'Long and steep' }, { x: 23.5, y: 40, note: 'Long and gentle' }] },
              mark: { type: 'text', align: 'right', fontSize: 11, fontStyle: 'italic', opacity: 0.6 },
              encoding: { x: { field: 'x', type: 'quantitative' }, y: { field: 'y', type: 'quantitative' }, text: { field: 'note' } },
            },
            {
              data: { values: [{ x: 0.5, y: 1560, note: 'Short and steep' }] },
              mark: { type: 'text', align: 'left', fontSize: 11, fontStyle: 'italic', opacity: 0.6 },
              encoding: { x: { field: 'x', type: 'quantitative' }, y: { field: 'y', type: 'quantitative' }, text: { field: 'note' } },
            },
          ],
        }),
      },
    ],
  };
})();

// ---------------------------------------------------------------- arc
const arc = (() => {
  const sunshine = [62, 85, 128, 171, 214, 236, 251, 228, 170, 118, 71, 55];
  const season = (i) => (i < 2 || i === 11 ? 'Winter' : i < 5 ? 'Spring' : i < 8 ? 'Summer' : 'Autumn');
  return {
    id: 'arc', title: 'Arc', symbol: 'chart.pie',
    summary: 'Pie, donut and radial charts built from angular slices.',
    examples: [
      {
        tier: 'simple', slug: 'household-water', title: 'Where household water goes',
        summary: 'A pie chart from a theta and a colour channel.',
        features: ['arc mark', 'theta channel', 'color legend'], darkSafe: true,
        spec: spec({
          title: 'Where household water goes',
          data: { values: [
            { use: 'Shower', litres: 34 }, { use: 'Toilet', litres: 24 }, { use: 'Laundry', litres: 16 },
            { use: 'Kitchen', litres: 14 }, { use: 'Garden', litres: 12 },
          ] },
          mark: 'arc',
          encoding: {
            theta: { field: 'litres', type: 'quantitative' },
            color: { field: 'use', type: 'nominal', title: 'Use', sort: null },
          },
        }),
      },
      {
        tier: 'advanced', slug: 'ticket-tiers', title: 'Concert seats by ticket tier',
        summary: 'A donut with outside value labels and an aggregated total in the centre.',
        features: ['innerRadius donut', 'stacked theta labels', 'radius offset text', 'aggregate in text'], darkSafe: true,
        spec: spec({
          title: { text: 'Seats sold for the autumn concert', subtitle: 'By ticket tier' },
          width: 300, height: 300,
          data: { values: [
            { tier: 'Stalls', seats: 820 }, { tier: 'Circle', seats: 460 }, { tier: 'Balcony', seats: 310 },
            { tier: 'Boxes', seats: 64 }, { tier: 'Standing', seats: 240 },
          ] },
          encoding: {
            theta: { field: 'seats', type: 'quantitative', stack: true },
            color: { field: 'tier', type: 'nominal', title: 'Tier', sort: null },
          },
          layer: [
            { mark: { type: 'arc', innerRadius: 78, outerRadius: 118, padAngle: 0.01 } },
            { mark: { type: 'text', radius: 136, fontSize: 11 }, encoding: { text: { field: 'seats', type: 'quantitative' } } },
            {
              mark: { type: 'text', fontSize: 26, fontWeight: 'bold', dy: -6 },
              encoding: { text: { aggregate: 'sum', field: 'seats', type: 'quantitative', format: ',' }, theta: null, color: null },
            },
            {
              mark: { type: 'text', fontSize: 11, dy: 16, opacity: 0.7, text: 'seats sold' },
              encoding: { theta: null, color: null },
            },
          ],
        }),
      },
      {
        tier: 'showcase', slug: 'sunshine-rose', title: 'Sunshine through the year',
        summary: 'A radial bar chart: equal slices, a square-root radius scale, rounded petals and month labels.',
        features: ['radial chart', 'sqrt radius scale', 'theta and theta2', 'season colours', 'shared palette config'], darkSafe: true,
        spec: spec({
          title: { text: 'Sunshine in Port Alder', subtitle: 'Average hours of bright sunshine per month', anchor: 'middle' },
          width: 360, height: 360,
          config: showConfig({ title: { anchor: 'middle' }, legend: { orient: 'bottom', direction: 'horizontal' } }),
          data: { values: sunshine.map((hours, i) => ({ month: MONTHS[i], index: i, hours, season: season(i) })) },
          transform: [
            { calculate: 'datum.index + 1', as: 'end' },
            { calculate: 'datum.index + 0.5', as: 'middle' },
          ],
          encoding: {
            radius: { field: 'hours', type: 'quantitative', scale: { type: 'sqrt', zero: true, rangeMin: 24 } },
          },
          layer: [
            {
              mark: { type: 'arc', padAngle: 0.03, cornerRadius: 5, innerRadius: 22 },
              encoding: {
                theta: { field: 'index', type: 'quantitative', scale: { domain: [0, 12], range: [0, 6.2832] } },
                theta2: { field: 'end' },
                color: {
                  field: 'season', type: 'nominal', title: null,
                  scale: { domain: ['Winter', 'Spring', 'Summer', 'Autumn'], range: [C.sky, C.teal, C.amber, C.coral] },
                },
              },
            },
            {
              mark: { type: 'text', radiusOffset: 14, fontSize: 11, fontWeight: 'bold' },
              encoding: { theta: { field: 'middle', type: 'quantitative', scale: { domain: [0, 12], range: [0, 6.2832] } }, text: { field: 'month' } },
            },
            {
              transform: [{ filter: 'datum.hours > 120' }],
              mark: { type: 'text', radiusOffset: -12, fontSize: 9, fontWeight: 'bold', color: '#FFFFFF' },
              encoding: { theta: { field: 'middle', type: 'quantitative', scale: { domain: [0, 12], range: [0, 6.2832] } }, text: { field: 'hours' } },
            },
          ],
        }),
      },
    ],
  };
})();

// ---------------------------------------------------------------- rect
const rect = (() => {
  const hours = range(13, (i) => 7 + i);
  const bakery = [];
  DAYS.forEach((day, d) => hours.forEach((hour) => {
    const morning = Math.exp(-((hour - 8.5) ** 2) / 3) * (d >= 5 ? 0.7 : 1.4);
    const lunch = Math.exp(-((hour - 12.5) ** 2) / 1.6) * (d >= 5 ? 1.1 : 0.9);
    const weekend = d >= 5 ? Math.exp(-((hour - 10.5) ** 2) / 4) * 1.6 : 0;
    bakery.push({ day, hour, orders: r0(8 + 40 * (morning + lunch + weekend) + ((d * 7 + hour * 3) % 5)) });
  }));
  // A year of runs: day 1 is Thursday, 1 January 2026.
  const rand = rng(5);
  const runs = [];
  for (let day = 1; day <= 365; day++) {
    const weekday = (day + 2) % 7; // 0 = Monday
    const rest = weekday === 0 || weekday === 4 || rand() < 0.12;
    const season = 1 + 0.35 * Math.sin((day - 80) / 365 * 2 * Math.PI);
    const long = weekday === 6 ? 2.2 : 1;
    runs.push({ day, km: rest ? 0 : r1(Math.max(3, (5 + rand() * 4) * season * long)) });
  }
  const monthStarts = [1, 32, 60, 91, 121, 152, 182, 213, 244, 274, 305, 335].map((day, i) => ({ day, month: MONTHS[i] }));
  const total = runs.reduce((s, r) => s + r.km, 0);
  const weekOf = 'floor((datum.day + 2) / 7)';
  return {
    id: 'rect', title: 'Rect and heatmap', symbol: 'square.grid.3x3.fill',
    summary: 'Rectangles on a grid coloured by value: heatmaps, calendars and tables.',
    examples: [
      {
        tier: 'simple', slug: 'dessert-scores', title: 'Dessert tasting scores',
        summary: 'A three by three heatmap with the default sequential colour scale.',
        features: ['rect mark', 'two nominal axes', 'quantitative color'], darkSafe: true,
        spec: spec({
          title: 'Dessert tasting scores',
          data: { values: [
            { dessert: 'Tart', judge: 'Ana', score: 7 }, { dessert: 'Tart', judge: 'Bo', score: 9 }, { dessert: 'Tart', judge: 'Cy', score: 6 },
            { dessert: 'Mousse', judge: 'Ana', score: 8 }, { dessert: 'Mousse', judge: 'Bo', score: 5 }, { dessert: 'Mousse', judge: 'Cy', score: 9 },
            { dessert: 'Crumble', judge: 'Ana', score: 4 }, { dessert: 'Crumble', judge: 'Bo', score: 7 }, { dessert: 'Crumble', judge: 'Cy', score: 8 },
          ] },
          mark: 'rect',
          encoding: {
            x: { field: 'judge', type: 'nominal', title: 'Judge', axis: { labelAngle: 0 } },
            y: { field: 'dessert', type: 'nominal', title: null, sort: null },
            color: { field: 'score', type: 'quantitative', title: 'Score' },
          },
        }),
      },
      {
        tier: 'advanced', slug: 'bakery-orders', title: 'Bakery orders by weekday and hour',
        summary: 'A 7 by 13 heatmap with a named colour scheme, ordered days, cell gaps and a gradient legend.',
        features: ['ordinal grid', 'color scheme', 'cell spacing via stroke', 'gradient legend'], darkSafe: true,
        spec: spec({
          title: { text: 'When the bakery is busiest', subtitle: 'Average orders per hour over eight weeks' },
          width: 470, height: 230,
          data: { values: bakery },
          mark: { type: 'rect', cornerRadius: 2, stroke: 'transparent', strokeWidth: 2 },
          encoding: {
            x: { field: 'hour', type: 'ordinal', title: 'Hour', axis: { labelAngle: 0 } },
            y: { field: 'day', type: 'ordinal', title: null, sort: DAYS },
            color: { field: 'orders', type: 'quantitative', title: 'Orders', scale: { scheme: 'oranges' } },
          },
        }),
      },
      {
        tier: 'showcase', slug: 'running-calendar', title: 'A year of running',
        summary: 'A calendar heatmap built with calculate transforms, rest days in a muted layer and month labels from their own data.',
        features: ['calendar layout', 'calculate transforms', 'custom colour ramp', 'muted rest-day layer', 'shared palette config'], darkSafe: true,
        spec: spec({
          title: { text: 'A year of running', subtitle: `${Math.round(total).toLocaleString('en-US')} km in 2026; darker squares are longer runs` },
          width: 640, height: 110,
          config: showConfig({ axis: { grid: false, domain: false, ticks: false } }),
          layer: [
            {
              data: { values: runs },
              transform: [
                { calculate: weekOf, as: 'week' },
                { calculate: '(datum.day + 2) % 7', as: 'weekday' },
              ],
              encoding: {
                x: { field: 'week', type: 'ordinal', axis: null },
                y: {
                  field: 'weekday', type: 'ordinal', title: null,
                  axis: { labelExpr: "['Mon', '', 'Wed', '', 'Fri', '', 'Sun'][datum.value]", labelFontSize: 9 },
                },
              },
              layer: [
                {
                  transform: [{ filter: 'datum.km == 0' }],
                  mark: { type: 'rect', color: C.muted, opacity: 0.18, cornerRadius: 2, width: { band: 0.82 }, height: { band: 0.82 } },
                },
                {
                  transform: [{ filter: 'datum.km > 0' }],
                  mark: { type: 'rect', cornerRadius: 2, width: { band: 0.82 }, height: { band: 0.82 } },
                  encoding: {
                    color: {
                      field: 'km', type: 'quantitative', title: 'km',
                      scale: { range: ['#99F6E4', C.teal, '#134E4A'] },
                      legend: { orient: 'right', gradientLength: 90, gradientThickness: 10 },
                    },
                  },
                },
              ],
            },
            {
              data: { values: monthStarts },
              transform: [{ calculate: weekOf, as: 'week' }],
              mark: { type: 'text', align: 'left', baseline: 'bottom', dy: -4, fontSize: 10 },
              encoding: {
                x: { field: 'week', type: 'ordinal' },
                y: { value: 0 },
                text: { field: 'month' },
              },
            },
          ],
        }),
      },
    ],
  };
})();

// ---------------------------------------------------------------- text
const text = {
  id: 'text', title: 'Text', symbol: 'textformat',
  summary: 'Words and numbers positioned by data: labels, tables and big-number panels.',
  examples: [
    {
      tier: 'simple', slug: 'herb-flavours', title: 'Herb flavour map',
      summary: 'Text marks placed on two quantitative axes instead of points.',
      features: ['text mark', 'text channel', 'quantitative positions'], darkSafe: true,
      spec: spec({
        title: 'Herb flavour map',
        data: { values: [
          { herb: 'Basil', sweet: 6, strength: 5 }, { herb: 'Mint', sweet: 7, strength: 7 }, { herb: 'Sage', sweet: 2, strength: 8 },
          { herb: 'Dill', sweet: 4, strength: 3 }, { herb: 'Parsley', sweet: 3, strength: 2 }, { herb: 'Tarragon', sweet: 8, strength: 4 },
        ] },
        mark: { type: 'text', fontSize: 13 },
        encoding: {
          x: { field: 'sweet', type: 'quantitative', title: 'Sweetness', scale: { domain: [0, 10] } },
          y: { field: 'strength', type: 'quantitative', title: 'Strength', scale: { domain: [0, 10] } },
          text: { field: 'herb' },
        },
      }),
    },
    (() => {
      const stops = ['Harbour pier', 'Gull island', 'Rocky point', 'Old fort', 'Pine bay'];
      const departures = [['07:10', false], ['08:40', true], ['10:15', false], ['12:30', true], ['15:05', false], ['17:45', true]];
      const offsets = [0, 18, 31, 44, 62];
      const values = [];
      departures.forEach(([time, express], j) => {
        const [h, m] = time.split(':').map(Number);
        stops.forEach((stop, i) => {
          if (express && (i === 1 || i === 3)) { values.push({ stop, sailing: `Sailing ${j + 1}`, time: '—', express }); return; }
          const t = h * 60 + m + (express ? offsets[i] * 0.8 : offsets[i]);
          values.push({ stop, sailing: `Sailing ${j + 1}`, time: `${String(Math.floor(t / 60)).padStart(2, '0')}:${String(Math.round(t % 60)).padStart(2, '0')}`, express });
        });
      });
      return {
        tier: 'advanced', slug: 'ferry-timetable', title: 'Ferry timetable',
        summary: 'A table drawn with text marks, a top axis for the column headers and conditional colour for express sailings.',
        features: ['text table', 'top axis', 'conditional color', 'axis styling'], darkSafe: true,
        spec: spec({
          title: { text: 'Island ferry, weekday sailings', subtitle: 'Express sailings in teal skip Gull island and Old fort' },
          width: 480, height: 180,
          data: { values },
          mark: { type: 'text', fontSize: 13 },
          encoding: {
            x: { field: 'sailing', type: 'ordinal', title: null, axis: { orient: 'top', labelAngle: 0, domain: false, ticks: false, labelFontWeight: 'bold' } },
            y: { field: 'stop', type: 'ordinal', sort: stops, title: null, axis: { domain: false, ticks: false, labelFontWeight: 'bold', labelPadding: 12 } },
            text: { field: 'time' },
            color: { condition: { test: 'datum.express', value: C.teal } },
          },
        }),
      };
    })(),
    {
      tier: 'showcase', slug: 'festival-numbers', title: 'Festival in numbers',
      summary: 'A big-number panel: three stacked text layers per figure, palette-coloured values and quiet captions.',
      features: ['big-number layout', 'layered text', 'explicit colour range', 'hidden axes', 'shared palette config'], darkSafe: true,
      spec: spec({
        title: { text: 'Riverside folk festival, weekend in numbers', subtitle: 'Three days, two stages, one very muddy field' },
        width: 640, height: 120,
        config: showConfig(),
        data: { values: [
          { item: 1, value: '38,400', caption: 'visitors over three days', change: '▲ 12% on last year' },
          { item: 2, value: '64', caption: 'bands on two stages', change: '▲ 9 more acts' },
          { item: 3, value: '2.1 t', caption: 'waste sorted for recycling', change: '▲ 31% recycled' },
          { item: 4, value: '4.7', caption: 'average visitor rating', change: '▲ from 4.4' },
        ] },
        encoding: {
          x: { field: 'item', type: 'ordinal', axis: null, scale: { paddingOuter: 0.1 } },
        },
        layer: [
          {
            mark: { type: 'text', fontSize: 40, fontWeight: 'bold', baseline: 'bottom' },
            encoding: {
              y: { value: 58 },
              text: { field: 'value' },
              color: { field: 'item', type: 'ordinal', legend: null, scale: { range: [C.teal, C.coral, C.indigoMark, C.amber] } },
            },
          },
          { mark: { type: 'text', fontSize: 12, baseline: 'top' }, encoding: { y: { value: 68 }, text: { field: 'caption' } } },
          { mark: { type: 'text', fontSize: 11, baseline: 'top', opacity: 0.6 }, encoding: { y: { value: 88 }, text: { field: 'change' } } },
        ],
      }),
    },
  ],
};

export default [bar, line, area, point, arc, rect, text];
