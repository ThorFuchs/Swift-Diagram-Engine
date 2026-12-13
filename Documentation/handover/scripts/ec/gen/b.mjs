import { C, D, PALETTE, vgrad, hgrad, rgba, rng, round, months, days, hair, ex } from './common.mjs';

export const radar = {
  id: 'radar', title: 'Radar', symbol: 'hexagon',
  summary: 'Several measures on spokes around a centre, for comparing profiles.',
  examples: [
    ex('simple', 'hiking-boot', 'Hiking boot review',
      'One profile over five indicators.',
      ['indicators', 'single series'], {
        title: { text: 'Hiking boot review' },
        radar: { indicator: [{ name: 'Grip', max: 10 }, { name: 'Comfort', max: 10 }, { name: 'Weight', max: 10 }, { name: 'Waterproofing', max: 10 }, { name: 'Durability', max: 10 }] },
        series: [{ type: 'radar', data: [{ name: 'Trailmaster', value: [8, 7, 5, 9, 8] }] }],
      }),
    ex('advanced', 'coffee-cupping', 'Coffee cupping scores',
      'Three filled profiles on a circular radar with split areas, a legend and point labels on one series.',
      ['multiple series', 'circle shape', 'splitArea', 'areaStyle', 'legend', 'labels'], {
        title: { text: 'Coffee cupping scores', subtext: 'Panel average, three single-origin lots' },
        legend: { bottom: 8 },
        radar: { shape: 'circle', radius: '62%', center: ['50%', '54%'], splitNumber: 4,
          indicator: ['Aroma', 'Acidity', 'Body', 'Sweetness', 'Finish', 'Balance'].map((name) => ({ name, max: 10 })) },
        series: [{ type: 'radar', areaStyle: { opacity: 0.18 }, symbolSize: 5, data: [
          { name: 'Highland washed', value: [8.5, 8.8, 6.2, 7.4, 8.0, 8.1], label: { show: true } },
          { name: 'Valley natural', value: [8.9, 6.5, 8.1, 8.7, 7.6, 7.8] },
          { name: 'Coastal honey', value: [7.2, 7.4, 7.6, 8.2, 7.1, 8.6] }] }],
      }),
    ex('showcase', 'exoplanet-habitability', 'Habitability of three exoplanets',
      'Two radar components side by side with gradient fills, rich-text spoke names and a polygon grid in the shared palette.',
      ['two radar components', 'radial gradient fill', 'rich text axis names', 'polygon shape', 'series palette'], (() => {
        const indicator = ['Water', 'Warmth', 'Gravity', 'Air', 'Magnetism', 'Calm star'].map((name) => ({ name, max: 100 }));
        const radial = (c) => ({ type: 'radial', x: 0.5, y: 0.5, r: 0.7, colorStops: [{ offset: 0, color: rgba(c, 0.05) }, { offset: 1, color: rgba(c, 0.55) }] });
        const axisName = { formatter: '{n|{value}}', rich: { n: { fontSize: 12, padding: [2, 6], borderRadius: 8, backgroundColor: 'rgba(128, 128, 128, 0.14)' } } };
        const common = { indicator, radius: '50%', splitNumber: 5, axisName, splitLine: { lineStyle: { color: hair } },
          splitArea: { areaStyle: { color: ['rgba(128, 128, 128, 0.02)', 'rgba(128, 128, 128, 0.07)'] } }, axisLine: { lineStyle: { color: hair } } };
        return {
          title: [{ text: 'Habitability of three exoplanets', subtext: 'Survey scores from 0 to 100', left: 24, top: 16 },
            { text: 'Ocean world Thessaly b', left: '26%', top: '90%', textAlign: 'center', textStyle: { fontSize: 13, color: C.teal } },
            { text: 'Rocky worlds Orrin c and d', left: '74%', top: '90%', textAlign: 'center', textStyle: { fontSize: 13, color: C.violet } }],
          legend: { right: 24, top: 24, data: ['Orrin c', 'Orrin d'] },
          radar: [{ ...common, center: ['26%', '54%'] }, { ...common, center: ['74%', '54%'] }],
          series: [
            { type: 'radar', radarIndex: 0, color: C.teal, symbol: 'circle', symbolSize: 6, lineStyle: { width: 2.5 },
              data: [{ name: 'Thessaly b', value: [86, 72, 64, 58, 80, 91], areaStyle: { color: radial(C.teal) } }] },
            { type: 'radar', radarIndex: 1, symbol: 'none', lineStyle: { width: 2.5 }, data: [
              { name: 'Orrin c', value: [41, 88, 79, 70, 35, 66], itemStyle: { color: C.violet }, areaStyle: { color: radial(C.violet) } },
              { name: 'Orrin d', value: [62, 45, 92, 38, 72, 66], itemStyle: { color: C.coral }, lineStyle: { type: 'dashed' }, areaStyle: { color: radial(C.coral) } }] },
          ],
        };
      })()),
  ],
};

