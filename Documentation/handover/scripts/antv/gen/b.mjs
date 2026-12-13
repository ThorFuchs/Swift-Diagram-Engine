import { P, rng, normal, round, months, ex } from './util.mjs';

const MID = '#64748B'; // slate 500: readable on white and on dark backgrounds
const INK = '#6366F1'; // indigo 500, the accent for text that must read in both modes

const waits = () => {
  const r = rng(31);
  const desks = [['Passports', 18, 6], ['Licences', 26, 9], ['Permits', 12, 4], ['Registrations', 21, 11]];
  return desks.flatMap(([desk, m, sd]) => Array.from({ length: 40 }, () => ({ desk, minutes: round(Math.max(2, normal(r, m, sd) + (r() < 0.05 ? 25 : 0)), 0) })));
};

const boxplot = {
  id: 'boxplot', title: 'Box plot', symbol: 'rectangle.split.3x1',
  summary: 'Boxplot and box marks summarise a distribution with quartiles, whiskers and outliers.',
  examples: [
    ex('simple', 'service-desks', 'Waiting time at four desks', 'The boxplot mark computes quartiles and outliers from raw values.',
      ['boxplot mark', 'automatic quartiles', 'outliers'], {
        type: 'boxplot',
        title: 'Waiting time at the town hall (minutes)',
        data: waits(),
        encode: { x: 'desk', y: 'minutes' },
        axis: { x: { title: false } },
      }),
    ex('advanced', 'battery-life', 'Battery life by phone model', 'Precomputed five-number summaries drawn with the box mark, coloured by brand series and dodged.',
      ['box mark', 'precomputed quartiles', 'series colour', 'scale padding', 'legend'], {
        type: 'box',
        title: { title: 'Battery life in a lab test', subtitle: 'Hours of mixed use; whiskers show minimum and maximum, from 30 units each' },
        data: [
          ['Aster 5', 'Budget', [14, 17.5, 19, 20.5, 23]], ['Aster 6', 'Budget', [16, 18.5, 20, 21.5, 24]],
          ['Borea X', 'Flagship', [19, 22, 23.5, 25, 27]], ['Borea X Mini', 'Flagship', [15, 17, 18.5, 19.5, 21]],
          ['Cobalt Go', 'Rugged', [24, 27, 28.5, 30.5, 34]], ['Cobalt Pro', 'Rugged', [26, 29.5, 31, 32, 35]],
        ].map(([model, line, y]) => ({ model, line, y })),
        encode: { x: 'model', y: 'y', color: 'line' },
        scale: { x: { paddingInner: 0.5, paddingOuter: 0.25 }, color: { range: [P[5], P[0], P[1]] } },
        axis: { x: { title: false }, y: { title: 'Hours' } },
        legend: { color: { position: 'top', title: false } },
        style: { stroke: MID, fillOpacity: 0.85 },
      }),
    ex('showcase', 'tide-pools', 'Tide pool temperatures', 'G2\'s academy theme with translucent boxes, jittered raw readings on top and a shared palette.',
      ['academy theme', 'boxplot with points', 'jitterX transform', 'palette', 'layered marks'], {
        type: 'view',
        theme: { type: 'academy' },
        title: { title: 'Tide pool temperatures at low tide', subtitle: 'Readings from four pools over a summer, °C; each dot is one reading' },
        data: (() => {
          const r = rng(41);
          const pools = [['North Ledge', 17, 1.4], ['Seal Rock', 19.5, 2.2], ['Kelp Garden', 16.2, 1], ['Sunny Shelf', 22.4, 2.8]];
          return pools.flatMap(([pool, m, sd]) => Array.from({ length: 36 }, () => ({ pool, celsius: round(normal(r, m, sd), 1) })));
        })(),
        scale: { color: { range: [P[5], P[0], P[1], P[2]] }, x: { padding: 0.3 } },
        axis: { x: { title: false }, y: { title: '°C' } },
        legend: false,
        children: [
          { type: 'boxplot', encode: { x: 'pool', y: 'celsius', color: 'pool' }, style: { fillOpacity: 0.22, lineWidth: 1.5, point: false } },
          { type: 'point', encode: { x: 'pool', y: 'celsius', color: 'pool', shape: 'point' }, transform: [{ type: 'jitterX', padding: 0.3 }], style: { r: 2.5, fillOpacity: 0.65 } },
        ],
      }),
  ],
};

const sleepData = () => {
  const r = rng(51);
  const groups = [['Teens', 8.1, 1.1], ['Twenties', 7.2, 1.0], ['Forties', 6.8, 0.8], ['Seventies', 7.4, 1.3]];
  return groups.flatMap(([group, m, sd]) => Array.from({ length: 60 }, () => ({ group, hours: round(normal(r, m, sd), 2) })));
};

