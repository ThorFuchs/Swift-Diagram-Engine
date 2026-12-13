import { P, PD, rng, normal, round, months, ex } from './util.mjs';

const bar = {
  id: 'bar', title: 'Bar and column', symbol: 'chart.bar.fill',
  summary: 'Interval marks that compare one value across categories.',
  examples: [
    ex('simple', 'library-loans', 'Library loans by genre', 'Five columns from one interval mark in the default theme.',
      ['interval mark', 'x and y encoding'], {
        type: 'interval',
        title: 'Library loans by genre',
        data: [
          { genre: 'Mystery', loans: 412 },
          { genre: 'Fantasy', loans: 356 },
          { genre: 'Biography', loans: 198 },
          { genre: 'Cooking', loans: 264 },
          { genre: 'Travel', loans: 147 },
        ],
        encode: { x: 'genre', y: 'loans' },
      }),
    ex('advanced', 'bike-share-stations', 'Busiest bike-share stations', 'Horizontal bars sorted by value, with value labels, formatted axes and titles.',
      ['transpose coordinate', 'sortX transform', 'value labels', 'axis formatter'], {
        type: 'interval',
        title: { title: 'Busiest bike-share stations', subtitle: 'Trips started in September' },
        data: [
          { station: 'Harbour Gate', trips: 8240 },
          { station: 'Old Mill Square', trips: 6915 },
          { station: 'University East', trips: 7480 },
          { station: 'Riverside Park', trips: 5320 },
          { station: 'Central Market', trips: 9105 },
          { station: 'Lantern Street', trips: 3870 },
          { station: 'North Ferry', trips: 4410 },
          { station: 'Clock Tower', trips: 6050 },
        ],
        encode: { x: 'station', y: 'trips', color: 'station' },
        transform: [{ type: 'sortX', by: 'y', reverse: true }],
        coordinate: { transform: [{ type: 'transpose' }] },
        scale: { color: { range: [P[0]] }, y: { domain: [0, 10000] } },
        axis: { x: { title: false }, y: { title: 'Trips', labelFormatter: '~s' } },
        legend: false,
        labels: [{ text: 'trips', formatter: ',', position: 'right', textAlign: 'start', dx: 6, fontSize: 11 }],
        style: { radiusTopLeft: 4, radiusTopRight: 4 },
      }),
    ex('showcase', 'roastery-orders', 'Roastery orders by weekday', 'Rounded gradient columns with a highlighted peak day, labels and a dashed average line.',
      ['linear gradient fill', 'rounded corners', 'conditional colour', 'lineY average', 'palette'], {
        type: 'view',
        title: { title: 'Orders at a small coffee roastery', subtitle: 'Average bags ordered per weekday, spring season' },
        data: [
          { day: 'Mon', bags: 38, peak: 'regular' },
          { day: 'Tue', bags: 44, peak: 'regular' },
          { day: 'Wed', bags: 51, peak: 'regular' },
          { day: 'Thu', bags: 47, peak: 'regular' },
          { day: 'Fri', bags: 72, peak: 'busiest' },
          { day: 'Sat', bags: 63, peak: 'regular' },
          { day: 'Sun', bags: 29, peak: 'regular' },
        ],
        scale: { y: { domain: [0, 80] } },
        axis: { x: { title: false, line: false, tick: false }, y: { title: false, grid: true, gridLineDash: [3, 4] } },
        children: [
          {
            type: 'interval',
            encode: { x: 'day', y: 'bags' },
            style: { radius: 10, maxWidth: 56, fill: "{a.peak === 'busiest' ? 'l(90) 0:#FDA4AF 1:#F97362' : 'l(90) 0:#818CF8 1:#4F46E5'}" },
            labels: [{ text: 'bags', position: 'top', textBaseline: 'bottom', dy: -4, fontSize: 12, fontWeight: 'bold' }],
          },
          {
            type: 'lineY',
            data: [49.1],
            style: { stroke: P[1], lineWidth: 1.5, lineDash: [6, 4] },
            labels: [{ text: 'Average 49', position: 'right', textAlign: 'end', dy: -8, fill: P[1], fontSize: 11 }],
          },
        ],
      }),
  ],
};

const stackedData = () => {
  const seasons = ['Spring', 'Summer', 'Autumn', 'Winter'];
  const v = { Solar: [42, 68, 31, 12], Wind: [55, 38, 61, 74], Hydro: [30, 22, 28, 35] };
  return seasons.flatMap((season, i) => Object.keys(v).map((source) => ({ season, source, gwh: v[source][i] })));
};
const likert = () => {
  const qs = ['Releases feel predictable', 'Reviews are fast enough', 'Rollbacks are easy', 'Docs match the process', 'On-call load is fair', 'I would recommend it'];
  const levels = ['Strongly disagree', 'Disagree', 'Neutral', 'Agree', 'Strongly agree'];
  const shares = [
    [4, 9, 17, 46, 24], [10, 21, 25, 32, 12], [3, 7, 14, 41, 35], [14, 26, 22, 28, 10], [8, 18, 30, 30, 14], [5, 8, 15, 44, 28],
  ];
  return qs.flatMap((q, i) => levels.map((level, j) => ({ question: q, level, share: shares[i][j] })));
};

