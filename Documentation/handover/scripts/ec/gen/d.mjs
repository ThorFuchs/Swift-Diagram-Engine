import { C, D, PALETTE, vgrad, hgrad, rgba, rng, round, months, days, hair, ex } from './common.mjs';

const CUP = 'path://M4 6 H22 V16 A7 7 0 0 1 15 23 H11 A7 7 0 0 1 4 16 Z M22 9 H25 A3 3 0 0 1 25 15 H22 Z';
const TREE = 'path://M12 0 L22 12 H16 L24 22 H14 V30 H10 V22 H0 L8 12 H2 Z';
const DROP = 'path://M12 0 C12 0 24 14 24 21 A12 12 0 0 1 0 21 C0 14 12 0 12 0 Z';
const PERSON = 'path://M12 0 A5 5 0 1 1 11.99 0 Z M5 12 H19 A3 3 0 0 1 22 15 V26 H17 V40 H7 V26 H2 V15 A3 3 0 0 1 5 12 Z';

export const pictorialBar = {
  id: 'pictorial-bar', title: 'Pictorial bar', symbol: 'cup.and.saucer.fill',
  summary: 'Bars drawn with repeated or stretched symbols, for friendly counts and comparisons.',
  examples: [
    ex('simple', 'cups-of-tea', 'Cups of tea a day',
      'Cup symbols drawn from an SVG path repeat to fill each bar to its value.',
      ['path symbol', 'symbolRepeat', 'symbolSize'], {
        title: { text: 'Cups of tea a day' },
        grid: { left: 90, right: 40 },
        xAxis: { type: 'value', max: 6, splitLine: { show: false } },
        yAxis: { type: 'category', data: ['Morgan', 'Priya', 'Sam', 'Tove'], axisTick: { show: false } },
        series: [{ type: 'pictorialBar', symbol: CUP, symbolRepeat: true, symbolSize: [26, 24], symbolMargin: 6, data: [2, 5, 3, 4] }],
      }),
    ex('advanced', 'trees-planted', 'Trees planted by school',
      'Tree symbols repeat to the target as faint placeholders, and a clipped series on top shows what was planted, with value labels.',
      ['symbolRepeat to a fixed value', 'symbolClip', 'overlaid series', 'barGap -100%', 'value labels', 'z order'], (() => {
        const schools = ['Hillcrest', 'Brookside', 'Oakfield', 'Marsh Lane', 'St Wren'];
        const planted = [142, 96, 180, 64, 118];
        return {
          title: { text: 'Trees planted by school', subtext: 'Each tree is 10 saplings; target 200' },
          grid: { left: 96, right: 64, top: 80, bottom: 32 },
          xAxis: { type: 'value', max: 200, splitLine: { show: false }, axisLabel: { show: false } },
          yAxis: { type: 'category', data: schools, inverse: true, axisTick: { show: false }, axisLine: { show: false } },
          series: [
            { type: 'pictorialBar', symbol: TREE, symbolRepeat: 'fixed', symbolClip: true, symbolSize: [18, 24], symbolMargin: '25%', symbolBoundingData: 200,
              itemStyle: { color: C.teal }, z: 10,
              label: { show: true, position: 'right', offset: [8, 0], formatter: '{c}', fontWeight: 'bold' },
              data: planted },
            { type: 'pictorialBar', symbol: TREE, symbolRepeat: 'fixed', symbolSize: [18, 24], symbolMargin: '25%', symbolBoundingData: 200,
              itemStyle: { color: 'rgba(128, 128, 128, 0.18)' }, barGap: '-100%', z: 5,
              data: planted.map(() => 200) },
          ],
        };
      })()),
    ex('showcase', 'water-saved', 'Water saved per household',
      'Stretched drop symbols with gradient fills, a rich-text value above each and a dashed goal line, in the shared palette.',
      ['stretched path symbols', 'symbolPosition', 'linear gradient', 'rich text labels', 'markLine', 'per-item colours'], (() => {
        const months4 = ['Spring', 'Summer', 'Autumn', 'Winter'];
        const saved = [1800, 3400, 2300, 1200];
        const cols = [C.sky, C.indigo, C.teal, C.violet];
        return {
          title: { text: 'Water saved per household', subtext: 'Litres saved after the rain-butt scheme, by season', left: 24, top: 16 },
          grid: { left: 64, right: 40, top: 110, bottom: 40 },
          xAxis: { type: 'category', data: months4, axisTick: { show: false }, axisLine: { show: false }, axisLabel: { fontSize: 13 } },
          yAxis: { type: 'value', max: 4000, splitLine: { lineStyle: { type: 'dashed', color: hair } }, axisLabel: { formatter: '{value} L' } },
          series: [{
            type: 'pictorialBar', symbol: DROP, symbolSize: ['56%', '100%'], symbolPosition: 'end', barCategoryGap: '30%',
            label: { show: true, position: 'top', distance: 8, formatter: '{v|{c}}{u| L}', rich: { v: { fontSize: 18, fontWeight: 'bold' }, u: { fontSize: 12, opacity: 0.7 } } },
            data: saved.map((value, i) => ({ value, itemStyle: { color: vgrad(rgba(cols[i], 0.55), cols[i]) } })),
            markLine: { symbol: 'none', lineStyle: { color: C.amber, type: [6, 4], width: 2 },
              label: { formatter: 'Goal {c} L', position: 'insideEndTop', color: C.amber, fontWeight: 'bold' }, data: [{ yAxis: 2500 }] },
          }],
        };
      })()),
  ],
};