const rh = rng(5);
const tickets = [];
for (let d = 0; d < 7; d++) for (let h = 0; h < 24; h++) {
  const work = h >= 8 && h <= 18 ? 1 : 0.25;
  const weekend = d >= 5 ? 0.45 : 1;
  const lunch = h === 12 || h === 13 ? 0.7 : 1;
  tickets.push([h, d, Math.round((4 + 26 * work * weekend * lunch + (h === 9 ? 10 : 0)) * (0.75 + rh() * 0.5))]);
}
const metrics = ['Moisture', 'pH', 'Nitrogen', 'Organic matter', 'Earthworms', 'Yield'];
const corr = [
  [1, -0.12, 0.34, 0.58, 0.71, 0.62], [-0.12, 1, -0.41, -0.22, -0.35, -0.18], [0.34, -0.41, 1, 0.46, 0.29, 0.77],
  [0.58, -0.22, 0.46, 1, 0.66, 0.55], [0.71, -0.35, 0.29, 0.66, 1, 0.49], [0.62, -0.18, 0.77, 0.55, 0.49, 1]];

export const heatmap = {
  id: 'heatmap', title: 'Heatmap', symbol: 'square.grid.3x3.fill',
  summary: 'A grid of cells coloured by value on two category axes.',
  examples: [
    ex('simple', 'meeting-load', 'Meeting load',
      'Twelve cells on two category axes, coloured by a visual map.',
      ['category axes', 'visualMap', 'labels'], {
        title: { text: 'Meetings per slot' },
        xAxis: { type: 'category', data: ['Mon', 'Tue', 'Wed', 'Thu'] },
        yAxis: { type: 'category', data: ['Afternoon', 'Midday', 'Morning'] },
        visualMap: { min: 0, max: 6, show: false },
        series: [{ type: 'heatmap', label: { show: true }, data: [[0, 0, 2], [1, 0, 4], [2, 0, 1], [3, 0, 5], [0, 1, 1], [1, 1, 3], [2, 1, 0], [3, 1, 2], [0, 2, 6], [1, 2, 2], [2, 2, 3], [3, 2, 4]] }],
      }),
    ex('advanced', 'support-tickets', 'Support tickets by hour',
      'A week of hourly counts in 168 cells with a horizontal continuous visual map and split areas.',
      ['168 cells', 'visualMap continuous', 'calculable handles', 'splitArea', 'tooltip position'], {
        title: { text: 'Support tickets by hour', subtext: 'Average of the last eight weeks' },
        tooltip: { position: 'top' },
        grid: { left: 56, right: 24, top: 80, bottom: 100 },
        xAxis: { type: 'category', data: Array.from({ length: 24 }, (_, h) => `${h}`), splitArea: { show: true }, name: 'Hour', nameLocation: 'middle', nameGap: 26 },
        yAxis: { type: 'category', data: days, inverse: true, splitArea: { show: true } },
        visualMap: { min: 0, max: 40, calculable: true, orient: 'horizontal', left: 'center', bottom: 8 },
        series: [{ name: 'Tickets', type: 'heatmap', data: tickets, itemStyle: { borderWidth: 1, borderColor: 'rgba(128, 128, 128, 0.15)' } }],
      }),
    ex('showcase', 'soil-correlation', 'Soil metrics correlation',
      'A triangular correlation matrix with a diverging coral-to-indigo scale, rounded cells and value labels.',
      ['diverging visualMap', 'rounded cells', 'label formatter', 'inverse axis', 'piecewise legend'], {
        title: { text: 'What travels with yield?', subtext: 'Correlation between soil measurements across 64 garden plots', left: 24, top: 16 },
        tooltip: { position: 'top' },
        grid: { left: 120, right: 140, top: 96, bottom: 72 },
        xAxis: { type: 'category', data: metrics, axisLine: { show: false }, axisTick: { show: false }, axisLabel: { interval: 0, rotate: 24 } },
        yAxis: { type: 'category', data: metrics, inverse: true, axisLine: { show: false }, axisTick: { show: false } },
        visualMap: { type: 'piecewise', right: 16, top: 'middle', precision: 1, itemGap: 6, itemSymbol: 'roundRect',
          pieces: [{ min: 0.6, color: C.indigo, label: '0.6 to 1' }, { min: 0.3, max: 0.6, color: '#8A84F0', label: '0.3 to 0.6' },
            { min: -0.3, max: 0.3, color: '#94A3B8', label: '−0.3 to 0.3' }, { min: -0.6, max: -0.3, color: C.coral, label: '−0.6 to −0.3' }] },
        series: [{
          type: 'heatmap',
          itemStyle: { borderRadius: 6, borderWidth: 3, borderColor: 'rgba(0, 0, 0, 0)' },
          label: { show: true, fontSize: 12, fontWeight: 'bold', color: '#fff', textBorderColor: 'rgba(30, 27, 75, 0.45)', textBorderWidth: 2 },
          data: corr.flatMap((row, y) => row.flatMap((v, x) => (x <= y ? [[x, y, v]] : []))),
        }],
      }),
  ],
};