const density = {
  id: 'violin', title: 'Density and violin', symbol: 'waveform.path',
  summary: 'Density marks draw a kernel density estimate, mirrored as violins per group.',
  examples: [
    ex('simple', 'pumpkin-weights', 'Pumpkin weights in two fields', 'Two violins from the kde data transform and the density mark.',
      ['density mark', 'kde transform', 'groupBy'], {
        type: 'density',
        title: 'Pumpkin weights (kg)',
        data: {
          type: 'inline',
          value: (() => {
            const r = rng(61);
            return [...Array.from({ length: 40 }, () => ({ field: 'East field', kg: round(normal(r, 6, 1.5), 1) })),
              ...Array.from({ length: 40 }, () => ({ field: 'West field', kg: round(normal(r, 8.5, 2), 1) }))];
          })(),
          transform: [{ type: 'kde', field: 'kg', groupBy: ['field'], size: 30, width: 3 }],
        },
        encode: { x: 'field', y: 'y', size: 'size', color: 'field' },
        axis: { x: { title: false }, y: { title: false } },
      }),
    ex('advanced', 'sleep-by-age', 'Sleep by age group', 'Violins with a box plot inside each one, from the same inline data.',
      ['violin plot', 'boxplot overlay', 'shared colour', 'palette', 'kde size and width'], {
        type: 'view',
        title: { title: 'Hours of sleep by age group', subtitle: 'Wearable data from 240 volunteers, one typical night each' },
        data: sleepData(),
        axis: { x: { title: false }, y: { title: 'Hours' } },
        legend: false,
        scale: { color: { range: [P[0], P[1], P[3], P[2]] } },
        children: [
          {
            type: 'density',
            data: { transform: [{ type: 'kde', field: 'hours', groupBy: ['group'], size: 30, width: 3 }] },
            encode: { x: 'group', y: 'y', size: 'size', color: 'group' },
            style: { fillOpacity: 0.35 },
          },
          { type: 'boxplot', encode: { x: 'group', y: 'hours', color: 'group', shape: 'violin' }, style: { point: false, lineWidth: 1.5 } },
        ],
      }),
    ex('showcase', 'espresso-extraction', 'Espresso extraction times', 'Violins in the shared palette with quartile boxes and a labelled target band.',
      ['violin plot', 'boxplot overlay', 'rangeY target band', 'band label', 'palette', 'kde bandwidth'], {
        type: 'view',
        title: { title: 'How long a shot takes at five cafés', subtitle: 'Seconds of extraction for 50 espressos per café; the band is the 25-30 s target' },
        data: (() => {
          const r = rng(71);
          const cafes = [['The Daily Grind', 27, 2], ['Kettle & Co', 24, 3.5], ['Bean There', 29, 2.5], ['Slow Drip', 33, 4], ['Corner Cup', 26, 5]];
          return cafes.flatMap(([cafe, m, sd]) => Array.from({ length: 50 }, () => ({ cafe, seconds: round(normal(r, m, sd), 1) })));
        })(),
        scale: { color: { range: [P[0], P[1], P[2], P[4], P[5]] }, y: { domain: [12, 46] } },
        axis: { x: { title: false }, y: { title: 'Seconds' } },
        legend: false,
        children: [
          {
            type: 'rangeY', data: [{ from: 25, to: 30 }], encode: { y: 'from', y1: 'to' },
            style: { fill: P[3], fillOpacity: 0.14 },
            labels: [{ text: 'Target 25-30 s', position: 'right', textAlign: 'end', dx: -6, fill: '#D97706', fontSize: 11, fontWeight: 'bold' }],
          },
          {
            type: 'density',
            data: { transform: [{ type: 'kde', field: 'seconds', groupBy: ['cafe'], size: 30, width: 3 }] },
            encode: { x: 'cafe', y: 'y', size: 'size', color: 'cafe' },
            style: { fillOpacity: 0.5 },
          },
          { type: 'boxplot', encode: { x: 'cafe', y: 'seconds', color: 'cafe', shape: 'violin' }, style: { point: false, lineWidth: 1.2 } },
        ],
      }, { size: [760, 500] }),
  ],
};

const range = {
  id: 'range', title: 'Range bands', symbol: 'rectangle.dashed',
  summary: 'Range, rangeX and rangeY marks shade rectangles and bands in data space.',
  examples: [
    ex('simple', 'heatwave-week', 'A heatwave week', 'A rangeX band behind a line marks the days of a heatwave.',
      ['rangeX mark', 'line mark', 'layered view'], {
        type: 'view',
        title: 'Daily high in July (°C)',
        data: Array.from({ length: 21 }, (_, i) => ({ day: i + 1, high: [24, 25, 23, 26, 27, 29, 31, 33, 34, 33, 32, 28, 26, 25, 24, 26, 27, 25, 24, 23, 24][i] })),
        children: [
          { type: 'rangeX', data: [{ start: 7, end: 11 }], encode: { x: 'start', x1: 'end' } },
          { type: 'line', encode: { x: 'day', y: 'high' } },
        ],
        axis: { x: { title: 'Day' }, y: { title: false } },
      }),
    ex('advanced', 'greenhouse-climate', 'Greenhouse climate readings', 'A range rectangle marks the ideal zone of temperature and humidity, a rangeY band the mould risk.',
      ['range mark', 'rangeY mark', 'band labels', 'scatter overlay', 'palette'], {
        type: 'view',
        title: { title: 'Greenhouse readings for tomato seedlings', subtitle: 'Hourly temperature and humidity over three days' },
        data: (() => {
          const r = rng(81);
          return Array.from({ length: 72 }, (_, h) => {
            const t = 21 + 4 * Math.sin((h - 9) / 24 * 2 * Math.PI) + normal(r, 0, 0.8);
            return { celsius: round(t, 1), humidity: round(78 - 2.2 * (t - 16) + normal(r, 0, 3), 0) };
          });
        })(),
        scale: { x: { domain: [14, 28] }, y: { domain: [40, 90] } },
        axis: { x: { title: 'Temperature (°C)' }, y: { title: 'Relative humidity (%)' } },
        children: [
          {
            type: 'rangeY', data: [{ from: 80, to: 90 }], encode: { y: 'from', y1: 'to' }, style: { fill: P[6], fillOpacity: 0.1 },
            labels: [{ text: 'Mould risk', position: 'left', textAlign: 'start', dx: 8, fill: '#F43F5E', fontSize: 11 }],
          },
          {
            type: 'range', data: [{ x: [20, 25], y: [55, 70] }], encode: { x: 'x', y: 'y' },
            style: { fill: P[1], fillOpacity: 0.14, stroke: P[1], lineDash: [4, 3], lineWidth: 1 },
            labels: [{ text: 'Ideal zone', position: 'top-left', dx: 6, dy: 10, fill: '#14B8A6', fontSize: 11, fontWeight: 'bold' }],
          },
          { type: 'point', encode: { x: 'celsius', y: 'humidity', shape: 'point' }, style: { fill: P[0], fillOpacity: 0.55, r: 3.5, lineWidth: 0 } },
        ],
      }),
    ex('showcase', 'mountain-village', 'Climate of a mountain village', 'Floating monthly ranges coloured by mean, season bands with rangeX, a comfort band with rangeY and a mean line.',
      ['floating intervals', 'rangeX seasons', 'rangeY comfort band', 'sequential palette', 'rounded corners', 'dark-safe line colour'], {
        type: 'view',
        title: { title: 'A year in a mountain village', subtitle: 'Average daily low to high per month, °C, with the mean and the comfortable range' },
        data: months.map((month, i) => {
          const low = [-7, -6, -2, 2, 6, 10, 12, 12, 8, 4, -1, -5][i];
          const high = [2, 4, 8, 12, 17, 21, 24, 23, 19, 13, 7, 3][i];
          return { month, low, high, mean: (low + high) / 2 };
        }),
        scale: { x: { domain: months }, y: { domain: [-10, 30] }, color: { type: 'linear', domain: [-3, 18], range: [P[5], P[4], P[2]] } },
        axis: { x: { title: false, tick: false }, y: { title: false, labelFormatter: '~d', gridLineDash: [2, 4] } },
        legend: false,
        children: [
          {
            type: 'rangeX', data: [{ from: 'Jan', to: 'Mar', season: 'Ski season' }, { from: 'Jun', to: 'Sep', season: 'Hiking season' }],
            encode: { x: 'from', x1: 'to' },
            style: { fill: MID, fillOpacity: 0.1 },
            labels: [{ text: 'season', position: 'top', textBaseline: 'top', dy: 6, fill: MID, fontSize: 11, fontWeight: 'bold' }],
          },
          {
            type: 'rangeY', data: [{ from: 18, to: 24 }], encode: { y: 'from', y1: 'to' }, style: { fill: P[1], fillOpacity: 0.1 },
            labels: [{ text: 'Comfortable 18-24 °C', position: 'right', textAlign: 'end', dx: -6, fill: '#14B8A6', fontSize: 11 }],
          },
          { type: 'interval', encode: { x: 'month', y: ['low', 'high'], color: 'mean' }, scale: { x: { padding: 0.45 } }, style: { radius: 8, fillOpacity: 0.95 } },
          { type: 'line', encode: { x: 'month', y: 'mean', shape: 'smooth' }, style: { stroke: MID, lineWidth: 2, lineDash: [5, 3] } },
          { type: 'point', encode: { x: 'month', y: 'mean', shape: 'point' }, style: { fill: MID, r: 3, lineWidth: 0 } },
        ],
      }),
  ],
};