export const parallel = {
  id: 'parallel', title: 'Parallel coordinates', symbol: 'chart.line.flattrend.xyaxis',
  summary: 'One vertical axis per measure and one line per item, for comparing many dimensions at once.',
  examples: [
    ex('simple', 'apartments', 'Apartments for rent',
      'Five listings across four measures.',
      ['parallelAxis', 'single series'], {
        title: { text: 'Apartments for rent' },
        parallelAxis: [{ dim: 0, name: 'Rent' }, { dim: 1, name: 'Rooms' }, { dim: 2, name: 'm²' }, { dim: 3, name: 'Minutes to work' }],
        series: [{ type: 'parallel', lineStyle: { width: 2 }, data: [[950, 2, 54, 25], [1200, 3, 71, 35], [780, 1, 38, 15], [1450, 4, 96, 40], [1050, 2, 62, 10]] }],
      }),
    ex('advanced', 'concept-cars', 'Concept cars compared',
      'Value and category axes together, three series by drivetrain, a legend and axis styling through parallel.parallelAxisDefault.',
      ['category axis', 'multiple series', 'legend', 'parallelAxisDefault', 'inverse axis', 'smooth lines'], (() => {
        const cars = [
          ['Electric', 520, 4.2, 1840, 'A', 6.1], ['Electric', 410, 5.8, 1610, 'B', 4.8], ['Electric', 650, 3.4, 2100, 'A', 7.9],
          ['Hybrid', 880, 7.1, 1720, 'B', 5.2], ['Hybrid', 960, 8.4, 1550, 'C', 4.1], ['Hybrid', 790, 6.6, 1900, 'B', 5.9],
          ['Hydrogen', 610, 6.9, 1980, 'C', 8.8], ['Hydrogen', 700, 7.8, 2050, 'B', 9.4]];
        return {
          title: { text: 'Concept cars compared', subtext: 'Range, acceleration, weight, efficiency class and price' },
          legend: { top: 8, right: 16 },
          parallel: { left: 60, right: 90, top: 100, bottom: 40, parallelAxisDefault: { nameLocation: 'end', nameGap: 16, splitNumber: 4 } },
          parallelAxis: [
            { dim: 0, name: 'Range (km)' }, { dim: 1, name: '0–100 (s)', inverse: true }, { dim: 2, name: 'Weight (kg)' },
            { dim: 3, name: 'Class', type: 'category', data: ['A', 'B', 'C'] }, { dim: 4, name: 'Price (k)' }],
          series: ['Electric', 'Hybrid', 'Hydrogen'].map((name) => ({ name, type: 'parallel', smooth: true, lineStyle: { width: 2.5, opacity: 0.8 },
            data: cars.filter((c) => c[0] === name).map((c) => [c[1], c[2], c[3], c[4], round(c[5] * 10, 0)]) })),
        };
      })()),
    ex('showcase', 'coffee-lots', 'Coffee lots at an auction',
      'Thirty lots across six measures, coloured by cupping score through a continuous visual map in the shared palette.',
      ['visualMap on a dimension', 'many lines', 'axis styling', 'nameTextStyle', 'gradient ramp', 'line opacity'], (() => {
        const r = rng(44);
        const lots = Array.from({ length: 30 }, () => {
          const q = r();
          return [Math.round(1200 + q * 900 + r() * 300), round(5 + q * 3 + r(), 1), round(10 + r() * 3, 1), Math.round(3 + r() * 6), round(6 + q * 14 + r() * 4, 1), round(80 + q * 9 + r() * 2, 1)];
        });
        const axis = { nameTextStyle: { fontSize: 12, fontWeight: 'bold' }, axisLine: { lineStyle: { color: 'rgba(128, 128, 128, 0.6)' } }, axisTick: { show: false }, splitLine: { show: false } };
        return {
          title: { text: 'Coffee lots at an auction', subtext: 'Thirty lots, coloured by cupping score', left: 24, top: 16 },
          visualMap: { type: 'continuous', dimension: 5, min: 80, max: 91, right: 16, top: 'middle', itemHeight: 160, precision: 1, text: ['Score 91', '80'],
            inRange: { color: [C.sky, C.indigo, C.violet, C.coral] } },
          parallel: { left: 56, right: 150, top: 110, bottom: 40, parallelAxisDefault: { nameLocation: 'end', nameGap: 18, scale: true, ...axis } },
          parallelAxis: ['Altitude (m)', 'Sweetness', 'Moisture (%)', 'Defects', 'Price ($/kg)', 'Score'].map((name, dim) => ({ dim, name })),
          series: [{ type: 'parallel', smooth: 0.15, lineStyle: { width: 2, opacity: 0.7 }, data: lots }],
        };
      })()),
  ],
};