const stacked = {
  id: 'stacked', title: 'Stacked bars', symbol: 'chart.bar.xaxis',
  summary: 'Intervals stacked with stackY to show parts of each total.',
  examples: [
    ex('simple', 'energy-mix', 'Energy mix by season', 'Three sources stacked in each season with stackY.',
      ['stackY transform', 'colour by series'], {
        type: 'interval',
        title: 'Energy mix by season (GWh)',
        data: stackedData(),
        encode: { x: 'season', y: 'gwh', color: 'source' },
        transform: [{ type: 'stackY' }],
      }),
    ex('advanced', 'release-survey', 'Release process survey', 'Horizontal bars normalized to 100%, with percentage labels inside each segment and a legend on top.',
      ['normalizeY', 'transpose coordinate', 'inside labels', 'ordinal colour range', 'legend position'], {
        type: 'interval',
        title: { title: 'How engineers rate the new release process', subtitle: 'Share of 214 answers per statement' },
        data: likert(),
        encode: { x: 'question', y: 'share', color: 'level' },
        transform: [{ type: 'stackY' }, { type: 'normalizeY' }],
        coordinate: { transform: [{ type: 'transpose' }] },
        scale: {
          x: { padding: 0.35 },
          color: { domain: ['Strongly disagree', 'Disagree', 'Neutral', 'Agree', 'Strongly agree'], range: ['#E11D48', '#F97362', '#94A3B8', '#2DD4BF', '#0D9488'] },
        },
        axis: { x: { title: false }, y: { title: false, labelFormatter: '.0%' } },
        legend: { color: { position: 'top', title: false } },
        labels: [{ text: "{a.share + '%'}", position: 'inside', fill: '#ffffff', fontSize: 10, transform: [{ type: 'overflowHide' }] }],
      }, { size: [760, 440] }),
    ex('showcase', 'commute-diverging', 'How the city gets to work', 'A diverging stacked bar: car and taxi trips extend left, active and public modes right, with a centre rule.',
      ['diverging stack', 'negative values', 'lineX zero rule', 'palette', 'rounded corners', 'axis formatter'], {
        type: 'view',
        title: { title: 'How each district gets to work', subtitle: 'Share of weekday trips; private motor modes to the left, everything else to the right' },
        data: (() => {
          const districts = ['Harbour', 'Old Town', 'Hillside', 'Riverside', 'Airport Rd', 'University'];
          const m = {
            Car: [-28, -14, -36, -24, -48, -12], Taxi: [-6, -8, -4, -5, -9, -3],
            Transit: [31, 34, 26, 30, 22, 28], Cycling: [18, 22, 14, 21, 9, 30], Walking: [17, 22, 20, 20, 12, 27],
          };
          return districts.flatMap((d, i) => Object.keys(m).map((mode) => ({ district: d, mode, share: m[mode][i] })));
        })(),
        coordinate: { transform: [{ type: 'transpose' }] },
        scale: {
          x: { padding: 0.3 },
          y: { domain: [-60, 90] },
          color: { domain: ['Car', 'Taxi', 'Transit', 'Cycling', 'Walking'], range: [P[2], P[3], P[0], P[1], P[5]] },
        },
        axis: { x: { title: false, line: false, tick: false }, y: { title: false, label: false, tick: false, grid: true, gridLineDash: [2, 4] } },
        legend: { color: { position: 'top', title: false } },
        children: [
          {
            type: 'interval',
            encode: { x: 'district', y: 'share', color: 'mode' },
            transform: [{ type: 'stackY' }],
            style: { radius: 3, inset: 1 },
            labels: [{ text: '{a.share < 0 ? 0 - a.share : a.share}', position: 'inside', fill: '#ffffff', fontSize: 10, transform: [{ type: 'overflowHide' }] }],
          },
          { type: 'lineY', data: [0], style: { stroke: '#64748B', lineWidth: 1.5 } },
        ],
      }, { size: [760, 460] }),
  ],
};

