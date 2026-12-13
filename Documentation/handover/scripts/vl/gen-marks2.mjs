import { C, PALETTE, rng, normal, r0, r1, r2, range, MONTHS, DAYS, showConfig, spec } from './gen-common.mjs';

// ---------------------------------------------------------------- rule
const rule = (() => {
  const tasks = [
    ['Research interviews', 1, 3, 'Design'], ['Plant database', 2, 6, 'Backend'], ['Sketches and flows', 3, 5, 'Design'],
    ['Watering reminders', 5, 9, 'Mobile'], ['Sync service', 6, 10, 'Backend'], ['Visual design', 5, 8, 'Design'],
    ['Photo journal', 8, 12, 'Mobile'], ['Beta testing', 11, 14, 'Quality'], ['Store listing', 13, 15, 'Mobile'],
  ].map(([task, start, end, team]) => ({ task, start, end, team }));
  const commute = [
    ['Riverside', 48, 31], ['Old town', 35, 27], ['Hillcrest', 52, 44], ['Harbourside', 41, 26], ['Elm park', 38, 36],
    ['Northgate', 57, 39], ['Southfield', 44, 41], ['Mill quarter', 46, 29],
  ].map(([district, before, after]) => ({ district, before, after, saving: before - after }));
  return {
    id: 'rule', title: 'Rule', symbol: 'line.3.horizontal',
    summary: 'Straight line segments, for ranges, timelines, reference lines and dumbbells.',
    examples: [
      {
        tier: 'simple', slug: 'opening-hours', title: 'Library opening hours',
        summary: 'Horizontal rules from an x and an x2 field, one per day.',
        features: ['rule mark', 'x and x2 range', 'stroke width'], darkSafe: false,
        spec: spec({
          title: 'Library opening hours',
          data: { values: [
            { day: 'Mon', open: 9, close: 18 }, { day: 'Tue', open: 9, close: 18 }, { day: 'Wed', open: 9, close: 20 },
            { day: 'Thu', open: 9, close: 18 }, { day: 'Fri', open: 9, close: 17 }, { day: 'Sat', open: 10, close: 16 }, { day: 'Sun', open: 12, close: 16 },
          ] },
          mark: { type: 'rule', strokeWidth: 6 },
          encoding: {
            y: { field: 'day', type: 'ordinal', sort: null, title: null },
            x: { field: 'open', type: 'quantitative', title: 'Hour of day', scale: { domain: [8, 21] } },
            x2: { field: 'close' },
          },
        }),
      },
      {
        tier: 'advanced', slug: 'release-plan', title: 'Release plan for a garden app',
        summary: 'A Gantt-style timeline of thick rounded rules coloured by team, with the legend below.',
        features: ['timeline', 'round stroke caps', 'color by team', 'bottom legend', 'sort null'], darkSafe: true,
        spec: spec({
          title: { text: 'Release plan for the garden app', subtitle: 'Weeks from project start' },
          width: 460, height: 240,
          data: { values: tasks },
          mark: { type: 'rule', strokeWidth: 11, strokeCap: 'round' },
          encoding: {
            y: { field: 'task', type: 'nominal', sort: null, title: null },
            x: { field: 'start', type: 'quantitative', title: 'Week', scale: { domain: [0, 16] }, axis: { tickCount: 8 } },
            x2: { field: 'end' },
            color: { field: 'team', type: 'nominal', title: 'Team', legend: { orient: 'bottom', direction: 'horizontal' } },
          },
        }),
      },
      {
        tier: 'showcase', slug: 'tram-commute', title: 'Commutes before and after the tram',
        summary: 'A dumbbell chart: a rule joins two folded values, coloured end points and a computed saving label.',
        features: ['dumbbell', 'fold transform', 'sort by field', 'computed labels', 'top legend', 'shared palette config'], darkSafe: true,
        spec: spec({
          title: { text: 'The new tram line cut most commutes', subtitle: 'Median door-to-door commute to the city centre, minutes' },
          width: 480, height: 280,
          config: showConfig({ axisY: { grid: false, domain: false, ticks: false, labelFontSize: 12 } }),
          data: { values: commute },
          encoding: {
            y: { field: 'district', type: 'nominal', title: null, sort: { field: 'saving', order: 'descending' } },
          },
          layer: [
            {
              mark: { type: 'rule', color: C.muted, strokeWidth: 3, opacity: 0.6 },
              encoding: { x: { field: 'after', type: 'quantitative', scale: { domain: [20, 60] } }, x2: { field: 'before' } },
            },
            {
              transform: [{ fold: ['before', 'after'], as: ['when', 'minutes'] }],
              mark: { type: 'circle', size: 130, opacity: 1 },
              encoding: {
                x: { field: 'minutes', type: 'quantitative', title: 'Minutes', scale: { domain: [20, 60] } },
                color: {
                  field: 'when', type: 'nominal', title: null,
                  scale: { domain: ['before', 'after'], range: [C.coral, C.teal] },
                  legend: { orient: 'top', labelExpr: "datum.label == 'before' ? 'Before the tram (2025)' : 'With the tram (2026)'" },
                },
              },
            },
            {
              transform: [{ calculate: "datum.saving > 0 ? '−' + datum.saving + ' min' : 'no change'", as: 'label' }],
              mark: { type: 'text', align: 'left', dx: 12, fontSize: 11, fontWeight: 'bold' },
              encoding: { x: { field: 'before', type: 'quantitative' }, text: { field: 'label' } },
            },
          ],
        }),
      },
    ],
  };
})();