function river(seed, topics, dates, base) {
  const r = rng(seed); const out = [];
  topics.forEach((t, i) => { let v = base[i]; dates.forEach((d) => { v = Math.max(1, round(v + (r() - 0.48) * base[i] * 0.4, 0)); out.push([d, v, t]); }); });
  return out;
}
const weeks = (n, start) => { const out = []; const t = new Date(start); for (let i = 0; i < n; i++) { out.push(t.toISOString().slice(0, 10)); t.setUTCDate(t.getUTCDate() + 7); } return out; };

export const themeRiver = {
  id: 'theme-river', title: 'Theme river', symbol: 'water.waves',
  summary: 'Streams that swell and shrink over time, for how a mix of topics changes.',
  examples: [
    ex('simple', 'farm-shop', 'Farm shop baskets',
      'Three products over six weeks on a time single axis.',
      ['singleAxis time', 'three streams'], {
        title: { text: 'Farm shop baskets per week' },
        singleAxis: { type: 'time', top: 60, bottom: 40, left: 70, right: 30 },
        series: [{ type: 'themeRiver', data: river(2, ['Eggs', 'Cheese', 'Honey'], weeks(6, '2026-05-04'), [30, 18, 10]) }],
      }),
    ex('advanced', 'newsroom-topics', 'Newsroom coverage by topic',
      'Six topics over twenty weeks with a legend, a cross axis pointer and labels on the left.',
      ['legend', 'axisPointer line', 'labels', 'six streams', 'boundaryGap'], {
        title: { text: 'Newsroom coverage by topic', subtext: 'Articles per week, a regional newspaper' },
        tooltip: { trigger: 'axis', axisPointer: { type: 'line', lineStyle: { color: 'rgba(128, 128, 128, 0.5)', width: 1 } } },
        legend: { bottom: 8 },
        singleAxis: { type: 'time', top: 80, bottom: 60, left: 70, right: 40, minInterval: 2419200000, axisLabel: { formatter: '{d} {MMM}' }, splitLine: { show: true, lineStyle: { type: 'dashed', opacity: 0.3 } } },
        series: [{ type: 'themeRiver', emphasis: { itemStyle: { shadowBlur: 12, shadowColor: 'rgba(0, 0, 0, 0.3)' } }, label: { show: false },
          data: river(6, ['Local', 'Weather', 'Sport', 'Arts', 'Science', 'Food'], weeks(20, '2026-01-05'), [24, 12, 18, 9, 6, 8]) }],
      }),
    ex('showcase', 'garden-birdsong', 'Birdsong in a garden',
      'Seven species across a spring in the shared palette, with soft edges, a monthly time axis and labelled streams.',
      ['series palette', 'stream labels', 'border styling', 'singleAxis styling', 'time axis formatter', 'minInterval'], {
        title: { text: 'Birdsong in a garden', subtext: 'Songs recorded per morning, March to June', left: 24, top: 16 },
        legend: { left: 'center', bottom: 8, itemGap: 12, data: ['Robin', 'Blackbird', 'Wren', 'Chiffchaff', 'Blackcap', 'Song thrush', 'Swift'] },
        singleAxis: { type: 'time', top: 90, bottom: 70, left: 96, right: 32, minInterval: 2419200000, axisLine: { show: false }, axisTick: { show: false },
          axisLabel: { formatter: '{MMM}', fontSize: 12 }, splitLine: { show: true, lineStyle: { color: hair } } },
        series: [{
          type: 'themeRiver', boundaryGap: ['6%', '6%'], color: PALETTE,
          itemStyle: { borderColor: 'rgba(255, 255, 255, 0.35)', borderWidth: 1 },
          label: { show: true, fontSize: 12, fontWeight: 'bold', margin: 10 },
          data: river(12, ['Robin', 'Blackbird', 'Wren', 'Chiffchaff', 'Blackcap', 'Song thrush', 'Swift'], weeks(16, '2026-03-02'), [22, 26, 16, 12, 10, 14, 6]),
        }],
      }),
  ],
};