const grouped = {
  id: 'grouped', title: 'Grouped bars', symbol: 'chart.bar.doc.horizontal',
  summary: 'Intervals placed side by side with dodgeX to compare series within each category.',
  examples: [
    ex('simple', 'cinema-tickets', 'Cinema tickets by year', 'Two years side by side in four cinemas with dodgeX.',
      ['dodgeX transform', 'colour by series'], {
        type: 'interval',
        title: 'Tickets sold (thousands)',
        data: [
          { cinema: 'Lumière', year: '2025', tickets: 84 }, { cinema: 'Lumière', year: '2026', tickets: 97 },
          { cinema: 'Starlight', year: '2025', tickets: 61 }, { cinema: 'Starlight', year: '2026', tickets: 58 },
          { cinema: 'Odeon Park', year: '2025', tickets: 72 }, { cinema: 'Odeon Park', year: '2026', tickets: 88 },
          { cinema: 'The Reel', year: '2025', tickets: 39 }, { cinema: 'The Reel', year: '2026', tickets: 47 },
        ],
        encode: { x: 'cinema', y: 'tickets', color: 'year' },
        transform: [{ type: 'dodgeX' }],
      }),
    ex('advanced', 'commute-times', 'Median commute by city and mode', 'Four series per city with dodgeX, value labels, padding and a legend on top.',
      ['dodgeX transform', 'value labels', 'scale padding', 'axis titles', 'legend position'], {
        type: 'interval',
        title: { title: 'Median commute time', subtitle: 'Minutes, door to door, five fictional cities' },
        data: (() => {
          const cities = ['Avalon', 'Brightwater', 'Coldharbour', 'Dunmore', 'Eastvale'];
          const v = { Car: [24, 31, 19, 27, 22], Bus: [38, 42, 29, 35, 33], Train: [29, 27, 0, 31, 26], Bike: [21, 25, 17, 23, 19] };
          return cities.flatMap((c, i) => Object.keys(v).filter((m) => v[m][i] > 0).map((mode) => ({ city: c, mode, minutes: v[mode][i] })));
        })(),
        encode: { x: 'city', y: 'minutes', color: 'mode' },
        transform: [{ type: 'dodgeX', padding: 0.08 }],
        scale: { x: { padding: 0.22 }, color: { range: [P[0], P[1], P[3], P[2]] } },
        axis: { x: { title: false }, y: { title: 'Minutes' } },
        legend: { color: { position: 'top', title: false } },
        labels: [{ text: 'minutes', position: 'top', textBaseline: 'bottom', dy: -3, fontSize: 9 }],
      }),
    ex('showcase', 'orchard-harvest', 'Orchard harvest in the academy theme', 'Grouped bars in G2\'s academy theme with rounded tops, a custom palette and an annotated record.',
      ['academy theme', 'dodgeX transform', 'rounded corners', 'text annotation', 'palette'], {
        type: 'view',
        theme: { type: 'academy' },
        title: { title: 'Harvest at Three Brooks Orchard', subtitle: 'Tonnes picked per variety, last three seasons' },
        data: (() => {
          const v = { 'Golden Pippin': [41, 46, 52], 'Red Bramble': [33, 29, 38], 'Winter Pearl': [22, 27, 25], 'Honey Russet': [17, 21, 30], 'Blue Moor Plum': [26, 24, 28] };
          return Object.keys(v).flatMap((variety) => ['2024', '2025', '2026'].map((season, i) => ({ variety, season, tonnes: v[variety][i] })));
        })(),
        scale: { y: { domain: [0, 60] } },
        axis: { x: { title: false }, y: { title: 'Tonnes' } },
        legend: { color: { position: 'top', title: false } },
        children: [
          {
            type: 'interval',
            encode: { x: 'variety', y: 'tonnes', color: 'season' },
            transform: [{ type: 'dodgeX', padding: 0.1 }],
            scale: { x: { padding: 0.25 }, color: { range: ['#C4B5FD', P[4], P[0]] } },
            style: { radiusTopLeft: 6, radiusTopRight: 6 },
          },
          {
            type: 'text',
            data: [{ variety: 'Golden Pippin', tonnes: 52, note: 'Record: 52 t' }],
            encode: { x: 'variety', y: 'tonnes', text: 'note' },
            style: { dy: -12, dx: 18, fontSize: 11, fontWeight: 'bold', textAlign: 'center', fill: '#8B5CF6' },
          },
        ],
      }),
  ],
};

const line = {
  id: 'line', title: 'Line', symbol: 'chart.xyaxis.line',
  summary: 'Line marks that connect values in order, for trends over time.',
  examples: [
    ex('simple', 'sourdough-rise', 'Sourdough starter rise', 'One line over twelve hours in the default theme.',
      ['line mark', 'numeric x axis'], {
        type: 'line',
        title: 'Sourdough starter height (cm)',
        data: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12].map((h, i) => ({ hour: h, height: [3, 3.1, 3.4, 3.9, 4.6, 5.5, 6.4, 7.1, 7.5, 7.6, 7.4, 7.0, 6.6][i] })),
        encode: { x: 'hour', y: 'height' },
        axis: { x: { title: 'Hours after feeding' } },
      }),
    ex('advanced', 'project-contributors', 'Active contributors per project', 'Three smooth series with points, an end-of-line label for each series and axis titles.',
      ['multiple series', 'smooth shape', 'point layer', 'end-of-line labels', 'legend'], {
        type: 'view',
        title: { title: 'Monthly active contributors', subtitle: 'Three open-source projects, 2026' },
        data: (() => {
          const s = { Lattice: [42, 45, 51, 49, 58, 63, 61, 70, 76, 81, 79, 88], Quill: [65, 62, 60, 64, 61, 57, 55, 58, 54, 52, 50, 49], Harbor: [12, 15, 19, 26, 31, 38, 47, 52, 60, 64, 71, 77] };
          return Object.keys(s).flatMap((project) => months.map((month, i) => ({ month, project, people: s[project][i] })));
        })(),
        encode: { x: 'month', y: 'people', color: 'project' },
        scale: { color: { range: [P[0], P[2], P[1]] } },
        axis: { x: { title: false }, y: { title: 'Contributors' } },
        legend: { color: { position: 'top', title: false } },
        children: [
          {
            type: 'line', encode: { shape: 'smooth' }, style: { lineWidth: 2 },
            labels: [{ text: 'project', selector: 'last', position: 'right', textAlign: 'start', dx: 8, fontSize: 11, fontWeight: 'bold' }],
          },
          { type: 'point', encode: { shape: 'point' }, style: { r: 3 } },
        ],
      }),
    ex('showcase', 'river-temperature', 'River temperature at night', 'G2\'s classicDark theme on a painted background: a glowing gradient area, a threshold line and an annotated peak.',
      ['classicDark theme', 'view background', 'gradient area', 'lineY threshold', 'text annotation'], {
        type: 'view',
        theme: { type: 'classicDark', view: { viewFill: '#0F172A' } },
        title: { title: 'Night-time river temperature', subtitle: 'Hourly readings at the weir, a warm August night, °C' },
        data: [20, 21, 22, 23, 0, 1, 2, 3, 4, 5, 6].map((h, i) => ({ time: `${String(h).padStart(2, '0')}:00`, temp: [19.8, 19.6, 19.5, 19.3, 19.4, 19.9, 20.6, 21.3, 21.1, 20.4, 19.7][i] })),
        scale: { y: { domain: [18.5, 22] } },
        axis: { x: { title: false }, y: { title: false, labelFormatter: '.1f', gridLineDash: [2, 4] } },
        children: [
          { type: 'area', encode: { x: 'time', y: 'temp', shape: 'smooth' }, style: { fill: 'l(270) 0:rgba(129,140,248,0) 1:rgba(129,140,248,0.35)' } },
          { type: 'line', encode: { x: 'time', y: 'temp', shape: 'smooth' }, style: { stroke: '#818CF8', lineWidth: 2.5 } },
          {
            type: 'lineY', data: [21], style: { stroke: '#FB7185', lineDash: [5, 4] },
            labels: [{ text: 'Trout stress threshold 21 °C', position: 'left', textAlign: 'start', dy: -8, fill: '#FB7185', fontSize: 11 }],
          },
          {
            type: 'point', data: [{ time: '03:00', temp: 21.3 }], encode: { x: 'time', y: 'temp' },
            style: { r: 5, fill: '#FCD34D', stroke: '#0F172A', lineWidth: 2 },
          },
          {
            type: 'text', data: [{ time: '03:00', temp: 21.3, note: 'Peak 21.3 °C: warm inflow from the mill race' }], encode: { x: 'time', y: 'temp', text: 'note' },
            style: { dy: -16, textAlign: 'center', fill: '#FCD34D', fontSize: 11 },
          },
        ],
      }),
  ],
};