// ---------------------------------------------------------------- tick
const tick = (() => {
  const rand = rng(31);
  const varieties = { 'Cherry': 58, 'Plum': 70, 'Beefsteak': 84, 'Heirloom': 90, 'Green zebra': 76 };
  const ripening = [];
  for (const [variety, mean] of Object.entries(varieties)) for (let i = 0; i < 12; i++) ripening.push({ variety, days: r0(mean + normal(rand) * 5) });
  const goals = [
    { goal: 'Harvest (kg)', poor: 400, fair: 650, good: 900, actual: 712, target: 800 },
    { goal: 'Volunteer hours', poor: 600, fair: 1000, good: 1400, actual: 1180, target: 1100 },
    { goal: 'Workshops held', poor: 8, fair: 14, good: 20, actual: 11, target: 16 },
    { goal: 'Compost made (t)', poor: 2, fair: 4, good: 6, actual: 4.6, target: 5 },
    { goal: 'Rainwater kept (m³)', poor: 30, fair: 55, good: 80, actual: 63, target: 60 },
  ];
  return {
    id: 'tick', title: 'Tick', symbol: 'barcode',
    summary: 'Short lines that mark single values, for strip plots and targets.',
    examples: [
      {
        tier: 'simple', slug: 'tram-waits', title: 'Waiting for the tram',
        summary: 'A strip plot of fifteen waiting times on one axis.',
        features: ['tick mark', 'one-dimensional plot'], darkSafe: true,
        spec: spec({
          title: 'Minutes waited for the tram',
          data: { values: [3, 5, 2, 7, 4, 4, 6, 9, 1, 5, 3, 8, 4, 6, 12].map((minutes) => ({ minutes })) },
          mark: 'tick',
          encoding: { x: { field: 'minutes', type: 'quantitative', title: 'Minutes' } },
        }),
      },
      {
        tier: 'advanced', slug: 'tomato-ripening', title: 'Days to ripen by tomato variety',
        summary: 'Ticks per category, sorted by the median, with thicker semi-transparent marks.',
        features: ['strip plot by category', 'sort by median', 'tick thickness', 'opacity'], darkSafe: true,
        spec: spec({
          title: { text: 'Days from flowering to ripe fruit', subtitle: 'Twelve plants of each variety' },
          width: 440, height: 200,
          data: { values: ripening },
          mark: { type: 'tick', thickness: 2, opacity: 0.75 },
          encoding: {
            y: { field: 'variety', type: 'nominal', title: null, sort: { op: 'median', field: 'days' } },
            x: { field: 'days', type: 'quantitative', title: 'Days', scale: { zero: false } },
            color: { field: 'variety', type: 'nominal', legend: null },
          },
        }),
      },
      {
        tier: 'showcase', slug: 'garden-goals', title: 'Community garden season goals',
        summary: 'Bullet charts in a row facet: shaded range bars, a thin bar for the result and a tick for the target.',
        features: ['bullet chart', 'tick as target marker', 'row facet', 'independent x scales', 'shared palette config'], darkSafe: true,
        spec: spec({
          title: { text: 'Community garden, season goals', subtitle: 'Bar shows the result; the coral tick shows the target; shades mark poor, fair and good' },
          config: showConfig({ axis: { grid: false }, header: { labelAngle: 0, labelAlign: 'right', labelAnchor: 'middle', labelFontSize: 12, labelPadding: 10 } }),
          data: { values: goals },
          facet: { row: { field: 'goal', type: 'nominal', sort: null, title: null } },
          spacing: 10,
          spec: {
            width: 420, height: 26,
            layer: [
              { mark: { type: 'bar', color: C.muted, opacity: 0.18 }, encoding: { x: { field: 'good', type: 'quantitative', title: null, axis: { tickCount: 5 } } } },
              { mark: { type: 'bar', color: C.muted, opacity: 0.3 }, encoding: { x: { field: 'fair', type: 'quantitative' } } },
              { mark: { type: 'bar', color: C.muted, opacity: 0.45 }, encoding: { x: { field: 'poor', type: 'quantitative' } } },
              { mark: { type: 'bar', color: C.teal, size: 8 }, encoding: { x: { field: 'actual', type: 'quantitative' } } },
              { mark: { type: 'tick', color: C.coral, thickness: 3, size: 20 }, encoding: { x: { field: 'target', type: 'quantitative' } } },
            ],
          },
          resolve: { scale: { x: 'independent' } },
        }),
      },
    ],
  };
})();

// ---------------------------------------------------------------- circle
const circle = (() => {
  const hours = range(12, (i) => 7 + i);
  const espresso = [];
  DAYS.forEach((day, d) => hours.forEach((hour) => {
    const rush = Math.exp(-((hour - 8) ** 2) / 1.5) * (d < 5 ? 1 : 0.3) + Math.exp(-((hour - 14) ** 2) / 2) * 0.6 + (d >= 5 ? Math.exp(-((hour - 11) ** 2) / 4) : 0);
    espresso.push({ day, hour, cups: r0(4 + 46 * rush + ((d * 5 + hour) % 4)) });
  }));
  const heating = [['Heat pump', 38], ['Gas boiler', 26], ['District heat', 17], ['Wood stove', 11], ['Electric', 8]];
  let cum = 0;
  const cases = heating.map(([kind, n]) => { cum += n; return `datum.i < ${cum} ? '${kind} (${n})'`; }).slice(0, -1).join(' : ') + ` : '${heating.at(-1)[0]} (${heating.at(-1)[1]})'`;
  return {
    id: 'circle', title: 'Circle', symbol: 'circle.grid.3x3',
    summary: 'Filled circles, for dot plots, punch cards and unit charts.',
    examples: [
      {
        tier: 'simple', slug: 'practice-hours', title: 'Weekly practice hours',
        summary: 'A dot plot: one circle per instrument on a quantitative axis.',
        features: ['circle mark', 'dot plot', 'sort by value'], darkSafe: true,
        spec: spec({
          title: 'Weekly practice hours in the school band',
          data: { values: [
            { instrument: 'Trumpet', hours: 5.5 }, { instrument: 'Clarinet', hours: 6.5 }, { instrument: 'Drums', hours: 8 },
            { instrument: 'Flute', hours: 4 }, { instrument: 'Trombone', hours: 3.5 },
          ] },
          mark: { type: 'circle', size: 120 },
          encoding: {
            y: { field: 'instrument', type: 'nominal', title: null, sort: '-x' },
            x: { field: 'hours', type: 'quantitative', title: 'Hours per week' },
          },
        }),
      },
      {
        tier: 'advanced', slug: 'espresso-punchcard', title: 'Espresso punch card',
        summary: 'Circle area by count across a weekday and hour grid, with a size legend at the bottom.',
        features: ['punch card', 'size channel', 'ordinal grid', 'bottom legend'], darkSafe: true,
        spec: spec({
          title: { text: 'When the café pulls espresso shots', subtitle: 'Average cups per hour' },
          width: 480, height: 220,
          data: { values: espresso },
          mark: { type: 'circle', opacity: 0.85 },
          encoding: {
            x: { field: 'hour', type: 'ordinal', title: 'Hour', axis: { labelAngle: 0, grid: true } },
            y: { field: 'day', type: 'ordinal', sort: DAYS, title: null, axis: { grid: true } },
            size: { field: 'cups', type: 'quantitative', title: 'Cups', scale: { range: [0, 420] }, legend: { orient: 'bottom', direction: 'horizontal', symbolFillColor: C.muted, symbolStrokeColor: C.muted } },
            color: { value: C.coral },
          },
        }),
      },
      {
        tier: 'showcase', slug: 'heating-waffle', title: 'How 100 homes keep warm',
        summary: 'A unit chart from a sequence generator: calculate transforms place 100 circles on a grid and assign each a category.',
        features: ['sequence generator', 'calculate transforms', 'unit chart', 'right legend', 'shared palette config'], darkSafe: true,
        spec: spec({
          title: { text: 'How 100 homes in Brookvale keep warm', subtitle: 'Main heating system, one dot per home' },
          width: 260, height: 260,
          config: showConfig({ legend: { symbolSize: 120, labelFontSize: 12, rowPadding: 8 } }),
          data: { sequence: { start: 0, stop: 100, as: 'i' } },
          transform: [
            { calculate: 'datum.i % 10', as: 'column' },
            { calculate: 'floor(datum.i / 10)', as: 'row' },
            { calculate: cases, as: 'system' },
          ],
          mark: { type: 'circle', size: 300, opacity: 1 },
          encoding: {
            x: { field: 'column', type: 'ordinal', axis: null },
            y: { field: 'row', type: 'ordinal', axis: null },
            color: { field: 'system', type: 'nominal', title: null, sort: null, legend: { orient: 'right' } },
          },
        }),
      },
    ],
  };
})();