const signups = () => {
  const r = rng(91);
  return Array.from({ length: 60 }, (_, d) => {
    const base = 120 + d * 1.6 + (d >= 18 ? 60 * Math.exp(-(d - 18) / 6) : 0) + (d >= 41 ? 90 * Math.exp(-(d - 41) / 4) : 0);
    return { day: d + 1, signups: Math.round(base + normal(r, 0, 9)) };
  });
};

const refLines = {
  id: 'reference-lines', title: 'Reference lines', symbol: 'ruler',
  summary: 'LineX and lineY marks draw vertical and horizontal rules for averages, targets and events.',
  examples: [
    ex('simple', 'reading-minutes', 'Reading minutes and the average', 'A lineY rule with a label marks the average of seven columns.',
      ['lineY mark', 'line label', 'layered view'], {
        type: 'view',
        title: 'Minutes read per day',
        data: [['Mon', 25], ['Tue', 40], ['Wed', 15], ['Thu', 35], ['Fri', 20], ['Sat', 60], ['Sun', 52]].map(([day, minutes]) => ({ day, minutes })),
        children: [
          { type: 'interval', encode: { x: 'day', y: 'minutes' } },
          { type: 'lineY', data: [35.3], style: { stroke: '#F97362', lineWidth: 2, strokeOpacity: 1, zIndex: 1 }, labels: [{ text: 'Average 35', position: 'right', textAlign: 'end', dy: -8, fillOpacity: 1 }] },
        ],
      }),
    ex('advanced', 'app-signups', 'Sign-ups around two launches', 'LineX rules mark launch days with labels, a dashed lineY shows the daily target.',
      ['lineX events', 'lineY target', 'rule labels', 'line dash', 'smooth line'], {
        type: 'view',
        title: { title: 'Daily sign-ups for a recipe app', subtitle: 'Sixty days around a web launch and a mobile launch' },
        data: signups(),
        scale: { y: { domain: [0, 320] } },
        axis: { x: { title: 'Day' }, y: { title: false } },
        children: [
          { type: 'line', encode: { x: 'day', y: 'signups' }, style: { stroke: P[0], lineWidth: 2 } },
          {
            type: 'lineX', data: [{ day: 18, label: 'Web launch' }, { day: 41, label: 'Mobile launch' }], encode: { x: 'day' },
            style: { stroke: P[2], lineWidth: 1.5, strokeOpacity: 0.9 },
            labels: [{ text: 'label', position: 'top-right', dx: 6, dy: 8, fill: '#F97362', fillOpacity: 1, fontSize: 11, fontWeight: 'bold' }],
          },
          {
            type: 'lineY', data: [200], style: { stroke: P[1], lineDash: [6, 4], lineWidth: 1.5 },
            labels: [{ text: 'Target 200 a day', position: 'left', textAlign: 'start', dy: -8, fill: '#14B8A6', fillOpacity: 1, fontSize: 11 }],
          },
        ],
      }),
    ex('showcase', 'reservoir-alerts', 'Reservoir level and alert stages', 'A gradient area with three coloured lineY alert levels, a lineX for the declared drought and labelled rules.',
      ['multiple lineY thresholds', 'lineX event', 'gradient area', 'palette', 'label placement'], {
        type: 'view',
        title: { title: 'Upper Fenwick reservoir, 2026', subtitle: 'Weekly level as a share of capacity, with the drought plan\'s alert stages' },
        data: Array.from({ length: 52 }, (_, w) => {
          const v = 0.63 + 0.28 * Math.cos((2 * Math.PI * (w - 5)) / 52) + 0.015 * Math.sin(w * 1.7);
          return { week: w + 1, level: round(v, 3) };
        }),
        scale: { y: { domain: [0, 1] }, x: { nice: false } },
        axis: { x: { title: 'Week' }, y: { title: false, labelFormatter: '.0%', gridLineDash: [2, 4] } },
        children: [
          { type: 'area', encode: { x: 'week', y: 'level', shape: 'smooth' }, style: { fill: 'l(270) 0:rgba(14,165,233,0.05) 1:rgba(14,165,233,0.45)' } },
          { type: 'line', encode: { x: 'week', y: 'level', shape: 'smooth' }, style: { stroke: P[5], lineWidth: 2.5 } },
          {
            type: 'lineY',
            data: [{ level: 0.7, stage: 'Stage 1: appeal to save water', c: 'a' }, { level: 0.55, stage: 'Stage 2: hosepipe ban', c: 'b' }, { level: 0.4, stage: 'Stage 3: drought order', c: 'c' }],
            encode: { y: 'level', color: 'c' },
            scale: { color: { domain: ['a', 'b', 'c'], range: [P[3], P[2], P[6]] } },
            legend: false,
            style: { lineDash: [5, 4], lineWidth: 1.5, strokeOpacity: 1 },
            labels: [{ text: 'stage', position: 'right', textAlign: 'end', dx: -4, dy: -8, fontSize: 11, fontWeight: 'bold', fillOpacity: 1, fill: "{a.c === 'a' ? '#D97706' : a.c === 'b' ? '#F97362' : '#F43F5E'}" }],
          },
          {
            type: 'lineX', data: [{ week: 26, t: 'Drought declared, week 26' }], encode: { x: 'week' }, style: { stroke: MID, lineWidth: 1 },
            labels: [{ text: 't', position: 'bottom', textAlign: 'center', dy: -14, fill: MID, fillOpacity: 1, fontSize: 11, fontWeight: 'bold' }],
          },
        ],
      }),
  ],
};