const area = {
  id: 'area', title: 'Area', symbol: 'chart.line.uptrend.xyaxis',
  summary: 'Area marks fill the space under a line; stack them to show composition over time.',
  examples: [
    ex('simple', 'solar-day', 'Solar output across a day', 'One area from sunrise to sunset in the default theme.',
      ['area mark', 'axis titles off'], {
        type: 'area',
        title: 'Rooftop solar output (kW)',
        data: [6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20].map((h, i) => ({ hour: `${h}:00`, kw: [0, 0.4, 1.3, 2.4, 3.3, 4.0, 4.4, 4.5, 4.2, 3.6, 2.7, 1.7, 0.8, 0.2, 0][i] })),
        encode: { x: 'hour', y: 'kw' },
        axis: { x: { title: false }, y: { title: false } },
      }),
    ex('advanced', 'museum-visitors', 'Museum visitors by channel', 'Smooth stacked areas with a thin outline layer, a palette and a legend.',
      ['stackY transform', 'smooth shape', 'line overlay', 'palette', 'axis formatter'], {
        type: 'view',
        title: { title: 'How visitors found the museum', subtitle: 'Weekly visitors by first contact, autumn term' },
        data: (() => {
          const r = rng(7);
          const ch = { 'Walk-in': 900, 'School trip': 650, Website: 520, 'Social media': 300 };
          return Array.from({ length: 14 }, (_, w) => w + 1).flatMap((week) => Object.keys(ch).map((channel, j) => ({
            week, channel, visitors: Math.round(ch[channel] * (1 + 0.25 * Math.sin((week + j * 2) / 3)) + normal(r, 0, 40) + (channel === 'Social media' ? week * 28 : 0)),
          })));
        })(),
        encode: { x: 'week', y: 'visitors', color: 'channel' },
        transform: [{ type: 'stackY' }],
        scale: { color: { range: [P[0], P[1], P[3], P[2]] }, x: { nice: false } },
        axis: { x: { title: 'Week', tickCount: 14 }, y: { title: false, labelFormatter: '~s' } },
        legend: { color: { position: 'top', title: false } },
        children: [
          { type: 'area', encode: { shape: 'smooth' }, style: { fillOpacity: 0.75 } },
          { type: 'line', encode: { shape: 'smooth' }, style: { lineWidth: 1.5 } },
        ],
      }),
    ex('showcase', 'birdsong-streamgraph', 'Birdsong through the year', 'A streamgraph centred with symmetryY in the shared palette, with soft outlines between the streams.',
      ['symmetryY transform', 'streamgraph', 'palette', 'smooth shape', 'outline layer'], {
        type: 'view',
        title: { title: 'Birdsong recorded in a city park', subtitle: 'Songs logged per week by an acoustic sensor, by species' },
        data: (() => {
          // species, peak week, height, width in weeks
          const sp = [['Blackbird', 16, 34, 7], ['Robin', 10, 26, 16], ['Song thrush', 11, 22, 6], ['Wren', 19, 24, 8], ['Chiffchaff', 22, 18, 6], ['Swift', 27, 15, 4]];
          const out = [];
          for (let week = 1; week <= 51; week += 2) {
            for (const [species, peak, amp, width] of sp) {
              const d = (week - peak) / width;
              const autumn = species === 'Robin' ? 14 * Math.exp(-(((week - 42) / 6) ** 2)) : 0;
              out.push({ week, species, songs: round(amp * Math.exp(-d * d) + autumn + 1.5, 1) });
            }
          }
          return out;
        })(),
        encode: { x: 'week', y: 'songs', color: 'species', series: 'species' },
        scale: { color: { range: [P[0], P[2], P[1], P[3], P[4], P[5]] }, x: { nice: false } },
        axis: { x: { title: 'Week of the year' }, y: false },
        legend: { color: { position: 'top', title: false } },
        children: [
          { type: 'area', encode: { shape: 'smooth' }, transform: [{ type: 'stackY' }, { type: 'symmetryY' }], style: { fillOpacity: 0.9 } },
          { type: 'line', encode: { shape: 'smooth' }, transform: [{ type: 'stackY', y: 'y1' }, { type: 'symmetryY' }], style: { stroke: '#ffffff', strokeOpacity: 0.35, lineWidth: 1 } },
        ],
      }),
  ],
};