// ---------------------------------------------------------------- square
const square = (() => {
  const rows = 'ABCDEFGH'.split('');
  const rand = rng(17);
  const seats = [];
  rows.forEach((row, r) => {
    for (let seat = 1; seat <= 14; seat++) {
      const centre = 1 - Math.abs(seat - 7.5) / 7.5, front = 1 - r / 8;
      const p = rand();
      const status = p < 0.25 + 0.5 * centre * (0.5 + 0.5 * front) ? 'Sold' : p < 0.75 ? 'Open' : 'Held';
      seats.push({ row, seat, position: seat > 7 ? seat + 1 : seat, status });
    }
  });
  const tiles = [
    ['NH', 'North Holm', 2, 0, 34], ['GR', 'Greyrock', 3, 0, 22], ['WB', 'West Bay', 0, 1, 41], ['FA', 'Fairhaven', 1, 1, 48],
    ['MI', 'Mill Isle', 2, 1, 29], ['EP', 'East Point', 3, 1, 37], ['SA', 'Saltings', 0, 2, 19], ['OH', 'Old Harbour', 1, 2, 52],
    ['KE', 'Kestrel', 2, 2, 44], ['LU', 'Lundy Moor', 3, 2, 15], ['BR', 'Bramble', 4, 2, 26], ['CO', 'Coldwater', 1, 3, 31],
    ['SP', 'Spinney', 2, 3, 39], ['TH', 'Thornby', 3, 3, 12], ['SK', 'Skerry', 2, 4, 8],
  ].map(([code, name, col, row, solar]) => ({ code, name, col, row, solar }));
  return {
    id: 'square', title: 'Square', symbol: 'square.grid.2x2',
    summary: 'Square symbols, for seat maps, tile grid maps and scatter plots.',
    examples: [
      {
        tier: 'simple', slug: 'garden-plots', title: 'Garden plots',
        summary: 'A scatter plot drawn with filled squares and a colour legend.',
        features: ['square mark', 'color legend', 'size'], darkSafe: true,
        spec: spec({
          title: 'Sun and soil moisture in the allotment',
          data: { values: [
            { plot: 1, sun: 7.5, moisture: 31, crop: 'Beans' }, { plot: 2, sun: 6.2, moisture: 42, crop: 'Lettuce' },
            { plot: 3, sun: 8.1, moisture: 27, crop: 'Squash' }, { plot: 4, sun: 5.1, moisture: 48, crop: 'Lettuce' },
            { plot: 5, sun: 7.0, moisture: 36, crop: 'Beans' }, { plot: 6, sun: 8.6, moisture: 24, crop: 'Squash' },
            { plot: 7, sun: 6.6, moisture: 39, crop: 'Beans' }, { plot: 8, sun: 4.6, moisture: 52, crop: 'Lettuce' },
          ] },
          mark: { type: 'square', size: 110 },
          encoding: {
            x: { field: 'sun', type: 'quantitative', title: 'Sun per day (h)', scale: { zero: false } },
            y: { field: 'moisture', type: 'quantitative', title: 'Soil moisture (%)', scale: { zero: false } },
            color: { field: 'crop', type: 'nominal', title: 'Crop' },
          },
        }),
      },
      {
        tier: 'advanced', slug: 'theatre-seats', title: 'Theatre seat map',
        summary: 'Squares on a quantitative grid with an aisle gap, an explicit status colour range and a stage label layer.',
        features: ['seat map', 'explicit colour range', 'hidden axes with labels', 'layer for a label'], darkSafe: true,
        spec: spec({
          title: { text: 'Saturday matinee, stalls', subtitle: 'Seat availability two days before the show' },
          width: 420, height: 250,
          data: { values: seats },
          layer: [
            {
              mark: { type: 'square', size: 260, opacity: 1 },
              encoding: {
                x: { field: 'position', type: 'quantitative', axis: null, scale: { domain: [0, 16] } },
                y: { field: 'row', type: 'ordinal', title: null, axis: { domain: false, ticks: false, labelFontWeight: 'bold' } },
                color: {
                  field: 'status', type: 'nominal', title: null,
                  scale: { domain: ['Sold', 'Held', 'Open'], range: ['#64748B', C.amber, C.teal] },
                  legend: { orient: 'bottom', direction: 'horizontal', symbolType: 'square' },
                },
              },
            },
            {
              data: { values: [{ label: 'Stage' }] },
              mark: { type: 'text', fontSize: 12, fontWeight: 'bold', opacity: 0.7, baseline: 'bottom' },
              encoding: { text: { field: 'label' }, x: { datum: 8 }, y: { value: -10 } },
            },
          ],
        }),
      },
      {
        tier: 'showcase', slug: 'archipelago-tiles', title: 'Rooftop solar across an archipelago',
        summary: 'A tile grid map: large squares placed by grid position, a sequential palette ramp and contrast-aware labels.',
        features: ['tile grid map', 'large square symbols', 'contrast-aware text', 'gradient legend', 'shared palette config'], darkSafe: true,
        spec: spec({
          title: { text: 'Rooftop solar across the Marrow Isles', subtitle: 'Share of homes with solar panels, by district' },
          width: 380, height: 380,
          config: showConfig({ legend: { orient: 'bottom', gradientLength: 220, gradientThickness: 10, titleOrient: 'left' } }),
          data: { values: tiles },
          encoding: {
            x: { field: 'col', type: 'ordinal', axis: null, scale: { domain: [0, 1, 2, 3, 4] } },
            y: { field: 'row', type: 'ordinal', axis: null, scale: { domain: [0, 1, 2, 3, 4] } },
          },
          layer: [
            {
              mark: { type: 'square', size: 4200, opacity: 1, cornerRadius: 6 },
              encoding: {
                color: { field: 'solar', type: 'quantitative', title: 'Homes with solar (%)', scale: { domain: [0, 60], range: ['#E0E7FF', '#818CF8', '#3730A3'] } },
              },
            },
            {
              mark: { type: 'text', fontSize: 15, fontWeight: 'bold', dy: -7 },
              encoding: {
                text: { field: 'code' },
                color: { condition: { test: 'datum.solar > 28', value: '#FFFFFF' }, value: '#1E1B4B' },
              },
            },
            {
              mark: { type: 'text', fontSize: 11, dy: 10 },
              encoding: {
                text: { field: 'solar', type: 'quantitative', format: '.0f' },
                color: { condition: { test: 'datum.solar > 28', value: '#FFFFFF' }, value: '#1E1B4B' },
              },
            },
          ],
        }),
      },
    ],
  };
})();