const text = {
  id: 'text', title: 'Text and annotations', symbol: 'textformat',
  summary: 'Text marks place words by data or by position, for labels, callouts and typographic charts.',
  examples: [
    ex('simple', 'spice-map', 'A map of spices', 'Spice names placed by heat and aroma with the text mark alone.',
      ['text mark', 'text encoding', 'x and y encoding'], {
        type: 'text',
        title: 'Spices by heat and aroma',
        data: [['Cumin', 2, 7], ['Paprika', 3, 4], ['Cayenne', 8, 3], ['Cinnamon', 1, 8], ['Black pepper', 5, 5], ['Sumac', 1, 3], ['Ginger', 4, 6], ['Chipotle', 7, 7]]
          .map(([spice, heat, aroma]) => ({ spice, heat, aroma })),
        encode: { x: 'heat', y: 'aroma', text: 'spice' },
        scale: { x: { domain: [0, 9] }, y: { domain: [2, 9] } },
        style: { fontSize: 13, textAlign: 'center', fill: MID },
      }),
    ex('advanced', 'bakery-queue', 'Queue at a Saturday bakery', 'A line with event points and text callouts placed by data, with connector-free offsets.',
      ['text annotations', 'point highlights', 'dx and dy offsets', 'layered view'], {
        type: 'view',
        title: { title: 'Queue at the village bakery', subtitle: 'People waiting, sampled every 15 minutes on a Saturday' },
        data: ['7:00', '7:15', '7:30', '7:45', '8:00', '8:15', '8:30', '8:45', '9:00', '9:15', '9:30', '9:45', '10:00', '10:15', '10:30', '10:45', '11:00', '11:15', '11:30']
          .map((time, i) => ({ time, people: [2, 4, 9, 14, 11, 7, 6, 8, 12, 18, 21, 15, 9, 6, 4, 5, 3, 2, 1][i] })),
        axis: { x: { title: false, labelAutoHide: true }, y: { title: false } },
        children: [
          { type: 'area', encode: { x: 'time', y: 'people', shape: 'smooth' }, style: { fill: P[3], fillOpacity: 0.15 } },
          { type: 'line', encode: { x: 'time', y: 'people', shape: 'smooth' }, style: { stroke: P[3], lineWidth: 2 } },
          {
            type: 'point',
            data: [{ time: '7:45', people: 14 }, { time: '9:30', people: 21 }, { time: '11:30', people: 1 }],
            encode: { x: 'time', y: 'people' }, style: { fill: P[2], r: 5, lineWidth: 0 },
          },
          {
            type: 'text',
            data: [
              { time: '7:45', people: 14, note: 'Commuters before the 8:05 train' },
              { time: '9:30', people: 21, note: 'Fresh croissants come out' },
              { time: '11:30', people: 1, note: 'Sold out' },
            ],
            encode: { x: 'time', y: 'people', text: 'note' },
            style: { dy: -14, fontSize: 11, textAlign: "{a.note === 'Sold out' ? 'end' : 'center'}", fill: '#F97362', fontWeight: 'bold' },
          },
        ],
      }),
    ex('showcase', 'garden-in-numbers', 'A community garden in numbers', 'A typographic summary card built only from positioned text marks in the shared palette.',
      ['text by position', 'percentage coordinates', 'typography', 'palette', 'no axes'], {
        type: 'view',
        title: { title: 'Hillcrest community garden, 2026 season', subtitle: 'What 64 volunteers grew, shared and learned' },
        axis: false,
        children: [
          ...[['1,240 kg', 'of vegetables harvested', '17%', P[1]], ['38', 'workshops for neighbours', '50%', P[0]], ['5,600', 'litres of rain collected', '83%', P[5]]].flatMap(([big, small, x, colour]) => [
            { type: 'text', style: { text: big, x, y: '38%', fontSize: 44, fontWeight: 'bold', fill: colour, textAlign: 'center', textBaseline: 'bottom' } },
            { type: 'text', style: { text: small, x, y: '38%', dy: 10, fontSize: 13, fill: MID, textAlign: 'center', textBaseline: 'top' } },
          ]),
          ...[['42%', 'went to the food bank', '17%', P[2]], ['9', 'new beehives', '50%', P[3]], ['120', 'school visits', '83%', P[4]]].flatMap(([big, small, x, colour]) => [
            { type: 'text', style: { text: big, x, y: '76%', fontSize: 34, fontWeight: 'bold', fill: colour, textAlign: 'center', textBaseline: 'bottom' } },
            { type: 'text', style: { text: small, x, y: '76%', dy: 8, fontSize: 12, fill: MID, textAlign: 'center', textBaseline: 'top' } },
          ]),
          { type: 'lineY', data: [0.42], scale: { y: { domain: [0, 1] } }, style: { stroke: MID, strokeOpacity: 0.35, lineDash: [2, 4] } },
        ],
      }, { size: [760, 360] }),
  ],
};