const scatterData = () => {
  const r = rng(11);
  const groups = [['Espresso', 8, 7.5], ['Filter', 5, 4.5], ['Cold brew', 6.5, 3.5]];
  return groups.flatMap(([method, s, b]) => Array.from({ length: 4 }, () => ({ method, strength: round(s + normal(r, 0, 0.8)), bitterness: round(b + normal(r, 0, 0.8)) })));
};

const point = {
  id: 'scatter', title: 'Scatter and bubble', symbol: 'circle.grid.cross',
  summary: 'Point marks place items by two values; size and colour add more.',
  examples: [
    ex('simple', 'coffee-tasting', 'Coffee tasting notes', 'Ten cups placed by strength and bitterness in the default theme.',
      ['point mark', 'two numeric axes'], {
        type: 'point',
        title: 'Coffee tasting: strength vs. bitterness',
        data: scatterData().slice(0, 10).map(({ strength, bitterness }) => ({ strength, bitterness })),
        encode: { x: 'strength', y: 'bitterness' },
      }),
    ex('advanced', 'city-rents', 'Rent, commute and size', 'Bubbles sized by population and coloured by region, with labels for each city.',
      ['size encoding', 'colour by category', 'point labels', 'sqrt size scale', 'legend'], {
        type: 'point',
        title: { title: 'Rent versus commute in twelve towns', subtitle: 'Bubble area shows population' },
        data: [
          ['Avalon', 'Coast', 1450, 22, 310], ['Brightwater', 'Coast', 1620, 31, 520], ['Coldharbour', 'Valley', 880, 19, 95],
          ['Dunmore', 'Valley', 940, 27, 140], ['Eastvale', 'Valley', 1010, 24, 180], ['Fairhaven', 'Coast', 1380, 18, 210],
          ['Glenrock', 'Upland', 720, 35, 60], ['Highmere', 'Upland', 790, 29, 75], ['Ironbridge', 'Valley', 1120, 33, 260],
          ['Juniper Bay', 'Coast', 1710, 38, 640], ['Kestrel Hill', 'Upland', 680, 41, 45], ['Larkfield', 'Valley', 990, 21, 120],
        ].map(([town, region, rent, commute, pop]) => ({ town, region, rent, commute, population: pop })),
        encode: { x: 'commute', y: 'rent', size: 'population', color: 'region', shape: 'point' },
        scale: { size: { type: 'sqrt', range: [6, 30] }, color: { range: [P[5], P[1], P[3]] } },
        axis: { x: { title: 'Median commute (minutes)' }, y: { title: 'Median rent per month', labelFormatter: '$,' } },
        legend: { size: false, color: { position: 'top', title: false } },
        style: { fillOpacity: 0.6, lineWidth: 1 },
        labels: [{ text: 'town', position: 'top', textBaseline: 'bottom', dy: -3, fontSize: 10, transform: [{ type: 'overlapDodgeY' }] }],
      }),
    ex('showcase', 'feature-matrix', 'Effort and impact of roadmap ideas', 'A quadrant chart in G2\'s classic theme: bubbles by team, median cross-hairs and corner annotations.',
      ['classic theme', 'quadrants with lineX and lineY', 'text annotations', 'palette', 'bubble size'], {
        type: 'view',
        theme: { type: 'classic' },
        title: { title: 'Which roadmap ideas to pick next', subtitle: 'Estimated effort and expected impact; bubble size is the number of requests' },
        data: [
          ['Offline mode', 'Mobile', 8, 9, 120], ['Dark theme', 'Design', 3, 7, 260], ['CSV export', 'Data', 2, 6, 90],
          ['Shared boards', 'Platform', 7, 8, 180], ['Keyboard shortcuts', 'Design', 2, 4, 70], ['Audit log', 'Platform', 6, 5, 40],
          ['Smart search', 'Data', 7, 6, 150], ['Widget kit', 'Mobile', 5, 3, 30], ['Calendar sync', 'Platform', 4, 8, 210],
          ['Custom fields', 'Data', 5, 7, 110], ['Onboarding tour', 'Design', 3, 3, 50], ['Push digests', 'Mobile', 4, 5, 80],
        ].map(([idea, team, effort, impact, requests]) => ({ idea, team, effort, impact, requests })),
        scale: { x: { domain: [0, 10] }, y: { domain: [0, 10] }, size: { type: 'sqrt', range: [6, 24] }, color: { range: [P[0], P[1], P[2], P[4]] } },
        axis: { x: { title: 'Effort (person-weeks, scaled 0-10)' }, y: { title: 'Impact (0-10)' } },
        legend: { size: false, color: { position: 'top', title: false } },
        children: [
          { type: 'lineX', data: [5], style: { lineDash: [4, 4], strokeOpacity: 0.5 } },
          { type: 'lineY', data: [5], style: { lineDash: [4, 4], strokeOpacity: 0.5 } },
          {
            type: 'text',
            data: [
              { x: 0.3, y: 9.7, t: 'Quick wins', a: 'start' }, { x: 9.7, y: 9.7, t: 'Big bets', a: 'end' },
              { x: 0.3, y: 0.4, t: 'Fill-ins', a: 'start' }, { x: 9.7, y: 0.4, t: 'Money pits', a: 'end' },
            ],
            encode: { x: 'x', y: 'y', text: 't' },
            style: { fontSize: 13, fontWeight: 'bold', fill: '#94A3B8', textAlign: '{a.a}' },
            tooltip: false,
          },
          {
            type: 'point',
            encode: { x: 'effort', y: 'impact', size: 'requests', color: 'team', shape: 'point' },
            style: { fillOpacity: 0.75, lineWidth: 1.5 },
            labels: [{ text: 'idea', position: 'bottom', dy: 4, fontSize: 10, transform: [{ type: 'overlapDodgeY' }] }],
          },
        ],
      }),
  ],
};