// ---------------------------------------------------------------- boxplot
const boxplot = (() => {
  const rand = rng(41);
  const queues = { 'Billing': [22, 9], 'Accounts': [14, 6], 'Hardware': [38, 14], 'Shipping': [27, 10], 'Returns': [33, 11] };
  const responses = [];
  for (const [queue, [m, sd]] of Object.entries(queues)) for (let i = 0; i < 30; i++) {
    const outlier = rand() < 0.07 ? 2.6 : 1;
    responses.push({ queue, minutes: r0(Math.max(2, m * outlier + normal(rand) * sd)) });
  }
  const median = (xs) => { const v = [...xs].sort((a, b) => a - b); return (v[(v.length - 1) >> 1] + v[v.length >> 1]) / 2; };
  const queueOrder = Object.keys(queues).sort((a, b) => median(responses.filter((r) => r.queue === a).map((r) => r.minutes)) - median(responses.filter((r) => r.queue === b).map((r) => r.minutes)));
  const groups = { '18–29': [7.1, 1.1], '30–44': [6.9, 0.9], '45–59': [6.6, 0.9], '60–74': [7.2, 0.8], '75+': [7.6, 1.0] };
  const sleep = [];
  for (const [age, [m, sd]] of Object.entries(groups)) for (let i = 0; i < 40; i++) sleep.push({ age, hours: r1(m + normal(rand) * sd) });
  return {
    id: 'boxplot', title: 'Box plot', symbol: 'rectangle.split.3x1',
    summary: 'Median, quartiles and whiskers summarising a distribution per group.',
    examples: [
      {
        tier: 'simple', slug: 'commute-modes', title: 'Commute minutes by mode',
        summary: 'Three box plots computed from raw values.',
        features: ['boxplot composite mark', 'raw values', 'min-max whiskers'], darkSafe: false,
        spec: spec({
          title: 'Commute minutes by mode',
          data: { values: [
            ...[18, 22, 25, 19, 31, 27, 21, 24].map((minutes) => ({ mode: 'Bike', minutes })),
            ...[28, 35, 31, 42, 30, 38, 33, 29].map((minutes) => ({ mode: 'Bus', minutes })),
            ...[15, 26, 19, 41, 22, 34, 18, 24].map((minutes) => ({ mode: 'Car', minutes })),
          ] },
          width: 260,
          mark: { type: 'boxplot', extent: 'min-max' },
          encoding: {
            x: { field: 'mode', type: 'nominal', title: null, axis: { labelAngle: 0 } },
            y: { field: 'minutes', type: 'quantitative', title: 'Minutes' },
          },
        }),
      },
      {
        tier: 'advanced', slug: 'helpdesk-queues', title: 'Help desk response times',
        summary: 'Horizontal box plots in median order, with 1.5 IQR whiskers and outliers.',
        features: ['horizontal boxplot', 'explicit sort order', 'outliers', 'extent 1.5', 'box size'], darkSafe: true,
        spec: spec({
          title: { text: 'First response time by help desk queue', subtitle: 'Thirty tickets per queue; dots are outliers beyond 1.5 × IQR' },
          width: 460, height: 220,
          data: { values: responses },
          mark: { type: 'boxplot', extent: 1.5, size: 22, rule: { color: C.muted }, ticks: false },
          encoding: {
            y: { field: 'queue', type: 'nominal', title: null, sort: queueOrder },
            x: { field: 'minutes', type: 'quantitative', title: 'Minutes to first response' },
            color: { field: 'queue', type: 'nominal', legend: null },
          },
        }),
      },
      {
        tier: 'showcase', slug: 'sleep-by-age', title: 'Sleep by age group',
        summary: 'Box plots over jittered raw observations, with a reference rule and note for the recommended amount.',
        features: ['jitter with yOffset', 'boxplot parts styling', 'reference rule', 'annotation text', 'shared palette config'], darkSafe: true,
        spec: spec({
          title: { text: 'How long people sleep', subtitle: 'Self-reported nightly sleep, 200 people in a neighbourhood health survey' },
          width: 500, height: 280,
          config: showConfig({ axisY: { grid: false, domain: false, ticks: false, labelFontSize: 12 } }),
          data: { values: sleep },
          transform: [{ calculate: 'random() - 0.5', as: 'jitter' }],
          encoding: { y: { field: 'age', type: 'nominal', title: 'Age', sort: null } },
          layer: [
            {
              mark: { type: 'circle', size: 16, opacity: 0.35 },
              encoding: {
                x: { field: 'hours', type: 'quantitative', title: 'Hours of sleep', scale: { domain: [4, 10.5] } },
                yOffset: { field: 'jitter', type: 'quantitative', scale: { domain: [-1, 1] } },
                color: { field: 'age', type: 'nominal', legend: null },
              },
            },
            {
              mark: { type: 'boxplot', extent: 1.5, size: 16, outliers: false, opacity: 0.85, median: { color: '#FFFFFF', strokeWidth: 2 }, rule: { color: C.muted } },
              encoding: {
                x: { field: 'hours', type: 'quantitative', title: 'Hours of sleep' },
                color: { field: 'age', type: 'nominal', legend: null },
              },
            },
            {
              data: { values: [{ hours: 8, note: 'Recommended: 7 to 9 hours' }] },
              layer: [
                { mark: { type: 'rule', color: C.muted, strokeDash: [4, 4] }, encoding: { x: { field: 'hours', type: 'quantitative', title: 'Hours of sleep' }, y: null } },
                {
                  mark: { type: 'text', align: 'left', baseline: 'top', dx: 6, dy: -14, fontSize: 11, fontStyle: 'italic' },
                  encoding: { x: { field: 'hours', type: 'quantitative' }, y: { value: 0 }, text: { field: 'note' } },
                },
              ],
            },
          ],
        }),
      },
    ],
  };
})();