export const gauge = {
  id: 'gauge', title: 'Gauge', symbol: 'gauge.with.dots.needle.67percent',
  summary: 'A dial with a pointer or progress arc for one value against a scale.',
  examples: [
    ex('simple', 'battery', 'Battery charge',
      'One gauge with a pointer and a detail value.',
      ['pointer', 'detail formatter'], {
        series: [{ type: 'gauge', detail: { formatter: '{value}%' }, data: [{ value: 72, name: 'Battery' }] }],
      }, { size: [600, 400] }),
    ex('advanced', 'greenhouse-climate', 'Greenhouse climate',
      'Three gauges with different ranges, a progress arc, a coloured band axis and a compact ring.',
      ['multiple gauges', 'progress arc', 'axisLine bands', 'startAngle and endAngle', 'split number'], {
        title: { text: 'Greenhouse climate', subtext: 'Live readings, bay 3' },
        series: [
          { type: 'gauge', center: ['18%', '58%'], radius: '40%', min: 0, max: 40, splitNumber: 4, progress: { show: true, width: 10 },
            axisLine: { lineStyle: { width: 10 } }, axisLabel: { distance: 16 }, pointer: { width: 4 },
            detail: { formatter: '{value} °C', fontSize: 18, offsetCenter: [0, '70%'] }, title: { offsetCenter: [0, '100%'] },
            data: [{ value: 24, name: 'Temperature' }] },
          { type: 'gauge', center: ['50%', '58%'], radius: '40%', min: 0, max: 100, splitNumber: 5,
            axisLine: { lineStyle: { width: 12, color: [[0.4, C.coral], [0.8, C.teal], [1, C.sky]] } },
            pointer: { itemStyle: { color: 'auto' } }, detail: { formatter: '{value}%', fontSize: 18, offsetCenter: [0, '70%'], color: 'inherit' },
            title: { offsetCenter: [0, '100%'] }, data: [{ value: 66, name: 'Humidity' }] },
          { type: 'gauge', center: ['82%', '58%'], radius: '34%', startAngle: 90, endAngle: -270, min: 0, max: 1500,
            pointer: { show: false }, progress: { show: true, roundCap: true, width: 14 }, axisLine: { lineStyle: { width: 14 } },
            splitLine: { show: false }, axisTick: { show: false }, axisLabel: { show: false },
            detail: { formatter: '{value}', fontSize: 22, offsetCenter: [0, '-5%'] }, title: { offsetCenter: [0, '30%'] },
            data: [{ value: 940, name: 'CO₂ ppm' }] },
        ],
      }),
    ex('showcase', 'e-bike-dashboard', 'E-bike dashboard',
      'A speedometer with a gradient progress arc, a rich-text readout and an inner battery arc in the shared palette.',
      ['gradient progress', 'roundCap', 'rich text detail', 'two gauges layered', 'custom ticks', 'hidden pointer'], {
        series: [
          { type: 'gauge', startAngle: 215, endAngle: -35, min: 0, max: 45, splitNumber: 9, radius: '86%', center: ['50%', '56%'],
            progress: { show: true, width: 18, roundCap: true, itemStyle: { color: hgrad(C.teal, C.indigo) } },
            axisLine: { roundCap: true, lineStyle: { width: 18, color: [[1, 'rgba(128, 128, 128, 0.16)']] } },
            pointer: { show: false },
            axisTick: { distance: -30, length: 6, lineStyle: { color: 'rgba(128, 128, 128, 0.6)', width: 1 } },
            splitLine: { distance: -34, length: 12, lineStyle: { color: 'rgba(128, 128, 128, 0.8)', width: 2 } },
            axisLabel: { distance: 4, fontSize: 12 },
            title: { show: false },
            detail: { offsetCenter: [0, '0%'], formatter: '{v|{value}}{u| km/h}\n{s|Assist: Tour}',
              rich: { v: { fontSize: 40, fontWeight: 'bold' }, u: { fontSize: 14, padding: [0, 0, 8, 0] }, s: { fontSize: 13, color: C.teal, padding: [6, 0, 0, 0] } } },
            data: [{ value: 27 }] },
          { type: 'gauge', startAngle: 215, endAngle: -35, min: 0, max: 100, radius: '62%', center: ['50%', '56%'],
            progress: { show: true, width: 6, roundCap: true, itemStyle: { color: hgrad(C.coral, C.amber) } },
            axisLine: { roundCap: true, lineStyle: { width: 6, color: [[1, 'rgba(128, 128, 128, 0.12)']] } },
            pointer: { show: false }, axisTick: { show: false }, splitLine: { show: false }, axisLabel: { show: false },
            title: { offsetCenter: [0, '92%'], fontSize: 13, color: C.amber },
            detail: { show: false }, data: [{ value: 64, name: 'Battery 64%' }] },
        ],
      }, { size: [600, 480] }),
  ],
};