const hr = [['Ana', 72, 61], ['Ben', 68, 63], ['Chloé', 75, 66], ['Dev', 81, 70], ['Elif', 64, 58], ['Femi', 70, 64], ['Greta', 77, 65], ['Hugo', 66, 62]];
const link = {
  id: 'link', title: 'Link', symbol: 'line.diagonal',
  summary: 'Link marks draw segments between two points, for dumbbells, slopes and routes.',
  examples: [
    ex('simple', 'ferry-routes', 'Ferry routes between islands', 'Five segments from (x1, y1) to (x2, y2) with the link mark.',
      ['link mark', 'x and y pairs'], {
        type: 'link',
        title: 'Ferry routes between islands (km grid)',
        data: [[2, 3, 8, 7], [2, 3, 5, 9], [8, 7, 11, 4], [5, 9, 8, 7], [11, 4, 6, 1]].map(([x1, y1, x2, y2]) => ({ x1, y1, x2, y2 })),
        encode: { x: ['x1', 'x2'], y: ['y1', 'y2'] },
        scale: { x: { domain: [0, 12] }, y: { domain: [0, 10] } },
        axis: { x: { title: 'km east' }, y: { title: 'km north' } },
        style: { stroke: P[0], lineWidth: 2 },
      }),
    ex('advanced', 'resting-heart-rate', 'Resting heart rate before and after', 'A dumbbell chart: a link per person between two point marks, in a transposed view.',
      ['dumbbell chart', 'link and point layers', 'transpose coordinate', 'palette', 'legend'], {
        type: 'view',
        title: { title: 'Resting heart rate after a 12-week running plan', subtitle: 'Beats per minute, before and after' },
        data: hr.map(([name, before, after]) => ({ name, before, after })),
        coordinate: { transform: [{ type: 'transpose' }] },
        scale: { y: { domain: [55, 85] }, color: { domain: ['Before', 'After'], range: [P[2], P[1]] } },
        axis: { x: { title: false }, y: { title: 'bpm' } },
        legend: { color: { position: 'top', title: false } },
        children: [
          { type: 'link', encode: { x: 'name', y: ['before', 'after'] }, style: { stroke: MID, strokeOpacity: 0.5, lineWidth: 3 } },
          {
            type: 'point',
            data: hr.flatMap(([name, before, after]) => [{ name, when: 'Before', bpm: before }, { name, when: 'After', bpm: after }]),
            encode: { x: 'name', y: 'bpm', color: 'when', shape: 'point' },
            style: { r: 6, lineWidth: 0 },
          },
        ],
      }),
    ex('showcase', 'commute-slope', 'How the town commutes, then and now', 'A slope chart: links from 2016 to 2026 coloured by direction, with labelled end points.',
      ['slope chart', 'link mark', 'colour by direction', 'end labels', 'palette'], {
        type: 'view',
        title: { title: 'How Millbrook gets to work', subtitle: 'Share of commuters by main mode, 2016 and 2026' },
        data: [['Car', 58, 39], ['Bus', 15, 16], ['On foot', 11, 5], ['Train', 8, 8], ['Bicycle', 5, 12], ['Works from home', 3, 20]]
          .map(([mode, a, b]) => ({ mode, from: '2016', to: '2026', a, b, trend: b >= a ? 'Up' : 'Down' })),
        scale: { x: { domain: ['2016', '2026'], range: [0.18, 0.82] }, y: { domain: [0, 62] }, color: { domain: ['Up', 'Down'], range: [P[1], P[2]] } },
        axis: { x: { title: false, position: 'top', line: false, tick: false, labelFontSize: 14, labelFontWeight: 'bold' }, y: false },
        legend: false,
        children: [
          { type: 'link', encode: { x: ['from', 'to'], y: ['a', 'b'], color: 'trend' }, style: { lineWidth: 3, strokeOpacity: 0.85 } },
          { type: 'point', encode: { x: 'from', y: 'a', color: 'trend', shape: 'point' }, style: { r: 5, lineWidth: 0 } },
          { type: 'point', encode: { x: 'to', y: 'b', color: 'trend', shape: 'point' }, style: { r: 5, lineWidth: 0 } },
          {
            type: 'text', encode: { x: 'from', y: 'a', text: "{a.mode + '  ' + a.a + '%'}" },
            style: { textAlign: 'end', dx: -12, fontSize: 11, fill: MID },
          },
          {
            type: 'text', encode: { x: 'to', y: 'b', text: "{a.b + '%  ' + a.mode}" },
            style: { textAlign: 'start', dx: 12, fontSize: 11, fill: MID, fontWeight: 'bold' },
          },
        ],
      }, { size: [640, 580] }),
  ],
};