// ---------------------------------------------------------------- errorbar
const errorbar = (() => {
  const rand = rng(53);
  const reaction = [];
  for (const catalyst of ['Copper mesh', 'Nickel foam']) {
    for (const temp of [20, 30, 40, 50, 60, 70]) {
      const rate = (catalyst === 'Copper mesh' ? 0.8 : 0.55) * Math.exp(temp / 32) + normal(rand) * 0.08;
      reaction.push({ catalyst, temp, rate: r2(rate), error: r2(0.12 + temp / 400 + rand() * 0.06) });
    }
  }
  const effects = [
    ['Mulching', 'Soil', 9, 3, 15], ['Compost top-dressing', 'Soil', 14, 6, 22], ['Cover crops', 'Soil', 6, -2, 14],
    ['Drip irrigation', 'Water', 17, 11, 23], ['Rain barrels', 'Water', 4, -3, 11],
    ['Companion planting', 'Pests', 3, -6, 12], ['Insect netting', 'Pests', 12, 5, 19], ['Beetle banks', 'Pests', -2, -9, 5],
  ].map(([practice, area, estimate, low, high]) => ({ practice, area, estimate, low, high,
    label: `${estimate > 0 ? '+' : estimate < 0 ? '−' : ''}${Math.abs(estimate)}% (${low < 0 ? '−' + -low : low} to ${high})` }));
  return {
    id: 'errorbar', title: 'Error bar', symbol: 'plusminus',
    summary: 'Whiskers that show uncertainty or spread around an estimate.',
    examples: [
      {
        tier: 'simple', slug: 'sprout-length', title: 'Bean sprout length',
        summary: 'Means with standard-error bars computed from raw values, layered with points.',
        features: ['errorbar composite mark', 'extent stderr', 'mean points', 'layer'], darkSafe: false,
        spec: spec({
          title: 'Bean sprout length after five days',
          width: 260,
          data: { values: [
            ...[31, 35, 29, 38, 33, 36].map((mm) => ({ light: 'Dark', mm })),
            ...[24, 27, 22, 26, 29, 25].map((mm) => ({ light: 'Shade', mm })),
            ...[15, 18, 14, 19, 16, 17].map((mm) => ({ light: 'Sun', mm })),
          ] },
          encoding: { x: { field: 'light', type: 'nominal', title: 'Light', axis: { labelAngle: 0 } } },
          layer: [
            { mark: { type: 'errorbar', extent: 'stderr', ticks: { size: 14 } }, encoding: { y: { field: 'mm', type: 'quantitative', title: 'Length (mm)' } } },
            { mark: { type: 'point', filled: true, size: 60 }, encoding: { y: { aggregate: 'mean', field: 'mm', type: 'quantitative' } } },
          ],
        }),
      },
      {
        tier: 'advanced', slug: 'reaction-rates', title: 'Reaction rate by temperature',
        summary: 'Pre-computed uncertainties through the yError channel, two coloured series joined by lines.',
        features: ['yError channel', 'whisker ticks', 'color series', 'line and point layers'], darkSafe: true,
        spec: spec({
          title: { text: 'Reaction rate with two catalysts', subtitle: 'Mean of three runs ± instrument uncertainty' },
          width: 440, height: 260,
          data: { values: reaction },
          encoding: {
            x: { field: 'temp', type: 'quantitative', title: 'Temperature (°C)', scale: { domain: [15, 75] } },
            color: { field: 'catalyst', type: 'nominal', title: 'Catalyst' },
          },
          layer: [
            { mark: { type: 'line', strokeWidth: 1.5, opacity: 0.6 }, encoding: { y: { field: 'rate', type: 'quantitative', title: 'Rate (mmol/min)' } } },
            { mark: { type: 'errorbar', ticks: { size: 8 } }, encoding: { y: { field: 'rate', type: 'quantitative', title: 'Rate (mmol/min)' }, yError: { field: 'error' } } },
            { mark: { type: 'point', filled: true, size: 50 }, encoding: { y: { field: 'rate', type: 'quantitative', title: 'Rate (mmol/min)' } } },
          ],
        }),
      },
      {
        tier: 'showcase', slug: 'garden-trials', title: 'Garden practice trials',
        summary: 'A forest plot: confidence intervals as error bars, a no-effect rule, direction notes and a label column.',
        features: ['forest plot', 'x and x2 intervals', 'reference rule', 'label column', 'shared palette config'], darkSafe: true,
        spec: spec({
          title: { text: 'Which garden practices raised yields?', subtitle: 'Change in vegetable yield versus untreated beds, with 95% intervals, 64 allotments' },
          width: 380, height: 300,
          config: showConfig({ axisY: { grid: false, domain: false, ticks: false, labelFontSize: 12 }, legend: { orient: 'bottom' } }),
          data: { values: effects },
          encoding: { y: { field: 'practice', type: 'nominal', title: null, sort: null } },
          layer: [
            { mark: { type: 'rule', color: C.muted, strokeDash: [4, 4] }, encoding: { x: { datum: 0 }, y: null } },
            {
              mark: { type: 'errorbar', ticks: { size: 7 }, thickness: 2 },
              encoding: {
                x: { field: 'low', type: 'quantitative', title: 'Change in yield (%)', scale: { domain: [-15, 25] } },
                x2: { field: 'high' },
                color: { field: 'area', type: 'nominal', title: 'Practice area' },
              },
            },
            {
              mark: { type: 'square', size: 80, opacity: 1 },
              encoding: { x: { field: 'estimate', type: 'quantitative' }, color: { field: 'area', type: 'nominal' } },
            },
            {
              mark: { type: 'text', align: 'left', fontSize: 11 },
              encoding: { x: { value: 392 }, text: { field: 'label' } },
            },
            {
              data: { values: [{ x: -1, text: '← lower yield', align: 'right' }, { x: 1, text: 'higher yield →', align: 'left' }] },
              layer: [
                { transform: [{ filter: "datum.align == 'right'" }], mark: { type: 'text', align: 'right', baseline: 'bottom', fontSize: 10, opacity: 0.6, dy: -4 }, encoding: { x: { field: 'x', type: 'quantitative' }, y: { value: 0 }, text: { field: 'text' } } },
                { transform: [{ filter: "datum.align == 'left'" }], mark: { type: 'text', align: 'left', baseline: 'bottom', fontSize: 10, opacity: 0.6, dy: -4 }, encoding: { x: { field: 'x', type: 'quantitative' }, y: { value: 0 }, text: { field: 'text' } } },
              ],
            },
          ],
        }),
      },
    ],
  };
})();