const pie = {
  id: 'pie', title: 'Pie, donut and rose', symbol: 'chart.pie.fill',
  summary: 'Stacked intervals on a theta or polar coordinate for parts of a whole.',
  examples: [
    ex('simple', 'pizza-toppings', 'Favourite pizza toppings', 'Four slices: stackY on a theta coordinate.',
      ['theta coordinate', 'stackY transform'], {
        type: 'interval',
        title: 'Favourite pizza toppings',
        data: [
          { topping: 'Mushroom', votes: 34 }, { topping: 'Olive', votes: 21 }, { topping: 'Pepper', votes: 27 }, { topping: 'Pineapple', votes: 18 },
        ],
        encode: { y: 'votes', color: 'topping' },
        transform: [{ type: 'stackY' }],
        coordinate: { type: 'theta' },
      }),
    ex('advanced', 'sprint-time', 'Where a sprint\'s time goes', 'A donut with outside labels, connectors and centred summary text.',
      ['donut (innerRadius)', 'outside labels', 'label connectors', 'centre text', 'inset gaps'], {
        type: 'view',
        title: { title: 'Where a two-week sprint goes', subtitle: 'Hours logged by a team of six' },
        coordinate: { type: 'theta', innerRadius: 0.6, outerRadius: 0.78 },
        children: [
          {
            type: 'interval',
            data: [
              { activity: 'Building features', hours: 212 }, { activity: 'Code review', hours: 74 }, { activity: 'Meetings', hours: 58 },
              { activity: 'Bug fixing', hours: 66 }, { activity: 'Planning', hours: 30 }, { activity: 'Learning', hours: 40 },
            ],
            encode: { y: 'hours', color: 'activity' },
            transform: [{ type: 'stackY' }],
            scale: { color: { range: P } },
            legend: false,
            style: { inset: 1, radius: 4 },
            labels: [{ text: '{a.activity + \': \' + a.hours + \' h\'}', position: 'outside', connector: true, fontSize: 11 }],
          },
          { type: 'text', style: { text: '480 h', x: '50%', y: '50%', fontSize: 28, fontWeight: 'bold', fill: '#6366F1', textAlign: 'center', textBaseline: 'bottom' } },
          { type: 'text', style: { text: 'per sprint', x: '50%', y: '50%', fontSize: 12, fill: '#64748B', textAlign: 'center', textBaseline: 'top', dy: 4 } },
        ],
      }),
    ex('showcase', 'wind-rose', 'Wind rose for a sailing club', 'A nightingale rose: stacked intervals on a polar coordinate by direction and wind speed band, in the shared palette.',
      ['polar coordinate', 'rose chart', 'stackY transform', 'palette', 'polar axis styling'], {
        type: 'interval',
        title: { title: 'Wind at the sailing club, July', subtitle: 'Hours of wind from each direction, by speed band' },
        data: (() => {
          const dirs = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
          const bands = { 'Light (< 10 kn)': [22, 14, 10, 12, 18, 30, 34, 26], 'Moderate (10-20 kn)': [16, 8, 5, 7, 14, 38, 42, 21], 'Strong (> 20 kn)': [4, 1, 1, 2, 5, 17, 22, 8] };
          return dirs.flatMap((direction, i) => Object.keys(bands).map((band) => ({ direction, band, hours: bands[band][i] })));
        })(),
        encode: { x: 'direction', y: 'hours', color: 'band' },
        transform: [{ type: 'stackY' }],
        coordinate: { type: 'polar', innerRadius: 0.12, startAngle: -1.963495, endAngle: 4.31969 },
        scale: { color: { range: [P[5], P[0], P[6]] }, x: { padding: 0.06 } },
        axis: { x: { title: false, grid: true, gridLineDash: [2, 3] }, y: { title: false, labelFontSize: 9, tickCount: 4 } },
        legend: { color: { position: 'right', title: false } },
        style: { lineWidth: 0, radius: 3 },
      }, { size: [760, 520] }),
  ],
};