const field = (cols, rows, fn) => {
  const out = [];
  for (let i = 0; i < cols; i++) for (let j = 0; j < rows; j++) out.push(fn(i, j));
  return out;
};
const vector = {
  id: 'vector', title: 'Vector field', symbol: 'arrow.up.right',
  summary: 'Vector marks draw arrows with a direction and a length, for wind and flow fields.',
  examples: [
    ex('simple', 'breeze-grid', 'A breeze over a field', 'Twelve arrows: position, rotation and length from the data.',
      ['vector mark', 'rotate encoding', 'size encoding'], {
        type: 'vector',
        title: 'Breeze over a meadow',
        data: field(4, 3, (i, j) => ({ x: i, y: j, angle: 30 + i * 10 - j * 15, speed: 14 + i * 3 + j * 2 })),
        encode: { x: 'x', y: 'y', rotate: 'angle', size: 'speed' },
        scale: { x: { domain: [-0.5, 3.5] }, y: { domain: [-0.5, 2.5] }, size: { range: [16, 36] } },
        legend: false,
        style: { stroke: P[0], lineWidth: 2 },
      }),
    ex('advanced', 'valley-wind', 'Afternoon wind in a valley', 'A wind field coloured and sized by speed with a sequential range and continuous legend.',
      ['vector field', 'colour by speed', 'sequential range', 'continuous legend', 'hidden grid'], {
        type: 'vector',
        title: { title: 'Afternoon wind in a river valley', subtitle: 'Modelled 10 m wind; arrows point downwind, colour shows speed in m/s' },
        data: field(12, 8, (i, j) => {
          const u = 3 + 1.5 * Math.cos(j / 2.5) + 0.6 * Math.sin(i / 3);
          const v = 1.2 * Math.sin((i - 5) / 3) - 0.8 * Math.cos(j / 2);
          return { x: i, y: j, angle: round((Math.atan2(v, u) * 180) / Math.PI, 1), speed: round(Math.hypot(u, v), 2) };
        }),
        encode: { x: 'x', y: 'y', rotate: 'angle', size: 'speed', color: 'speed' },
        scale: { x: { domain: [-0.5, 11.5] }, y: { domain: [-0.5, 7.5] }, size: { range: [10, 30] }, color: { type: 'linear', range: [P[5], P[0], P[6]] } },
        axis: { x: { title: 'km east', grid: false }, y: { title: 'km north', grid: false } },
        legend: { color: { position: 'right', length: 200, title: false }, size: false },
        style: { lineWidth: 2 },
      }),
    ex('showcase', 'island-currents', 'Currents around an island', 'A swirling current field drawn around an island polygon, in the shared palette.',
      ['vector field', 'polygon layer', 'colour by speed', 'palette', 'text label', 'square aspect'], {
        type: 'view',
        title: { title: 'Surface currents around Gull Island', subtitle: 'An eddy forms in the island\'s lee; arrow colour and length show speed' },
        scale: { x: { domain: [-6.8, 7.4] }, y: { domain: [-5, 5.4] } },
        axis: false,
        children: [
          {
            type: 'vector',
            data: field(14, 10, (i, j) => {
              const x = i - 6.5 + 0.5, y = j - 4.5 + 0.5;
              const r2 = x * x + y * y;
              let u = 1 - (2.2 * 2.2 * (x * x - y * y)) / (r2 * r2);
              let v = -(2 * 2.2 * 2.2 * x * y) / (r2 * r2);
              if (x > 1.5) { const e = Math.exp(-((x - 3.5) ** 2 + y * y) / 3); u -= 0.9 * e * (y / 1.5); v += 0.9 * e * ((x - 3.5) / 1.5); }
              return { x, y, angle: round((Math.atan2(v, u) * 180) / Math.PI, 1), speed: round(Math.min(2.4, Math.hypot(u, v)), 2), r2 };
            }).filter((d) => d.r2 > 4).map(({ r2, ...d }) => d),
            encode: { x: 'x', y: 'y', rotate: 'angle', size: 'speed', color: 'speed' },
            scale: { size: { range: [6, 30] }, color: { type: 'linear', domain: [0.4, 1.8], range: [P[5], P[0], P[4], P[2]] } },
            legend: { color: { position: 'bottom', length: 240, title: false, labelFormatter: '.1f' }, size: false },
            style: { lineWidth: 2 },
          },
          {
            type: 'polygon',
            data: [{ x: [-1.6, -0.6, 0.8, 1.7, 1.4, 0.2, -1.2, -1.9], y: [0.2, 1.6, 1.7, 0.6, -1.1, -1.7, -1.4, -0.5] }],
            encode: { x: 'x', y: 'y' },
            style: { fill: P[3], fillOpacity: 0.85, stroke: '#D97706', lineWidth: 1.5 },
          },
          {
            type: 'text', data: [{ x: 0, y: 0, t: 'Gull Island' }], encode: { x: 'x', y: 'y', text: 't' },
            style: { fill: '#ffffff', fontSize: 12, fontWeight: 'bold', textAlign: 'center' },
          },
        ],
      }, { size: [760, 560] }),
  ],
};