// ---------------------------------------------------------------- errorband
const errorband = (() => {
  const seedlings = [];
  const rand = rng(61);
  for (const day of [2, 4, 6, 8, 10, 12]) for (let i = 0; i < 5; i++) seedlings.push({ day, height: r1(day * 4.2 + normal(rand) * (1 + day * 0.35)) });
  const servers = [];
  for (let week = 1; week <= 20; week++) {
    const a = 420 + 30 * Math.sin(week / 3) - week * 4, b = 510 - week * 11 + 20 * Math.cos(week / 2);
    servers.push({ week, server: 'Harbour cluster', median: r0(a), p10: r0(a * 0.72), p90: r0(a * 1.45 + 10 * Math.sin(week)) });
    servers.push({ week, server: 'Valley cluster', median: r0(b), p10: r0(b * 0.7), p90: r0(b * 1.6 - week * 3) });
  }
  // Observed temperatures for June 1–16, forecasts with widening bands for June 17–30.
  const obs = [11, 12.9, 13.6, 13.1, 13.5, 15, 17.1, 16.9, 17.2, 16.6, 17.1, 18.8, 20.1, 18.5, 18.9, 18.7];
  const fc = [20.8, 19.3, 19.4, 19.6, 19.5, 20.3, 19.3, 18.9, 17.4, 17.2, 17.9, 17.2, 17.3, 16.8];
  const weather = [];
  obs.forEach((t, i) => weather.push({ day: i + 1, kind: 'Observed', temp: t }));
  weather.push({ day: 16, kind: 'Forecast', temp: obs[15], lo50: obs[15], hi50: obs[15], lo90: obs[15], hi90: obs[15] });
  fc.forEach((t, i) => {
    const w = 0.5 + i * 0.28;
    weather.push({ day: 17 + i, kind: 'Forecast', temp: t, lo50: r1(t - w), hi50: r1(t + w), lo90: r1(t - w * 2.2), hi90: r1(t + w * 2.2) });
  });
  return {
    id: 'errorband', title: 'Error band', symbol: 'chart.line.flattrend.xyaxis',
    summary: 'A shaded band around a line, for confidence intervals and forecast ranges.',
    examples: [
      {
        tier: 'simple', slug: 'seedling-growth', title: 'Seedling growth',
        summary: 'A standard-error band computed from replicates, under the line of means.',
        features: ['errorband composite mark', 'extent stderr', 'mean line', 'layer'], darkSafe: true,
        spec: spec({
          title: 'Seedling height, five pots per day',
          data: { values: seedlings },
          encoding: { x: { field: 'day', type: 'quantitative', title: 'Day' } },
          layer: [
            { mark: { type: 'errorband', extent: 'stderr' }, encoding: { y: { field: 'height', type: 'quantitative', title: 'Height (mm)' } } },
            { mark: 'line', encoding: { y: { aggregate: 'mean', field: 'height', type: 'quantitative' } } },
          ],
        }),
      },
      {
        tier: 'advanced', slug: 'page-load-times', title: 'Page load times on two clusters',
        summary: 'Pre-computed 10th–90th percentile bands with y and y2, coloured per series, under median lines.',
        features: ['y and y2 band', 'multiple series', 'band opacity', 'monotone interpolation'], darkSafe: true,
        spec: spec({
          title: { text: 'Page load time on two server clusters', subtitle: 'Median line with the 10th to 90th percentile band, milliseconds' },
          width: 480, height: 260,
          data: { values: servers },
          encoding: {
            x: { field: 'week', type: 'quantitative', title: 'Week', scale: { domain: [1, 20] } },
            color: { field: 'server', type: 'nominal', title: null, legend: { orient: 'top' } },
          },
          layer: [
            { mark: { type: 'errorband', opacity: 0.2, interpolate: 'monotone' }, encoding: { y: { field: 'p10', type: 'quantitative', title: 'Load time (ms)' }, y2: { field: 'p90' } } },
            { mark: { type: 'line', interpolate: 'monotone', strokeWidth: 2 }, encoding: { y: { field: 'median', type: 'quantitative' } } },
          ],
        }),
      },
      {
        tier: 'showcase', slug: 'temperature-forecast', title: 'Temperature forecast',
        summary: 'Nested 50% and 90% forecast bands, an observed line that turns dashed, a today rule and notes.',
        features: ['nested bands', 'strokeDash by field', 'today rule', 'band labels', 'shared palette config'], darkSafe: true,
        spec: spec({
          title: { text: 'Daily mean temperature in Port Alder', subtitle: 'June 2026: observed until the 16th, then the ensemble forecast' },
          width: 560, height: 290,
          config: showConfig({ axisX: { grid: false } }),
          data: { values: weather },
          encoding: { x: { field: 'day', type: 'quantitative', title: 'Day of June', scale: { domain: [1, 30], nice: false } } },
          layer: [
            {
              transform: [{ filter: "datum.kind == 'Forecast'" }],
              mark: { type: 'errorband', color: C.coral, opacity: 0.16, interpolate: 'monotone' },
              encoding: { y: { field: 'lo90', type: 'quantitative', title: 'Temperature (°C)', scale: { domain: [6, 26] } }, y2: { field: 'hi90' } },
            },
            {
              transform: [{ filter: "datum.kind == 'Forecast'" }],
              mark: { type: 'errorband', color: C.coral, opacity: 0.3, interpolate: 'monotone' },
              encoding: { y: { field: 'lo50', type: 'quantitative', title: 'Temperature (°C)' }, y2: { field: 'hi50' } },
            },
            {
              mark: { type: 'line', strokeWidth: 2.5, interpolate: 'monotone' },
              encoding: {
                y: { field: 'temp', type: 'quantitative', title: 'Temperature (°C)' },
                color: { field: 'kind', type: 'nominal', title: null, scale: { domain: ['Observed', 'Forecast'], range: [C.sky, C.coral] }, legend: { orient: 'top-left' } },
                strokeDash: { field: 'kind', type: 'nominal', title: null, scale: { domain: ['Observed', 'Forecast'], range: [[1, 0], [6, 4]] } },
              },
            },
            {
              data: { values: [{ day: 16, note: 'Today' }] },
              layer: [
                { mark: { type: 'rule', color: C.muted, strokeDash: [2, 3] }, encoding: { x: { field: 'day', type: 'quantitative' } } },
                { mark: { type: 'text', align: 'left', baseline: 'top', dx: 5, dy: 4, fontSize: 11, fontWeight: 'bold' }, encoding: { x: { field: 'day', type: 'quantitative' }, y: { value: 0 }, text: { field: 'note' } } },
              ],
            },
            {
              data: { values: [{ day: 29.6, temp: 23.9, note: '90% range' }, { day: 29.6, temp: 20.4, note: '50% range' }] },
              mark: { type: 'text', align: 'right', fontSize: 10, fontStyle: 'italic', opacity: 0.75 },
              encoding: { x: { field: 'day', type: 'quantitative' }, y: { field: 'temp', type: 'quantitative' }, text: { field: 'note' } },
            },
          ],
        }),
      },
    ],
  };
})();