const radarAxes = ['Speed', 'Strength', 'Stamina', 'Agility', 'Magic', 'Defence'];
const radar = {
  id: 'radar', title: 'Radar', symbol: 'hexagon',
  summary: 'Lines and areas on a polar coordinate to compare profiles across several measures.',
  examples: [
    ex('simple', 'laptop-profile', 'One laptop\'s scores', 'A single profile drawn as a closed line on a polar coordinate.',
      ['polar coordinate', 'closed line'], {
        type: 'line',
        title: 'Review scores of one laptop',
        data: [['Battery', 8], ['Screen', 7], ['Keyboard', 9], ['Speed', 6], ['Weight', 8], ['Price', 5]].map(([aspect, score]) => ({ aspect, score })),
        encode: { x: 'aspect', y: 'score' },
        coordinate: { type: 'polar' },
        scale: { x: { padding: 0.5, align: 0 }, y: { domain: [0, 10] } },
        axis: { x: { title: false, grid: true }, y: { title: false, grid: true } },
        style: { closed: true },
      }),
    ex('advanced', 'team-skills', 'Skill profiles of three teams', 'Three overlapping profiles: translucent areas, outlines and points, with a polygon grid.',
      ['area and line layers', 'polar grid', 'multiple series', 'legend', 'point layer'], {
        type: 'view',
        title: { title: 'Team skill profiles', subtitle: 'Self-assessed, 0 to 10' },
        data: (() => {
          const skills = ['Frontend', 'Backend', 'Data', 'Testing', 'Design', 'Operations', 'Security'];
          const t = { Atlas: [8, 5, 4, 7, 8, 3, 4], Borealis: [4, 9, 7, 6, 2, 8, 7], Cirrus: [6, 6, 9, 5, 5, 6, 3] };
          return Object.keys(t).flatMap((team) => skills.map((skill, i) => ({ team, skill, score: t[team][i] })));
        })(),
        encode: { x: 'skill', y: 'score', color: 'team' },
        coordinate: { type: 'polar' },
        scale: { x: { padding: 0.5, align: 0 }, y: { domain: [0, 10], tickCount: 5 }, color: { range: [P[0], P[2], P[1]] } },
        axis: { x: { title: false, grid: true, gridLineDash: [0, 0] }, y: { title: false, zIndex: 1, grid: true, gridConnect: 'line', label: false } },
        legend: { color: { position: 'bottom', title: false } },
        children: [
          { type: 'area', style: { fillOpacity: 0.15 } },
          { type: 'line', style: { lineWidth: 2 } },
          { type: 'point', style: { r: 3 } },
        ],
      }),
    ex('showcase', 'hero-classes', 'Hero classes in a board game', 'Profiles of four classes in the shared palette with rounded grid, value labels on one class and a subtitle.',
      ['polar coordinate', 'palette', 'gridConnect line', 'labels on one series', 'smooth closed areas'], {
        type: 'view',
        title: { title: 'Choosing a hero', subtitle: 'Attribute profiles of four classes in a fantasy board game' },
        data: (() => {
          const c = { Ranger: [8, 5, 7, 9, 3, 5], Knight: [4, 9, 8, 3, 2, 9], Mage: [5, 2, 4, 5, 10, 3], Bard: [6, 4, 6, 7, 7, 4] };
          return Object.keys(c).flatMap((hero) => radarAxes.map((attribute, i) => ({ hero, attribute, value: c[hero][i] })));
        })(),
        encode: { x: 'attribute', y: 'value', color: 'hero' },
        coordinate: { type: 'polar', outerRadius: 0.85 },
        scale: { x: { padding: 0.5, align: 0 }, y: { domain: [0, 10], tickCount: 5 }, color: { range: [P[1], P[0], P[4], P[3]] } },
        axis: { x: { title: false, grid: true, gridLineDash: [3, 3], labelFontSize: 12, labelFontWeight: 'bold' }, y: { title: false, grid: true, gridConnect: 'line', gridLineDash: [3, 3], label: false } },
        legend: { color: { position: 'right', title: false, itemMarker: 'circle' } },
        children: [
          { type: 'area', style: { fillOpacity: 0.18 } },
          { type: 'line', style: { lineWidth: 2.5 } },
          { type: 'point', style: { r: 3.5, lineWidth: 1.5 } },
        ],
      }, { size: [760, 520] }),
  ],
};

const histogram = {
  id: 'histogram', title: 'Histogram', symbol: 'chart.bar.xaxis.ascending',
  summary: 'Rect marks with a binX transform count how values are distributed.',
  examples: [
    ex('simple', 'marathon-times', 'Finishing times in a fun run', 'Sixty finishing times counted in bins by binX.',
      ['rect mark', 'binX transform'], {
        type: 'rect',
        title: 'Finishing times in a 10 km fun run',
        data: (() => { const r = rng(3); return Array.from({ length: 60 }, () => ({ minutes: round(normal(r, 58, 9), 0) })); })(),
        encode: { x: 'minutes' },
        transform: [{ type: 'binX', y: 'count' }],
        axis: { x: { title: 'Minutes' }, y: { title: 'Runners' } },
      }),
    ex('advanced', 'delivery-times', 'Delivery times: bikes vs. vans', 'Two overlapping histograms with fixed thresholds, colour per fleet and translucency.',
      ['binX thresholds', 'colour by group', 'overlapping series', 'fill opacity', 'legend'], {
        type: 'rect',
        title: { title: 'Delivery times by fleet', subtitle: 'Minutes from order to door, 400 orders' },
        data: (() => {
          const r = rng(5);
          return [...Array.from({ length: 200 }, () => ({ fleet: 'Cargo bike', minutes: round(Math.max(8, normal(r, 24, 6)), 0) })),
            ...Array.from({ length: 200 }, () => ({ fleet: 'Van', minutes: round(Math.max(8, normal(r, 36, 10)), 0) }))];
        })(),
        encode: { x: 'minutes', color: 'fleet' },
        transform: [{ type: 'binX', y: 'count', thresholds: 24 }],
        scale: { color: { range: [P[1], P[2]] } },
        axis: { x: { title: 'Minutes' }, y: { title: 'Orders' } },
        legend: { color: { position: 'top', title: false } },
        style: { fillOpacity: 0.6, inset: 0.5 },
      }),
    ex('showcase', 'seed-weights', 'Sunflower seed weights', 'A gradient histogram with rounded bins, a dashed mean line and an annotated grading band.',
      ['binX transform', 'gradient fill', 'rangeX band', 'lineX mean', 'text annotation'], {
        type: 'view',
        title: { title: 'Sunflower seed weights from one harvest', subtitle: '500 seeds weighed in milligrams; the band marks the premium grade' },
        data: (() => { const r = rng(21); return Array.from({ length: 500 }, () => ({ mg: round(normal(r, 62, 8.5), 1) })); })(),
        scale: { y: { domain: [0, 64] } },
        axis: { x: { title: 'Seed weight (mg)' }, y: { title: false, gridLineDash: [2, 4] } },
        children: [
          {
            type: 'rangeX', data: [{ from: 66, to: 78 }], encode: { x: 'from', x1: 'to' },
            style: { fill: P[3], fillOpacity: 0.12 },
            labels: [{ text: 'Premium grade', position: 'top-left', dx: 6, dy: 8, fill: '#D97706', fontSize: 11, fontWeight: 'bold' }],
          },
          {
            type: 'rect', encode: { x: 'mg' }, transform: [{ type: 'binX', y: 'count', thresholds: 30 }],
            style: { fill: 'l(90) 0:#2DD4BF 1:#0D9488', radiusTopLeft: 3, radiusTopRight: 3, inset: 0.8 },
          },
          {
            type: 'lineX', data: [62], style: { stroke: P[0], lineDash: [5, 4], lineWidth: 1.5 },
            labels: [{ text: 'Mean 62 mg', position: 'top-left', textAlign: 'end', dx: -6, dy: 8, fill: '#6366F1', fontSize: 11 }],
          },
        ],
      }),
  ],
};