export const funnel = {
  id: 'funnel', title: 'Funnel', symbol: 'line.3.horizontal.decrease',
  summary: 'Stages that narrow from top to bottom, for conversion and pipelines.',
  examples: [
    ex('simple', 'recipe-signups', 'Recipe app sign-ups',
      'Five stages sorted from largest to smallest.',
      ['sorted stages', 'legend'], {
        title: { text: 'Recipe app sign-ups' },
        legend: { bottom: 8 },
        series: [{ type: 'funnel', top: 60, bottom: 50, data: [
          { name: 'Visited', value: 100 }, { name: 'Browsed recipes', value: 72 }, { name: 'Saved a recipe', value: 45 },
          { name: 'Created account', value: 24 }, { name: 'Subscribed', value: 9 }] }],
      }),
    ex('advanced', 'shelter-adoptions', 'Shelter adoptions, this year and last',
      'Two funnels side by side, one ascending, with gaps, inside and outside labels and percentage formatting.',
      ['two funnels', 'sort ascending', 'gap', 'label positions', 'label formatter', 'funnelAlign'], (() => {
        const stages = ['Enquiries', 'Applications', 'Home visits', 'Trial stays', 'Adoptions'];
        return {
          title: [{ text: 'Shelter adoptions', subtext: 'Share of enquiries reaching each stage', left: 16 },
            { text: 'Last year', left: '27%', top: 72, textAlign: 'center', textStyle: { fontSize: 13 } },
            { text: 'This year', left: '73%', top: 72, textAlign: 'center', textStyle: { fontSize: 13 } }],
          tooltip: { trigger: 'item', formatter: '{a}<br/>{b}: {c}%' },
          legend: { bottom: 8, data: stages },
          series: [
            { name: 'Last year', type: 'funnel', left: '6%', width: '42%', top: 100, bottom: 60, gap: 3, funnelAlign: 'right',
              label: { position: 'left', formatter: '{c}%' }, data: [100, 61, 38, 25, 18].map((value, i) => ({ name: stages[i], value })) },
            { name: 'This year', type: 'funnel', left: '52%', width: '42%', top: 100, bottom: 60, gap: 3, funnelAlign: 'left',
              label: { position: 'inside', formatter: '{c}%', color: '#fff', fontWeight: 'bold', textBorderColor: 'rgba(0, 0, 0, 0.35)', textBorderWidth: 2 }, data: [100, 68, 49, 36, 29].map((value, i) => ({ name: stages[i], value })) },
          ],
        };
      })()),
    ex('showcase', 'talk-proposals', 'Conference talk proposals',
      'An expected funnel drawn as a dashed outline behind the actual one, with gradient stages and rich labels.',
      ['overlaid funnels', 'gradient stages', 'rich text labels', 'dashed outline', 'series palette'], (() => {
        const stages = ['Submitted', 'Complete', 'Shortlisted', 'Reviewed twice', 'Accepted'];
        const actual = [480, 412, 196, 120, 48];
        const expected = [480, 430, 240, 150, 60];
        const cols = [C.indigo, C.violet, C.sky, C.teal, C.amber];
        return {
          title: { text: 'Conference talk proposals', subtext: 'Actual pipeline inside the planned one (dashed)', left: 24, top: 16 },
          series: [
            { name: 'Planned', type: 'funnel', left: '28%', width: '56%', top: 92, bottom: 24, gap: 6, sort: 'none',
              label: { position: 'right', formatter: '{p|plan {c}}', rich: { p: { fontSize: 11, opacity: 0.65 } } }, labelLine: { show: false },
              itemStyle: { color: 'rgba(0, 0, 0, 0)', borderColor: 'rgba(128, 128, 128, 0.6)', borderType: 'dashed', borderWidth: 1.5 },
              data: expected.map((value, i) => ({ name: stages[i], value })) },
            { name: 'Actual', type: 'funnel', left: '32.5%', width: '47%', top: 98, bottom: 30, gap: 18, sort: 'none', z: 3,
              maxSize: '100%', max: 480,
              label: { position: 'left', distance: 40, formatter: '{n|{b}}  {v|{c}}', rich: { n: { fontSize: 13 }, v: { fontSize: 15, fontWeight: 'bold' } } }, labelLine: { show: false },
              itemStyle: { borderWidth: 0 },
              data: actual.map((value, i) => ({ name: stages[i], value, itemStyle: { color: hgrad(cols[i], rgba(cols[i], 0.7)) } })) },
          ],
        };
      })()),
  ],
};