// ---------------------------------------------------------------- trail
const trail = (() => {
  const river = [0, 8, 16, 24, 32, 40, 48, 56, 64, 72].map((km, i) => ({ km, elevation: r0(620 * Math.exp(-km / 26)), width: r0(3 + i * i * 0.9) }));
  const rand = rng(71);
  const ride = [];
  for (const rider of ['Mara', 'Teo']) {
    for (let km = 0; km <= 60; km += 3) {
      const hill = Math.exp(-((km - 24) ** 2) / 40) + 0.7 * Math.exp(-((km - 45) ** 2) / 20);
      const speed = (rider === 'Mara' ? 29 : 27) - 11 * hill + normal(rand) * 0.8 - (rider === 'Teo' ? km / 30 : 0);
      ride.push({ rider, km, speed: r1(speed), heartRate: r0(128 + 38 * hill + (rider === 'Teo' ? km / 4 : 0) + normal(rand) * 3) });
    }
  }
  const towns = {
    'Port Alder': { daylight: [8.1, 9.8, 11.8, 13.9, 15.7, 16.7, 16.2, 14.6, 12.6, 10.5, 8.6, 7.6], temp: [4.1, 4.6, 6.8, 9.4, 12.6, 15.3, 17.4, 17.2, 14.8, 11.4, 7.6, 5.0] },
    'Sunvale': { daylight: [9.9, 10.9, 12.0, 13.2, 14.2, 14.8, 14.5, 13.6, 12.4, 11.2, 10.1, 9.6], temp: [7.9, 9.1, 12.4, 15.6, 19.8, 24.2, 27.3, 27.0, 23.1, 18.0, 12.6, 8.9] },
  };
  const year = [];
  for (const [town, { daylight, temp }] of Object.entries(towns)) MONTHS.forEach((month, i) => year.push({ town, month, index: i + 1, daylight: daylight[i], temp: temp[i] }));
  return {
    id: 'trail', title: 'Trail', symbol: 'scribble.variable',
    summary: 'A line whose width varies with a value along its path.',
    examples: [
      {
        tier: 'simple', slug: 'river-course', title: 'A river on its way to the sea',
        summary: 'A trail whose width grows with the river width.',
        features: ['trail mark', 'size channel'], darkSafe: true,
        spec: spec({
          title: 'The Wend from spring to sea',
          data: { values: river },
          mark: 'trail',
          encoding: {
            x: { field: 'km', type: 'quantitative', title: 'Distance from the spring (km)' },
            y: { field: 'elevation', type: 'quantitative', title: 'Elevation (m)' },
            size: { field: 'width', type: 'quantitative', title: 'River width (m)' },
          },
        }),
      },
      {
        tier: 'advanced', slug: 'two-riders', title: 'Two riders on a hilly course',
        summary: 'Two trails coloured by rider with width from heart rate, and a custom size range.',
        features: ['multiple trails', 'size range', 'color and size legends', 'scale zero false'], darkSafe: true,
        spec: spec({
          title: { text: 'Speed and effort on the Ridge 60 course', subtitle: 'Trail width shows heart rate' },
          width: 480, height: 260,
          data: { values: ride },
          mark: { type: 'trail', opacity: 0.85 },
          encoding: {
            x: { field: 'km', type: 'quantitative', title: 'Distance (km)', scale: { domain: [0, 60] } },
            y: { field: 'speed', type: 'quantitative', title: 'Speed (km/h)', scale: { zero: false } },
            size: { field: 'heartRate', type: 'quantitative', title: 'Heart rate (bpm)', scale: { range: [1, 12], zero: false } },
            color: { field: 'rider', type: 'nominal', title: 'Rider' },
          },
        }),
      },
      {
        tier: 'showcase', slug: 'seasons-loop', title: 'Daylight and warmth through the year',
        summary: 'Connected scatter plots drawn as trails that thicken from January to December, with month labels.',
        features: ['connected scatter', 'order channel', 'size by month', 'selective labels', 'shared palette config'], darkSafe: true,
        spec: spec({
          title: { text: 'Two towns, two seasonal loops', subtitle: 'Average daylight against average temperature, January to December; the trail thickens as the year goes on' },
          width: 480, height: 320,
          config: showConfig({ legend: { orient: 'top' } }),
          data: { values: year },
          encoding: {
            x: { field: 'daylight', type: 'quantitative', title: 'Daylight (hours)', scale: { domain: [7, 17.5] } },
            y: { field: 'temp', type: 'quantitative', title: 'Mean temperature (°C)', scale: { domain: [0, 30] } },
            order: { field: 'index' },
            color: { field: 'town', type: 'nominal', title: null },
          },
          layer: [
            { mark: { type: 'trail', opacity: 0.85 }, encoding: { size: { field: 'index', type: 'quantitative', legend: null, scale: { range: [1, 9] } } } },
            { mark: { type: 'circle', size: 30, opacity: 1 } },
            {
              transform: [{ filter: { field: 'month', oneOf: ['Jan', 'Apr', 'Jul', 'Oct'] } }],
              mark: { type: 'text', dx: 10, dy: -8, align: 'left', fontSize: 11, fontWeight: 'bold' },
              encoding: { text: { field: 'month' } },
            },
          ],
        }),
      },
    ],
  };
})();