const cell = {
  id: 'cell', title: 'Cell grid', symbol: 'square.grid.3x3.fill',
  summary: 'Cell marks fill a grid of categories with colour, for heat tables and calendars.',
  examples: [
    ex('simple', 'gym-hours', 'Gym visits by day and time', 'Twenty cells coloured by a sequential scale.',
      ['cell mark', 'sequential colour'], {
        type: 'cell',
        title: 'Gym check-ins by day and time',
        data: (() => {
          const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'];
          const slots = ['Morning', 'Midday', 'Evening', 'Late'];
          const v = [[42, 18, 65, 12], [38, 22, 71, 15], [35, 20, 58, 11], [40, 24, 66, 19], [30, 31, 44, 25]];
          return days.flatMap((day, i) => slots.map((slot, j) => ({ day, slot, visits: v[i][j] })));
        })(),
        encode: { x: 'day', y: 'slot', color: 'visits' },
        legend: { color: { title: false } },
      }),
    ex('advanced', 'practice-calendar', 'Half a year of piano practice', 'A calendar grid of 26 weeks: cells with inset, a sequential range and a continuous legend.',
      ['calendar layout', 'inset', 'sequential colour range', 'continuous legend', 'hidden axes'], {
        type: 'cell',
        title: { title: 'Piano practice, January to June', subtitle: 'Minutes per day' },
        data: (() => {
          const r = rng(13);
          const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
          const out = [];
          for (let week = 1; week <= 26; week++) {
            days.forEach((day, d) => {
              const base = d >= 5 ? 45 : 25;
              const skip = r() < 0.18;
              out.push({ week, day, minutes: skip ? 0 : Math.round(base + normal(r, 0, 12) + week * 0.6) });
            });
          }
          return out.map((o) => ({ ...o, minutes: Math.max(0, o.minutes) }));
        })(),
        encode: { x: 'week', y: 'day', color: 'minutes' },
        scale: { color: { type: 'linear', range: ['rgba(79,70,229,0.08)', 'rgba(79,70,229,1)'] }, y: { domain: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'] } },
        axis: { x: { title: 'Week', labelFontSize: 9 }, y: { title: false, tick: false, line: false } },
        legend: { color: { position: 'top', length: 220, title: false } },
        style: { inset: 1.5, radius: 2 },
      }, { size: [760, 300] }),
    ex('showcase', 'ingredient-pairings', 'Ingredient pairing scores', 'A diverging correlation matrix with rounded cells, contrast-aware labels and a centred colour scale.',
      ['diverging colour', 'rounded cells', 'contrastReverse labels', 'number formatting', 'square layout'], {
        type: 'cell',
        title: { title: 'How well ingredients pair', subtitle: 'Co-occurrence score in 2,400 home recipes, from -1 (avoided) to +1 (loved)' },
        data: (() => {
          const items = ['Tomato', 'Basil', 'Garlic', 'Lemon', 'Chilli', 'Honey', 'Ginger'];
          const m = [
            [1, 0.82, 0.71, 0.12, 0.48, -0.36, -0.1],
            [0.82, 1, 0.55, 0.31, 0.05, -0.22, -0.4],
            [0.71, 0.55, 1, 0.38, 0.62, -0.48, 0.57],
            [0.12, 0.31, 0.38, 1, 0.2, 0.67, 0.44],
            [0.48, 0.05, 0.62, 0.2, 1, 0.18, 0.69],
            [-0.36, -0.22, -0.48, 0.67, 0.18, 1, 0.52],
            [-0.1, -0.4, 0.57, 0.44, 0.69, 0.52, 1],
          ];
          return items.flatMap((a, i) => items.map((b, j) => ({ a, b, score: m[i][j] })));
        })(),
        encode: { x: 'a', y: 'b', color: 'score' },
        scale: { color: { type: 'linear', domain: [-1, 0, 1], range: [P[2], '#E2E8F0', P[1]] } },
        axis: { x: { title: false, position: 'top', tick: false, line: false }, y: { title: false, tick: false, line: false } },
        legend: { color: { position: 'right', length: 260, title: false, labelFormatter: '+.1f' } },
        style: { inset: 2, radius: 6 },
        labels: [{ text: 'score', formatter: '.2f', position: 'inside', fontSize: 11, transform: [{ type: 'contrastReverse' }] }],
      }, { size: [640, 560] }),
  ],
};

export default [bar, stacked, grouped, line, area, point, pie, radar, histogram, cell];