export const lines = {
  id: 'lines', title: 'Lines', symbol: 'point.topleft.down.to.point.bottomright.curvepath',
  summary: 'Free line segments and polylines between coordinates, such as routes and paths.',
  examples: [
    ex('simple', 'ferry-routes', 'Ferry routes',
      'Three straight routes between ports on a cartesian grid.',
      ['coordinateSystem cartesian2d', 'coords', 'value axes'], {
        title: { text: 'Ferry routes (km)' },
        xAxis: { type: 'value', min: 0, max: 40 },
        yAxis: { type: 'value', min: 0, max: 30 },
        series: [{ type: 'lines', coordinateSystem: 'cartesian2d', lineStyle: { width: 3 },
          data: [{ coords: [[5, 5], [20, 22]] }, { coords: [[20, 22], [35, 12]] }, { coords: [[5, 5], [35, 12]] }] }],
      }),
    ex('advanced', 'bus-network', 'Bus network on a city grid',
      'Polyline routes in their own colours with arrow ends, stops drawn as a scatter series and labelled termini.',
      ['polyline', 'per-line colours', 'arrow symbols', 'scatter overlay', 'labels', 'legend via series names'], (() => {
        const routes = [
          ['Route 1', C.indigo, [[2, 2], [6, 2], [6, 8], [12, 8], [12, 14]]],
          ['Route 2', C.coral, [[1, 11], [5, 11], [9, 5], [15, 5]]],
          ['Route 3', C.teal, [[8, 1], [8, 6], [14, 11], [18, 11]]]];
        const stops = routes.flatMap(([, , pts]) => pts);
        return {
          title: { text: 'Bus network on a city grid', subtext: 'Blocks of 200 m' },
          legend: { top: 8, right: 16 },
          grid: { left: 48, right: 32, top: 80, bottom: 40 },
          xAxis: { type: 'value', min: 0, max: 20, interval: 2, splitLine: { lineStyle: { color: hair } } },
          yAxis: { type: 'value', min: 0, max: 16, interval: 2, splitLine: { lineStyle: { color: hair } } },
          series: [
            ...routes.map(([name, color, pts]) => ({ name, type: 'lines', coordinateSystem: 'cartesian2d', polyline: true, color,
              symbol: ['none', 'arrow'], symbolSize: 10, lineStyle: { width: 4, opacity: 0.9, cap: 'round', join: 'round' }, data: [{ coords: pts }] })),
            { name: 'Stops', type: 'scatter', symbolSize: 9, itemStyle: { color: '#fff', borderColor: '#64748B', borderWidth: 2 }, z: 5, data: stops },
          ],
        };
      })()),
    ex('showcase', 'archipelago-flights', 'Flights of an island airline',
      'Curved routes over a sea grid, line widths by weekly flights, gradient strokes, airport bubbles and rich labels.',
      ['curveness', 'line widths by value', 'gradient strokes', 'scatter airports', 'rich text labels', 'hidden axes'], (() => {
        const ports = { Haven: [10, 30], Gull: [32, 52], Port_Ash: [58, 40], Fern: [80, 64], Tarn: [74, 18], Skerry: [36, 12], Wick: [52, 70] };
        const name = (k) => k.replace('_', ' ');
        const flights = [['Haven', 'Gull', 21], ['Haven', 'Skerry', 9], ['Gull', 'Port_Ash', 18], ['Port_Ash', 'Fern', 12], ['Port_Ash', 'Tarn', 14],
          ['Gull', 'Wick', 7], ['Haven', 'Port_Ash', 24], ['Skerry', 'Tarn', 6], ['Wick', 'Fern', 5]];
        const hubs = { Haven: 54, Port_Ash: 68, Gull: 46 };
        return {
          title: { text: 'Flights of Isles Air', subtext: 'Weekly return flights between the islands', left: 24, top: 16 },
          grid: { left: 24, right: 24, top: 80, bottom: 24 },
          xAxis: { type: 'value', min: 0, max: 90, show: false },
          yAxis: { type: 'value', min: 0, max: 80, show: false },
          series: [
            { type: 'lines', coordinateSystem: 'cartesian2d', zlevel: 1,
              data: flights.map(([a, b, n]) => ({ coords: [ports[a], ports[b]], value: n,
                lineStyle: { width: 1 + n / 4, curveness: 0.25, opacity: 0.8, color: hgrad(C.sky, C.violet) } })) },
            { type: 'scatter', z: 3, zlevel: 2,
              label: { show: true, position: 'right', distance: 10, formatter: '{n|{b}}', rich: { n: { fontSize: 12, fontWeight: 'bold', padding: [2, 6], borderRadius: 6, backgroundColor: 'rgba(128, 128, 128, 0.16)' } } },
              itemStyle: { color: C.amber, borderColor: 'rgba(255, 255, 255, 0.9)', borderWidth: 2, shadowBlur: 10, shadowColor: rgba(C.amber, 0.6) },
              data: Object.entries(ports).map(([k, v]) => ({ name: name(k), value: v, symbolSize: hubs[k] ? hubs[k] / 3 : 10 })) },
          ],
        };
      })()),
  ],
};