// ---------------------------------------------------------------- geoshape
// Rings are listed clockwise (longitude, latitude), the winding d3-geo expects for small polygons.
function ring(points) { return [...points, points[0]]; }
function blob(cx, cy, rx, ry, seed, n = 18) {
  const rand = rng(seed);
  const pts = [];
  for (let i = 0; i < n; i++) {
    const a = -i / n * 2 * Math.PI; // clockwise
    const k = 0.78 + rand() * 0.38;
    pts.push([r2(cx + Math.cos(a) * rx * k), r2(cy + Math.sin(a) * ry * k)]);
  }
  return ring(pts);
}
const geoshape = (() => {
  const fields = {
    type: 'FeatureCollection',
    features: [
      { type: 'Feature', properties: { crop: 'Barley' }, geometry: { type: 'Polygon', coordinates: [ring([[0, 0], [0, 1], [1.2, 1.1], [1.1, 0]])] } },
      { type: 'Feature', properties: { crop: 'Clover' }, geometry: { type: 'Polygon', coordinates: [ring([[1.1, 0], [1.2, 1.1], [2.2, 0.9], [2.0, -0.1]])] } },
      { type: 'Feature', properties: { crop: 'Orchard' }, geometry: { type: 'Polygon', coordinates: [ring([[0, 1], [0.1, 1.9], [1.3, 2.0], [1.2, 1.1]])] } },
      { type: 'Feature', properties: { crop: 'Meadow' }, geometry: { type: 'Polygon', coordinates: [ring([[1.2, 1.1], [1.3, 2.0], [2.3, 1.8], [2.2, 0.9]])] } },
    ],
  };
  // A 4 x 3 grid of districts with shared, jittered corners, so neighbours fit together.
  const rand = rng(83);
  const names = ['Northmoor', 'Kettle', 'Highfold', 'Cairn', 'Westwick', 'Market', 'Brook', 'Eastholm', 'Saltpan', 'Quay', 'Lowfield', 'Shingle'];
  const corner = [];
  for (let j = 0; j <= 3; j++) {
    corner.push([]);
    for (let i = 0; i <= 4; i++) {
      const edge = i === 0 || i === 4 || j === 0 || j === 3;
      corner[j].push([r2(i * 0.5 + (edge ? 0 : (rand() - 0.5) * 0.22)), r2(1.5 - j * 0.5 + (edge ? 0 : (rand() - 0.5) * 0.22))]);
    }
  }
  const districts = [];
  const centroids = [];
  for (let j = 0; j < 3; j++) for (let i = 0; i < 4; i++) {
    const name = names[j * 4 + i];
    const lanes = r1(4 + rand() * 30 + (i === 1 && j === 1 ? 10 : 0));
    // Clockwise: top-left, top-right, bottom-right, bottom-left (latitude decreases with j).
    const tl = corner[j][i], tr = corner[j][i + 1], br = corner[j + 1][i + 1], bl = corner[j + 1][i];
    districts.push({ type: 'Feature', properties: { name, lanes }, geometry: { type: 'Polygon', coordinates: [ring([tl, tr, br, bl])] } });
    centroids.push({ name, lanes, lon: r2((tl[0] + tr[0] + br[0] + bl[0]) / 4), lat: r2((tl[1] + tr[1] + br[1] + bl[1]) / 4) });
  }
  // A fictional archipelago in the open ocean, around 20° S, 150° W.
  const islands = {
    type: 'FeatureCollection',
    features: [
      { type: 'Feature', properties: { name: 'Marrow' }, geometry: { type: 'Polygon', coordinates: [blob(-150.2, -19.6, 1.3, 0.9, 3, 22)] } },
      { type: 'Feature', properties: { name: 'Little Marrow' }, geometry: { type: 'Polygon', coordinates: [blob(-147.9, -18.7, 0.55, 0.4, 5)] } },
      { type: 'Feature', properties: { name: 'Tern' }, geometry: { type: 'Polygon', coordinates: [blob(-152.6, -21.0, 0.7, 0.5, 9)] } },
      { type: 'Feature', properties: { name: 'Skerry' }, geometry: { type: 'Polygon', coordinates: [blob(-148.6, -21.6, 0.4, 0.35, 12)] } },
    ],
  };
  const ports = [
    { port: 'Alder', lon: -150.6, lat: -19.3, role: 'Hub' }, { port: 'Copse', lon: -149.4, lat: -20.1, role: 'Port' },
    { port: 'Fen', lon: -147.9, lat: -18.6, role: 'Port' }, { port: 'Gull', lon: -152.6, lat: -21.0, role: 'Port' },
    { port: 'Reef', lon: -148.6, lat: -21.6, role: 'Port' },
  ];
  const at = (name) => { const p = ports.find((x) => x.port === name); return [p.lon, p.lat]; };
  const routes = {
    type: 'FeatureCollection',
    features: [['Alder', 'Fen', 'Daily'], ['Alder', 'Gull', 'Daily'], ['Copse', 'Reef', 'Weekly'], ['Alder', 'Copse', 'Daily'], ['Fen', 'Reef', 'Weekly']]
      .map(([a, b, service]) => ({ type: 'Feature', properties: { service }, geometry: { type: 'LineString', coordinates: [at(a), at(b)] } })),
  };
  return {
    id: 'geoshape', title: 'Geoshape', symbol: 'map',
    summary: 'Maps from inline GeoJSON with a projection: regions, routes and graticules.',
    examples: [
      {
        tier: 'simple', slug: 'farm-fields', title: 'Fields of a small farm',
        summary: 'Four GeoJSON polygons coloured by a property, with a Mercator projection.',
        features: ['geoshape mark', 'inline GeoJSON', 'format property', 'projection'], darkSafe: true,
        spec: spec({
          title: 'Fields of Hollow Farm',
          width: 300, height: 260,
          data: { values: fields, format: { type: 'json', property: 'features' } },
          projection: { type: 'mercator' },
          mark: { type: 'geoshape', stroke: '#FFFFFF', strokeWidth: 1.5 },
          encoding: { color: { field: 'properties.crop', type: 'nominal', title: 'Crop' } },
        }),
      },
      {
        tier: 'advanced', slug: 'cycle-lanes', title: 'Cycle lanes by district',
        summary: 'A choropleth of twelve invented districts with district labels placed by longitude and latitude.',
        features: ['choropleth', 'quantitative colour', 'longitude and latitude text', 'layered projection'], darkSafe: true,
        spec: spec({
          title: { text: 'Cycle lanes in the twelve districts of Brookvale', subtitle: 'Kilometres of protected lane' },
          width: 440, height: 320,
          projection: { type: 'mercator' },
          layer: [
            {
              data: { values: { type: 'FeatureCollection', features: districts }, format: { type: 'json', property: 'features' } },
              mark: { type: 'geoshape', stroke: '#FFFFFF', strokeWidth: 1.5 },
              encoding: { color: { field: 'properties.lanes', type: 'quantitative', title: 'km', scale: { scheme: 'tealblues' } } },
            },
            {
              data: { values: centroids },
              mark: { type: 'text', fontSize: 11, fontWeight: 'bold' },
              encoding: {
                longitude: { field: 'lon', type: 'quantitative' },
                latitude: { field: 'lat', type: 'quantitative' },
                text: { field: 'name' },
                color: { condition: { test: 'datum.lanes > 20', value: '#FFFFFF' }, value: '#0F172A' },
              },
            },
          ],
        }),
      },
      {
        tier: 'showcase', slug: 'ferry-routes', title: 'Ferry routes of the Marrow Isles',
        summary: 'An orthographic map of an invented archipelago: sphere and graticule generators, islands, routes by service and labelled ports.',
        features: ['sphere and graticule generators', 'orthographic projection', 'LineString routes', 'strokeDash by field', 'labelled points', 'shared palette config'], darkSafe: true,
        spec: spec({
          title: { text: 'Ferry routes of the Marrow Isles', subtitle: 'An invented archipelago in the open ocean' },
          width: 540, height: 360,
          config: showConfig({ legend: { orient: 'bottom-right', symbolType: 'stroke' } }),
          projection: { type: 'orthographic', rotate: [150, 20, 0], scale: 2600, translate: [270, 180] },
          layer: [
            { data: { sphere: true }, mark: { type: 'geoshape', fill: C.sky, fillOpacity: 0.1 } },
            { data: { graticule: { step: [1, 1] } }, mark: { type: 'geoshape', filled: false, stroke: C.muted, strokeWidth: 0.5, strokeOpacity: 0.5 } },
            {
              data: { values: islands, format: { type: 'json', property: 'features' } },
              mark: { type: 'geoshape', fill: C.teal, fillOpacity: 0.35, stroke: C.teal, strokeWidth: 1.5 },
            },
            {
              data: { values: routes, format: { type: 'json', property: 'features' } },
              mark: { type: 'geoshape', filled: false, strokeWidth: 2 },
              encoding: {
                stroke: { field: 'properties.service', type: 'nominal', title: 'Ferry service', scale: { domain: ['Daily', 'Weekly'], range: [C.coral, C.amber] } },
                strokeDash: { field: 'properties.service', type: 'nominal', title: 'Ferry service', scale: { domain: ['Daily', 'Weekly'], range: [[1, 0], [5, 4]] } },
              },
            },
            {
              data: { values: ports },
              encoding: { longitude: { field: 'lon', type: 'quantitative' }, latitude: { field: 'lat', type: 'quantitative' } },
              layer: [
                { mark: { type: 'circle', opacity: 1, color: C.coral, stroke: '#FFFFFF', strokeWidth: 1.5 }, encoding: { size: { condition: { test: "datum.role == 'Hub'", value: 150 }, value: 60 } } },
                { mark: { type: 'text', dy: -13, fontSize: 12, fontWeight: 'bold' }, encoding: { text: { field: 'port' } } },
              ],
            },
          ],
        }),
      },
    ],
  };
})();

export default [rule, tick, circle, square, boxplot, errorbar, errorband, trail, geoshape];