const hexes = (radius) => {
  const out = [];
  for (let q = -radius; q <= radius; q++) {
    for (let r = Math.max(-radius, -q - radius); r <= Math.min(radius, -q + radius); r++) {
      const cx = Math.sqrt(3) * (q + r / 2), cy = 1.5 * r;
      const xs = [], ys = [];
      for (let k = 0; k < 6; k++) { const a = (Math.PI / 180) * (60 * k - 30); xs.push(round(cx + 0.96 * Math.cos(a), 3)); ys.push(round(cy + 0.96 * Math.sin(a), 3)); }
      out.push({ q, r, cx: round(cx, 3), cy: round(cy, 3), x: xs, y: ys });
    }
  }
  return out;
};
const polygon = {
  id: 'polygon', title: 'Polygon', symbol: 'pentagon',
  summary: 'Polygon marks fill shapes from lists of x and y values, for plans, tiles and regions.',
  examples: [
    ex('simple', 'allotment-plots', 'Allotment plots', 'Three plots drawn from vertex lists and coloured by crop.',
      ['polygon mark', 'vertex arrays', 'colour by category'], {
        type: 'polygon',
        title: 'Allotment plots (metres)',
        data: [
          { crop: 'Potatoes', x: [0, 6, 6, 0], y: [0, 0, 4, 4] },
          { crop: 'Beans', x: [6, 10, 10, 6], y: [0, 0, 6, 4] },
          { crop: 'Herbs', x: [0, 6, 10, 0], y: [4, 4, 6, 7] },
        ],
        encode: { x: 'x', y: 'y', color: 'crop' },
      }),
    ex('advanced', 'library-floor', 'Floor plan of a library', 'Rooms as polygons with room-type colours, inside labels and hidden axes.',
      ['floor plan', 'polygon labels', 'palette', 'hidden axes', 'equal units'], {
        type: 'polygon',
        title: { title: 'Ground floor of the town library', subtitle: 'Rooms coloured by use' },
        data: [
          ['Lending hall', 'Books', [0, 14, 14, 0], [0, 0, 8, 8]],
          ['Children\'s corner', 'Families', [14, 22, 22, 14], [0, 0, 6, 6]],
          ['Café', 'Social', [14, 22, 22, 14], [6, 6, 10, 10]],
          ['Study room', 'Quiet', [0, 7, 7, 0], [8, 8, 14, 14]],
          ['Archive', 'Staff', [7, 11, 11, 7], [8, 8, 14, 14]],
          ['Maker space', 'Social', [11, 14, 14, 22, 22, 11], [8, 8, 10, 10, 14, 14]],
        ].map(([room, use, x, y]) => ({ room, use, x, y })),
        encode: { x: 'x', y: 'y', color: 'use' },
        scale: { x: { domain: [0, 22] }, y: { domain: [0, 14] }, color: { range: [P[0], P[3], P[2], P[1], MID] } },
        axis: false,
        legend: { color: { position: 'bottom', title: false } },
        style: { fillOpacity: 0.85, stroke: '#ffffff', lineWidth: 3 },
        labels: [{ text: 'room', position: 'inside', fill: '#ffffff', fontSize: 12, fontWeight: 'bold' }],
      }, { size: [760, 520] }),
    ex('showcase', 'hex-districts', 'Air quality by district', 'A hexagonal tile map: nineteen districts coloured by a sequential palette with district labels.',
      ['hex tile map', 'computed vertices', 'sequential palette', 'inside labels', 'continuous legend'], {
        type: 'polygon',
        title: { title: 'Air quality across Harrowgate\'s districts', subtitle: 'Average fine-particle level in µg/m³, one hexagon per district' },
        data: (() => {
          const names = ['Ash', 'Brook', 'Cliff', 'Dale', 'Elm', 'Ford', 'Glen', 'Hay', 'Isle', 'Jet', 'Kiln', 'Lea', 'Mill', 'Nook', 'Oak', 'Pier', 'Quay', 'Rye', 'Slade'];
          return hexes(2).map((h, i) => {
            const pm = round(6 + 14 * Math.exp(-((h.cx - 0.8) ** 2 + (h.cy + 0.6) ** 2) / 5) + (i % 3), 1);
            return { district: names[i], pm, x: h.x, y: h.y };
          });
        })(),
        encode: { x: 'x', y: 'y', color: 'pm' },
        scale: { x: { domain: [-5, 5] }, y: { domain: [-3.9, 3.9] }, color: { type: 'linear', range: [P[1], P[3], P[6]] } },
        axis: false,
        legend: { color: { position: 'right', length: 220, title: false } },
        style: { fillOpacity: 0.92, lineWidth: 0 },
        labels: [
          { text: 'district', position: 'inside', fill: '#ffffff', fontSize: 12, fontWeight: 'bold', dy: -7 },
          { text: 'pm', position: 'inside', fill: '#ffffff', fontSize: 11, dy: 8 },
        ],
      }, { size: [640, 560] }),
  ],
};

const treemapData = {
  name: 'Budget',
  children: [
    { name: 'Housing', children: [{ name: 'Rent', value: 1150 }, { name: 'Energy', value: 140 }, { name: 'Phone & web', value: 75 }] },
    { name: 'Food', children: [{ name: 'Groceries', value: 420 }, { name: 'Eating out', value: 225 }] },
    { name: 'Transport', children: [{ name: 'Rail pass', value: 160 }, { name: 'Car share', value: 85 }] },
    { name: 'Leisure', children: [{ name: 'Climbing', value: 75 }, { name: 'Concerts', value: 80 }, { name: 'Books', value: 60 }] },
    { name: 'Savings', children: [{ name: 'Pension', value: 300 }, { name: 'Rainy day', value: 200 }] },
  ],
};
const treemap = {
  id: 'treemap', title: 'Treemap', symbol: 'square.grid.2x2.fill',
  summary: 'Treemap marks split a rectangle into nested tiles sized by value.',
  examples: [
    ex('simple', 'garden-beds', 'Garden beds by area', 'Six tiles sized by value from a one-level hierarchy.',
      ['treemap mark', 'hierarchical data', 'value encoding'], {
        type: 'treemap',
        title: 'Garden beds by area (m²)',
        data: { value: { name: 'Garden', children: [['Vegetables', 24], ['Flowers', 12], ['Herbs', 6], ['Berries', 9], ['Lawn', 30], ['Pond', 5]].map(([name, value]) => ({ name, value })) } },
        encode: { value: 'value' },
        style: { labelText: '{a.data.name}' },
      }),
    ex('advanced', 'household-budget', 'A household budget', 'Two levels with squarified tiles, padding, coloured parents and labels.',
      ['two-level hierarchy', 'squarify layout', 'padding', 'colour by parent', 'legend'], {
        type: 'treemap',
        title: { title: 'Where a monthly budget goes', subtitle: 'Euros, grouped by category' },
        data: { value: treemapData },
        layout: { tile: 'treemapSquarify', paddingInner: 3 },
        encode: { value: 'value' },
        scale: { color: { range: P } },
        legend: { color: { position: 'bottom', title: false } },
        style: { labelText: "{a.data.name}", labelFill: '#ffffff', labelFontSize: 11, labelDx: 4, labelDy: 4, fillOpacity: 0.9 },
      }),
    ex('showcase', 'open-source-code', 'Lines of code in an open-source project', 'Rounded tiles in the shared palette with name and size labels, generous padding and no legend.',
      ['treemap', 'rounded tiles', 'palette', 'expression labels', 'binary tiling', 'paddingOuter'], {
        type: 'treemap',
        title: { title: 'Inside the Lattice project', subtitle: 'Thousand lines of code per module, grouped by layer' },
        data: {
          value: {
            name: 'Lattice',
            children: [
              { name: 'Core', children: [['Parser', 42], ['Scheduler', 31], ['Storage', 38], ['Cache', 14]].map(([name, value]) => ({ name, value })) },
              { name: 'Interface', children: [['Widgets', 36], ['Layout', 22], ['Themes', 13]].map(([name, value]) => ({ name, value })) },
              { name: 'Network', children: [['HTTP client', 19], ['Sync', 24], ['Auth', 11]].map(([name, value]) => ({ name, value })) },
              { name: 'Tooling', children: [['CLI', 16], ['Test kit', 21], ['Docs', 10]].map(([name, value]) => ({ name, value })) },
            ],
          },
        },
        layout: { tile: 'treemapBinary', paddingInner: 4, paddingOuter: 4 },
        encode: { value: 'value' },
        scale: { color: { range: [P[0], P[1], P[2], P[4]] } },
        legend: false,
        style: {
          labelText: "{a.data.name + ' ' + a.value + 'k'}",
          labelFill: '#ffffff', labelFontSize: 12, labelFontWeight: 'bold', labelDx: 6, labelDy: 6,
          radius: 6, fillOpacity: 0.92,
        },
      }),
  ],
};