export const chord = {
  id: 'chord', title: 'Chord', symbol: 'circle.hexagonpath',
  summary: 'Arcs around a circle joined by ribbons, for flows between groups (new in ECharts 6).',
  examples: [
    ex('simple', 'seed-swaps', 'Seed swaps between gardens',
      'Four gardens and the seed packets they swapped.',
      ['nodes and links', 'legend'], {
        title: { text: 'Seed swaps between gardens' },
        legend: { bottom: 8 },
        series: [{ type: 'chord', radius: ['62%', '70%'], center: ['50%', '52%'], label: { show: true },
          data: ['North', 'East', 'South', 'West'].map((name) => ({ name })),
          links: [['North', 'East', 12], ['East', 'South', 7], ['South', 'West', 10], ['West', 'North', 5], ['North', 'South', 4]].map(([source, target, value]) => ({ source, target, value })) }],
      }),
    ex('advanced', 'club-transfers', 'Members moving between clubs',
      'Six clubs with gradient ribbons, padding between arcs, a minimum arc angle and outside labels.',
      ['gradient ribbons', 'padAngle', 'minAngle', 'outside labels', 'emphasis adjacency', 'clockwise'], (() => {
        const clubs = ['Chess', 'Choir', 'Climbing', 'Cycling', 'Drama', 'Robotics'];
        const r = rng(19); const links = [];
        clubs.forEach((a, i) => clubs.forEach((b, j) => { if (i !== j && r() < 0.5) links.push({ source: a, target: b, value: 2 + Math.round(r() * 14) }); }));
        return {
          title: { text: 'Members moving between clubs', subtext: 'A school year, from club to club' },
          tooltip: { trigger: 'item' },
          series: [{ type: 'chord', radius: ['58%', '64%'], center: ['50%', '56%'], padAngle: 4, minAngle: 8, clockwise: true, startAngle: 90,
            emphasis: { focus: 'adjacency' }, lineStyle: { color: 'gradient', opacity: 0.35 },
            label: { show: true, position: 'outside', fontSize: 13 }, data: clubs.map((name) => ({ name })), links }],
        };
      })()),
    ex('showcase', 'language-exchange', 'A language exchange evening',
      'Conversation pairs between seven languages in the shared palette, with rounded arcs, source-coloured ribbons and rich labels.',
      ['series palette', 'source-coloured ribbons', 'borderRadius', 'rich text labels', 'padAngle', 'legend'], (() => {
        const langs = ['Spanish', 'Japanese', 'German', 'Swahili', 'Portuguese', 'Korean', 'Finnish'];
        const pairs = [[0, 1, 14], [0, 2, 9], [0, 4, 18], [1, 5, 16], [1, 2, 6], [2, 6, 8], [3, 0, 7], [3, 4, 5], [4, 5, 6], [5, 6, 4], [6, 1, 5], [2, 3, 3], [0, 5, 8]];
        return {
          title: { text: 'A language exchange evening', subtext: 'Conversations between learners, by language pair', left: 24, top: 16 },
          legend: { orient: 'vertical', right: 24, top: 'middle', itemGap: 12 },
          series: [{ type: 'chord', radius: ['60%', '68%'], center: ['42%', '56%'], padAngle: 3, color: PALETTE,
            itemStyle: { borderRadius: 4, borderWidth: 0 }, lineStyle: { color: 'source', opacity: 0.4 },
            emphasis: { focus: 'adjacency' },
            label: { show: true, position: 'outside', distance: 10, formatter: '{n|{b}}', rich: { n: { fontSize: 13, fontWeight: 'bold' } } },
            data: langs.map((name) => ({ name })),
            links: pairs.map(([a, b, value]) => ({ source: langs[a], target: langs[b], value })) }],
        };
      })()),
  ],
};