// Candlesticks from a seeded random walk.
function ohlc(seed, n, start) {
  const r = rng(seed); let close = start; const out = [];
  for (let i = 0; i < n; i++) {
    const open = round(close + (r() - 0.5) * 1.2, 2);
    close = round(open + (r() - 0.47) * 3.2, 2);
    const high = round(Math.max(open, close) + r() * 1.4, 2);
    const low = round(Math.min(open, close) - r() * 1.4, 2);
    out.push([open, close, low, high, Math.round(800 + r() * 2400)]);
  }
  return out;
}
function dates(n, y = 2026, m = 2, d = 2) {
  const out = []; const t = new Date(Date.UTC(y, m - 1, d));
  while (out.length < n) { const wd = t.getUTCDay(); if (wd !== 0 && wd !== 6) out.push(t.toISOString().slice(0, 10)); t.setUTCDate(t.getUTCDate() + 1); }
  return out;
}
const ma = (rows, n) => rows.map((_, i) => (i < n - 1 ? '-' : round(rows.slice(i - n + 1, i + 1).reduce((s, r) => s + r[1], 0) / n, 2)));

export const candlestick = {
  id: 'candlestick', title: 'Candlestick', symbol: 'chart.bar.xaxis',
  summary: 'Open, close, low and high per period, for prices that move within a day.',
  examples: [
    ex('simple', 'saffron-market', 'Saffron at the spice market',
      'Eight candlesticks of open, close, low and high.',
      ['OHLC data', 'category axis'], {
        title: { text: 'Saffron price per gram' },
        xAxis: { type: 'category', data: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Mon', 'Tue', 'Wed'] },
        yAxis: { type: 'value', scale: true },
        series: [{ type: 'candlestick', data: [[9.2, 9.6, 9.0, 9.8], [9.6, 9.4, 9.1, 9.9], [9.4, 10.1, 9.3, 10.3], [10.1, 10.6, 9.9, 10.8], [10.6, 10.2, 10.0, 10.9], [10.2, 10.4, 9.8, 10.7], [10.4, 11.0, 10.3, 11.2], [11.0, 10.8, 10.5, 11.3]] }],
      }),
    ex('advanced', 'tea-coop-shares', 'Tea co-op share price',
      'Sixty sessions of candlesticks with 5- and 20-day moving averages, a slider data zoom and a cross axis pointer.',
      ['moving averages', 'dataZoom slider', 'inside zoom', 'axisPointer cross', 'scale axis'], (() => {
        const rows = ohlc(21, 60, 24);
        return {
          title: { text: 'Sunleaf tea co-op shares', subtext: 'Daily, spring 2026' },
          tooltip: { trigger: 'axis', axisPointer: { type: 'cross' } },
          legend: { top: 8, right: 16, data: ['Daily', 'MA5', 'MA20'] },
          grid: { left: 56, right: 24, top: 80, bottom: 72 },
          xAxis: { type: 'category', data: dates(60), boundaryGap: true, axisLine: { onZero: false } },
          yAxis: { type: 'value', scale: true, splitArea: { show: true } },
          dataZoom: [{ type: 'inside', start: 30, end: 100 }, { type: 'slider', start: 30, end: 100, bottom: 16, height: 22 }],
          series: [
            { name: 'Daily', type: 'candlestick', data: rows.map((r) => r.slice(0, 4)) },
            { name: 'MA5', type: 'line', data: ma(rows, 5), smooth: true, showSymbol: false, lineStyle: { width: 1.5 } },
            { name: 'MA20', type: 'line', data: ma(rows, 20), smooth: true, showSymbol: false, lineStyle: { width: 1.5 } },
          ],
        };
      })()),
    ex('showcase', 'orchard-index', 'Orchard futures with volume',
      'Teal and rose candles over a volume panel on a second grid, with high and low mark points and a resistance line.',
      ['two grids', 'custom up/down colours', 'volume bars coloured by direction', 'markPoint', 'markLine', 'visualMap pieces'], (() => {
        const rows = ohlc(8, 48, 52);
        const x = dates(48, 2026, 9, 1);
        return {
          title: { text: 'Orchard fruit index', subtext: 'Daily candles and traded lots', left: 24, top: 12 },
          tooltip: { trigger: 'axis', axisPointer: { type: 'cross' } },
          visualMap: { show: false, seriesIndex: 1, dimension: 2, pieces: [{ value: 1, color: C.teal }, { value: -1, color: C.rose }] },
          grid: [{ left: 64, right: 32, top: 80, height: '52%' }, { left: 64, right: 32, top: '76%', height: '14%' }],
          xAxis: [{ type: 'category', data: x, axisLabel: { show: false }, axisTick: { show: false }, axisLine: { lineStyle: { color: hair } } },
            { type: 'category', gridIndex: 1, data: x, axisTick: { show: false }, axisLabel: { formatter: '{value}' } }],
          yAxis: [{ type: 'value', scale: true, splitLine: { lineStyle: { type: 'dashed', color: hair } } },
            { type: 'value', gridIndex: 1, splitNumber: 2, axisLabel: { show: false }, splitLine: { show: false } }],
          series: [
            { name: 'Index', type: 'candlestick', data: rows.map((r) => r.slice(0, 4)), barMaxWidth: 10,
              itemStyle: { color: C.teal, color0: C.rose, borderColor: C.teal, borderColor0: C.rose },
              markPoint: { symbol: 'roundRect', symbolSize: [56, 22], label: { color: '#fff', fontSize: 11, fontWeight: 'bold' },
                data: [{ name: 'High', type: 'max', valueDim: 'highest', symbolOffset: [0, -16], itemStyle: { color: C.teal } },
                  { name: 'Low', type: 'min', valueDim: 'lowest', symbolOffset: [0, 16], itemStyle: { color: C.rose } }] },
              markLine: { symbol: 'none', lineStyle: { color: C.amber, type: [6, 4], width: 1.5 },
                label: { formatter: 'Resistance {c}', position: 'insideStartTop', color: C.amber }, data: [{ yAxis: round(Math.max(...rows.map((r) => r[3])) - 1.5, 1) }] } },
            { name: 'Lots', type: 'bar', xAxisIndex: 1, yAxisIndex: 1, barMaxWidth: 10, itemStyle: { borderRadius: [2, 2, 0, 0] },
              data: rows.map((r, i) => [i, r[4], r[1] >= r[0] ? 1 : -1]) },
          ],
        };
      })(), { size: [760, 520] }),
  ],
};

const rb = rng(17);
const sample = (mean, sd, n) => Array.from({ length: n }, () => {
  const u = rb() || 1e-9, v = rb(); return round(mean + sd * Math.sqrt(-2 * Math.log(u)) * Math.cos(2 * Math.PI * v), 1);
});
export const boxplot = {
  id: 'boxplot', title: 'Box plot', symbol: 'square.split.1x2',
  summary: 'Distributions as median, quartiles and whiskers, for comparing spread.',
  examples: [
    ex('simple', 'commute-times', 'Commute time by mode',
      'Four boxes from precomputed minimum, quartiles and maximum.',
      ['precomputed statistics', 'category axis', 'transparent boxes'], {
        title: { text: 'Commute time by mode (minutes)' },
        xAxis: { type: 'category', data: ['Walk', 'Bike', 'Bus', 'Train'] },
        yAxis: { type: 'value' },
        series: [{ type: 'boxplot', itemStyle: { color: 'transparent' }, data: [[8, 12, 16, 22, 31], [9, 13, 17, 20, 27], [14, 22, 28, 35, 52], [18, 24, 29, 33, 41]] }],
      }),
    ex('advanced', 'sourdough-rise', 'Sourdough rise time by flour',
      'Raw measurements go through the boxplot transform; outliers come out as a second dataset drawn as a scatter series.',
      ['boxplot transform', 'fromTransformResult', 'outliers', 'horizontal layout', 'label-only axis'], (() => {
        const flours = ['Rye', 'Spelt', 'Whole wheat', 'Strong white', 'Einkorn'];
        const means = [5.2, 4.4, 4.8, 3.9, 6.1];
        const rows = means.map((m, i) => [...sample(m, 0.5 + i * 0.08, 18), ...(i === 1 ? [7.4] : []), ...(i === 3 ? [1.6, 6.9] : [])]);
        return {
          title: { text: 'Sourdough rise time by flour', subtext: 'Hours to double, 18 bakes each' },
          tooltip: { trigger: 'item' },
          dataset: [{ source: rows }, { transform: { type: 'boxplot' } }, { fromDatasetIndex: 1, fromTransformResult: 1 }],
          grid: { left: 100, right: 40, top: 80, bottom: 48 },
          // The transform names its rows 0, 1, 2…; a second category axis with the same count carries the flour names.
          yAxis: [{ type: 'category', show: false }, { type: 'category', data: flours, position: 'left', axisTick: { show: false } }],
          xAxis: { type: 'value', name: 'hours', min: 0, splitArea: { show: true } },
          series: [{ name: 'Rise time', type: 'boxplot', datasetIndex: 1, itemStyle: { color: 'rgba(128, 128, 128, 0.12)' }, encode: { y: 0, x: [1, 2, 3, 4, 5] } },
            { name: 'Outlier', type: 'scatter', datasetIndex: 2, symbolSize: 9, encode: { y: 0, x: 1 } }],
        };
      })()),
    ex('showcase', 'sleep-by-age', 'Sleep on weekdays and weekends',
      'Grouped box plots for two conditions in the shared palette, with a recommended-range mark area and a legend.',
      ['grouped boxes', 'series colours', 'markArea', 'boxWidth', 'legend', 'dashed split lines'], (() => {
        const groups = ['18–24', '25–34', '35–49', '50–64', '65+'];
        const stats = (m, s) => { const v = sample(m, s, 40).sort((a, b) => a - b); const q = (p) => v[Math.round(p * (v.length - 1))]; return [q(0.03), q(0.25), q(0.5), q(0.75), q(0.97)]; };
        return {
          title: { text: 'Sleep on weekdays and weekends', subtext: 'Hours per night by age group, sleep diary study', left: 24, top: 16 },
          tooltip: { trigger: 'item' },
          legend: { right: 24, top: 24 },
          grid: { left: 56, right: 32, top: 96, bottom: 48 },
          xAxis: { type: 'category', data: groups, axisTick: { show: false } },
          yAxis: { type: 'value', min: 4, max: 11, name: 'hours', splitLine: { lineStyle: { type: 'dashed', color: hair } } },
          series: [
            { name: 'Weekdays', type: 'boxplot', boxWidth: [10, 28], color: C.indigo,
              itemStyle: { color: rgba(C.indigo, 0.18), borderColor: C.indigo, borderWidth: 2 },
              data: [[7.0, 0.9], [6.8, 0.8], [6.6, 0.7], [6.7, 0.8], [7.1, 0.9]].map(([m, s]) => stats(m, s)),
              markArea: { silent: true, itemStyle: { color: rgba(C.teal, 0.1) }, label: { color: C.teal, position: 'insideTopLeft' },
                data: [[{ name: 'Recommended 7–9 h', yAxis: 7 }, { yAxis: 9 }]] } },
            { name: 'Weekends', type: 'boxplot', boxWidth: [10, 28], color: C.coral,
              itemStyle: { color: rgba(C.coral, 0.2), borderColor: C.coral, borderWidth: 2 },
              data: [[8.6, 1.1], [8.0, 1.0], [7.5, 0.9], [7.3, 0.8], [7.2, 0.9]].map(([m, s]) => stats(m, s)) },
          ],
        };
      })()),
  ],
};

export const treemap = {
  id: 'treemap', title: 'Treemap', symbol: 'square.grid.2x2.fill',
  summary: 'Nested rectangles sized by value, for hierarchies and shares.',
  examples: [
    ex('simple', 'pantry-stock', 'Pantry stock',
      'Six rectangles sized by weight.',
      ['flat data', 'labels'], {
        title: { text: 'Pantry stock (kg)' },
        series: [{ type: 'treemap', top: 50, roam: false, nodeClick: false, breadcrumb: { show: false }, data: [
          { name: 'Flour', value: 6 }, { name: 'Rice', value: 4 }, { name: 'Oats', value: 2.5 }, { name: 'Lentils', value: 1.5 },
          { name: 'Sugar', value: 1.2 }, { name: 'Coffee', value: 0.8 }] }],
      }),
    ex('advanced', 'project-disk-usage', 'Disk usage of a project folder',
      'Two levels with upper labels as group headers, per-level borders and gaps, and shaded children.',
      ['nested levels', 'upperLabel', 'levels styling', 'colorSaturation', 'borders and gaps'], {
        title: { text: 'Disk usage of a project folder', subtext: 'Megabytes' },
        series: [{
          type: 'treemap', top: 70, bottom: 40, roam: false, nodeClick: false,
          upperLabel: { show: true, height: 22, color: '#fff' }, breadcrumb: { show: false },
          levels: [
            { itemStyle: { borderWidth: 3, gapWidth: 2, borderColor: '#64748B' } },
            { colorSaturation: [0.35, 0.6], itemStyle: { gapWidth: 1, borderColorSaturation: 0.6 } },
          ],
          data: [
            { name: 'assets', children: [{ name: 'images', value: 420 }, { name: 'audio', value: 260 }, { name: 'fonts', value: 48 }] },
            { name: 'build', children: [{ name: 'debug', value: 310 }, { name: 'release', value: 190 }] },
            { name: 'src', children: [{ name: 'core', value: 36 }, { name: 'ui', value: 28 }, { name: 'net', value: 12 }, { name: 'tests', value: 22 }] },
            { name: 'docs', children: [{ name: 'guides', value: 18 }, { name: 'api', value: 30 }] },
            { name: 'vendor', children: [{ name: 'parser', value: 64 }, { name: 'crypto', value: 40 }, { name: 'zip', value: 22 }] },
          ],
        }],
      }),
    ex('showcase', 'museum-collection', 'A museum collection by gallery',
      'Rounded tiles in the shared palette with soft-to-strong shading per gallery, rich two-line labels and generous gaps.',
      ['level palette', 'colorAlpha', 'rich text labels', 'borderRadius', 'upperLabel', 'gapWidth'], {
        title: { text: 'A museum collection by gallery', subtext: 'Objects on display, Harbourside Museum of Making', left: 24, top: 16 },
        series: [{
          type: 'treemap', top: 84, left: 24, right: 24, bottom: 24, roam: false, nodeClick: false, breadcrumb: { show: false },
          upperLabel: { show: true, height: 26, formatter: '{b}', color: '#fff', fontWeight: 'bold', fontSize: 13, padding: [0, 8] },
          label: { formatter: '{n|{b}}\n{v|{c}}', rich: { n: { fontSize: 13, lineHeight: 18, color: '#fff' }, v: { fontSize: 20, lineHeight: 26, fontWeight: 'bold', color: '#fff' } }, position: 'insideTopLeft', padding: 8 },
          levels: [
            { color: PALETTE, upperLabel: { show: false }, itemStyle: { gapWidth: 8, borderWidth: 0, borderColor: 'rgba(0, 0, 0, 0)', color: 'rgba(0, 0, 0, 0)' } },
            { colorAlpha: [0.55, 0.95], itemStyle: { borderWidth: 4, gapWidth: 3, borderRadius: 10 } },
            { itemStyle: { borderRadius: 6, borderWidth: 0 } },
          ],
          data: [
            { name: 'Textiles', children: [{ name: 'Weaving', value: 340 }, { name: 'Embroidery', value: 210 }, { name: 'Dyes', value: 95 }] },
            { name: 'Clocks', children: [{ name: 'Pendulum', value: 180 }, { name: 'Pocket', value: 150 }, { name: 'Marine', value: 60 }] },
            { name: 'Ceramics', children: [{ name: 'Glazes', value: 260 }, { name: 'Tiles', value: 120 }] },
            { name: 'Maps & globes', children: [{ name: 'Charts', value: 140 }, { name: 'Globes', value: 70 }] },
            { name: 'Tools', children: [{ name: 'Woodwork', value: 160 }, { name: 'Metalwork', value: 110 }, { name: 'Printing', value: 90 }] },
            { name: 'Instruments', children: [{ name: 'Strings', value: 120 }, { name: 'Brass', value: 80 }] },
          ],
        }],
      }),
  ],
};
// Each gallery's header band takes the gallery's palette colour.
{ const sum = (g) => g.children.reduce((n, c) => n + c.value, 0); treemap.examples[2].spec.series[0].data.sort((a, b) => sum(b) - sum(a)); }
treemap.examples[2].spec.series[0].data.forEach((g, i) => { g.itemStyle = { borderColor: PALETTE[i] }; });