const pack = {
  id: 'pack', title: 'Circle packing', symbol: 'circle.hexagongrid.fill',
  summary: 'Pack marks nest circles sized by value inside their parents.',
  examples: [
    ex('simple', 'fruit-bowl', 'A fruit stall\'s stock', 'Six circles sized by value inside one parent.',
      ['pack mark', 'hierarchical data', 'value encoding'], {
        type: 'pack',
        title: 'Fruit in stock (kg)',
        data: { value: { name: 'Stall', children: [['Apples', 40], ['Pears', 22], ['Plums', 15], ['Cherries', 8], ['Grapes', 18], ['Figs', 6]].map(([name, value]) => ({ name, value })) } },
        encode: { value: 'value', color: 'depth' },
        scale: { color: { domain: [0, 1], range: ['rgba(13,148,136,0.12)', '#0D9488'] } },
        legend: false,
        style: { labelText: "{a.depth === 1 ? a.data.name : ''}", labelFill: '#ffffff' },
      }),
    ex('advanced', 'orchestra-sections', 'Musicians in a youth orchestra', 'Two levels: sections and instruments, with labels on the leaves and colour by depth.',
      ['two-level packing', 'colour by depth', 'expression labels', 'padding', 'label wrapping'], {
        type: 'pack',
        title: { title: 'Who plays in the Riverside Youth Orchestra', subtitle: 'Players per instrument, grouped by section' },
        data: {
          value: {
            name: 'Orchestra',
            children: [
              { name: 'Strings', children: [['Violin', 24], ['Viola', 8], ['Cello', 8], ['Double bass', 4], ['Harp', 1]].map(([name, value]) => ({ name, value })) },
              { name: 'Woodwind', children: [['Flute', 4], ['Oboe', 3], ['Clarinet', 4], ['Bassoon', 2]].map(([name, value]) => ({ name, value })) },
              { name: 'Brass', children: [['Horn', 4], ['Trumpet', 3], ['Trombone', 3], ['Tuba', 1]].map(([name, value]) => ({ name, value })) },
              { name: 'Percussion', children: [['Timpani', 1], ['Drums', 2], ['Mallets', 2]].map(([name, value]) => ({ name, value })) },
            ],
          },
        },
        layout: { padding: 5 },
        encode: { value: 'value', color: 'depth' },
        scale: { color: { domain: [0, 1, 2], range: ['rgba(79,70,229,0.08)', 'rgba(79,70,229,0.25)', P[0]] } },
        legend: false,
        paddingBottom: 24,
        style: { labelText: "{a.depth === 2 ? a.data.name : ''}", labelFill: '#ffffff', labelFontSize: 10, labelWordWrap: true, labelMaxLines: 2, stroke: P[0], lineWidth: 1, strokeOpacity: 0.4 },
      }, { size: [640, 600] }),
    ex('showcase', 'city-trees', 'Street trees of a city', 'Tree families as translucent circles holding their species, in the shared palette with a family legend.',
      ['two-level packing', 'colour by family', 'palette', 'expression opacity', 'label wrapping', 'legend'], {
        type: 'pack',
        title: { title: 'The street trees of Eastbrook', subtitle: 'Trees per species, grouped by family; circle area shows the number of trees' },
        data: {
          value: {
            name: 'Eastbrook',
            children: [
              ['Maples', [['Field maple', 180], ['Norway maple', 210], ['Sycamore', 95]]],
              ['Limes', [['Small-leaved lime', 260], ['Silver lime', 140]]],
              ['Oaks', [['English oak', 270], ['Red oak', 110], ['Turkey oak', 45]]],
              ['Birches', [['Silver birch', 310], ['Downy birch', 70]]],
              ['Willows', [['White willow', 140], ['Crack willow', 60]]],
              ['Others', [['Hornbeam', 240], ['Callery pear', 180], ['Common alder', 170], ['Rowan', 85]]],
            ].map(([family, species]) => ({ name: family, family, children: species.map(([name, value]) => ({ name, family, value })) })),
          },
        },
        layout: { padding: 6 },
        encode: { value: 'value', color: "{a.depth === 0 ? 'Others' : a.data.family}" },
        scale: {
          color: {
            domain: ['Maples', 'Limes', 'Oaks', 'Birches', 'Willows', 'Others'],
            range: [P[2], P[1], P[3], P[0], P[5], P[4]],
          },
        },
        legend: { color: { position: 'right', title: false, itemMarker: 'circle' } },
        paddingBottom: 24,
        style: {
          labelText: "{a.depth === 2 ? a.data.name : ''}",
          labelFill: '#ffffff', labelFontSize: 10, labelWordWrap: true, labelMaxLines: 2,
          fillOpacity: '{a.depth === 0 ? 0.05 : a.depth === 1 ? 0.22 : 0.95}', lineWidth: 0,
        },
      }, { size: [720, 620] }),
  ],
};

export default [boxplot, density, range, refLines, text, link, vector, polygon, treemap, pack];