export const matrix = {
  id: 'matrix', title: 'Matrix', symbol: 'tablecells.badge.ellipsis',
  summary: 'A table-like coordinate system with header rows and columns that holds cells, marks or small charts (new in ECharts 6).',
  examples: [
    ex('simple', 'quarterly-heat', 'Visitors by region and quarter',
      'A heatmap placed in matrix cells, with plain row and column headers.',
      ['matrix coordinate', 'heatmap in cells', 'labels', 'visualMap'], {
        title: { text: 'Visitors by region and quarter (k)' },
        matrix: { top: 70, bottom: 30, left: 30, right: 30, x: { data: ['Q1', 'Q2', 'Q3', 'Q4'] }, y: { data: ['Coast', 'Hills', 'City'] } },
        visualMap: { min: 0, max: 60, show: false },
        series: [{ type: 'heatmap', coordinateSystem: 'matrix', label: { show: true },
          data: [['Q1', 'Coast', 12], ['Q2', 'Coast', 38], ['Q3', 'Coast', 58], ['Q4', 'Coast', 15], ['Q1', 'Hills', 8], ['Q2', 'Hills', 22],
            ['Q3', 'Hills', 31], ['Q4', 'Hills', 11], ['Q1', 'City', 40], ['Q2', 'City', 35], ['Q3', 'City', 29], ['Q4', 'City', 44]] }],
      }),
    ex('advanced', 'clinic-rota', 'A volunteer rota',
      'Nested column headers for weeks and days, row headers, text cells in the body and a corner label.',
      ['nested headers', 'body text cells', 'corner cell', 'cell styles', 'header styles'], (() => {
        const people = ['Asha', 'Bruno', 'Chen', 'Dara'];
        const shifts = [['W1', 'Mon', 'Asha', 'Early'], ['W1', 'Wed', 'Bruno', 'Late'], ['W1', 'Fri', 'Chen', 'Early'], ['W1', 'Mon', 'Dara', 'Late'],
          ['W2', 'Mon', 'Bruno', 'Early'], ['W2', 'Wed', 'Asha', 'Late'], ['W2', 'Fri', 'Dara', 'Early'], ['W2', 'Wed', 'Chen', 'Early'],
          ['W3', 'Mon', 'Chen', 'Late'], ['W3', 'Fri', 'Asha', 'Early'], ['W3', 'Wed', 'Dara', 'Late'], ['W3', 'Fri', 'Bruno', 'Late']];
        const col = (w, d) => `${w} ${d}`;
        return {
          title: { text: 'Repair café volunteer rota', subtext: 'Three weeks, early and late shifts' },
          matrix: {
            top: 80, bottom: 24, left: 24, right: 24,
            x: { data: ['W1', 'W2', 'W3'].map((w) => ({ value: `Week ${w.slice(1)}`, children: ['Mon', 'Wed', 'Fri'].map((d) => col(w, d)) })),
              label: { fontWeight: 'bold' } },
            y: { data: people },
            corner: { data: [{ coord: [-1, -1], value: 'Volunteer' }], label: { color: '#94A3B8' } },
            body: { data: shifts.map(([w, d, p, s]) => ({ coord: [col(w, d), p], value: s,
              itemStyle: { color: s === 'Early' ? C.teal : C.indigo }, label: { color: '#fff', fontWeight: 'bold' } })) },
          },
        };
      })()),
    ex('showcase', 'recycling-mix', 'Recycling mix by district and season',
      'Small donut charts placed in matrix cells with nested headers, a shared palette and a legend.',
      ['charts in cells', 'coord placement', 'nested headers', 'series palette', 'shared legend', 'header styling'], (() => {
        const districts = ['Old Town', 'Riverside', 'Uplands'];
        const seasons = [['Cold', ['Winter', 'Spring']], ['Warm', ['Summer', 'Autumn']]];
        const kinds = ['Paper', 'Glass', 'Plastic', 'Food'];
        const r = rng(71);
        const series = [];
        districts.forEach((d) => seasons.forEach(([, ss]) => ss.forEach((s) => series.push({
          type: 'pie', coordinateSystem: 'matrix', coord: [s, d], radius: ['48%', '86%'], padAngle: 2, color: [C.indigo, C.teal, C.coral, C.amber],
          itemStyle: { borderRadius: 3 }, label: { show: false },
          data: kinds.map((name, i) => ({ name, value: Math.round([30, 18, 22, 20][i] * (0.6 + r() * 0.8)) })) }))));
        return {
          title: { text: 'Recycling mix by district and season', subtext: 'Share of collected tonnes', left: 24, top: 16 },
          legend: { right: 24, top: 24, data: kinds },
          matrix: {
            top: 90, bottom: 24, left: 24, right: 24,
            x: { data: seasons.map(([g, ss]) => ({ value: g, children: ss })), label: { fontWeight: 'bold' } },
            y: { data: districts, label: { fontWeight: 'bold' } },
            backgroundStyle: { borderColor: 'rgba(128, 128, 128, 0.35)' },
            body: { itemStyle: { borderColor: 'rgba(128, 128, 128, 0.2)' } },
          },
          series,
        };
      })(), { size: [760, 560] }),
  ],
};
