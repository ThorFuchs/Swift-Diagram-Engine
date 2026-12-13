import { C, D, PALETTE, vgrad, hgrad, rgba, rng, round, months, days, hair, ex } from './common.mjs';

const hours = Array.from({ length: 15 }, (_, i) => `${String(i + 6).padStart(2, '0')}:00`);

export const line = {
  id: 'line', title: 'Line', symbol: 'chart.line.uptrend.xyaxis',
  summary: 'Values connected in order, for trends over time or any ordered axis.',
  examples: [
    ex('simple', 'morning-temperatures', 'Morning temperatures',
      'One line of seven daily readings on a category axis.',
      ['category axis', 'value axis', 'single series'], {
        title: { text: 'Morning temperatures (°C)' },
        xAxis: { type: 'category', data: days },
        yAxis: { type: 'value' },
        series: [{ type: 'line', data: [8, 10, 9, 13, 15, 14, 11] }],
      }),
    ex('advanced', 'cafe-orders-by-hour', 'Café orders by hour',
      'Three smooth series with a legend, axis names, max/min mark points and an average mark line.',
      ['multiple series', 'smooth lines', 'legend', 'markPoint', 'markLine', 'axis names'], {
        title: { text: 'Café orders by hour', subtext: 'Average weekday, last quarter' },
        tooltip: { trigger: 'axis' },
        legend: { top: 8, right: 16 },
        grid: { left: 56, right: 32, top: 80, bottom: 48 },
        xAxis: { type: 'category', boundaryGap: false, data: hours, name: 'Hour', nameLocation: 'middle', nameGap: 30 },
        yAxis: { type: 'value', name: 'Orders' },
        series: [
          { name: 'Espresso drinks', type: 'line', smooth: true, data: [12, 38, 64, 52, 30, 24, 28, 22, 18, 20, 26, 19, 12, 8, 4],
            markPoint: { data: [{ type: 'max', name: 'Peak' }] } },
          { name: 'Tea', type: 'line', smooth: true, data: [4, 9, 14, 16, 15, 12, 14, 18, 22, 25, 21, 14, 9, 6, 3] },
          { name: 'Pastries', type: 'line', smooth: true, data: [6, 22, 35, 28, 16, 11, 20, 24, 14, 12, 16, 12, 7, 4, 2],
            markLine: { precision: 0, label: { formatter: 'avg {c}', position: 'insideEndTop' }, data: [{ type: 'average', name: 'Average' }], lineStyle: { type: 'dashed' } } },
        ],
      }),
    ex('showcase', 'rooftop-solar-day', 'Rooftop solar on a summer day',
      'A gradient area for generation against a dashed demand line, with a peak-sun mark area, a rich-text peak marker and a battery threshold.',
      ['gradient area', 'markArea', 'markPoint with rich text', 'markLine', 'series palette', 'axis formatter'], {
        title: { text: 'Rooftop solar on a summer day', subtext: 'Generation and household demand, kilowatts', left: 24, top: 16 },
        tooltip: { trigger: 'axis' },
        legend: { right: 24, top: 24, itemGap: 20 },
        grid: { left: 64, right: 32, top: 96, bottom: 44 },
        xAxis: { type: 'category', boundaryGap: false, data: Array.from({ length: 17 }, (_, i) => `${i + 5}:00`),
          axisLine: { show: false }, axisTick: { show: false } },
        yAxis: { type: 'value', axisLabel: { formatter: '{value} kW' }, splitLine: { lineStyle: { type: 'dashed', color: hair } } },
        series: [
          { name: 'Generation', type: 'line', smooth: 0.4, symbol: 'none', color: C.amber,
            lineStyle: { width: 3 },
            areaStyle: { color: vgrad(rgba(C.amber, 0.55), rgba(C.amber, 0.02)) },
            data: [0, 0.2, 0.9, 1.9, 3.0, 4.1, 4.9, 5.5, 5.8, 5.6, 5.1, 4.2, 3.1, 2.0, 1.0, 0.3, 0],
            markArea: { itemStyle: { color: rgba(C.amber, 0.1) }, label: { position: 'insideBottom', distance: 12, color: C.amber, fontWeight: 'bold' },
              data: [[{ name: 'Peak sun', xAxis: '11:00' }, { xAxis: '15:00' }]] },
            markPoint: { symbol: 'pin', symbolSize: 62, itemStyle: { color: C.amber },
              label: { formatter: '{v|{c}}\n{u|kW}', rich: { v: { fontSize: 13, fontWeight: 'bold', color: '#fff' }, u: { fontSize: 9, color: '#fff' } } },
              data: [{ type: 'max', name: 'Peak' }] },
          },
          { name: 'Demand', type: 'line', smooth: true, symbol: 'circle', symbolSize: 6, color: C.indigo,
            lineStyle: { width: 2, type: 'dashed' },
            data: [0.6, 0.9, 1.6, 1.4, 1.0, 0.9, 1.1, 1.4, 1.2, 1.0, 1.1, 1.3, 1.8, 2.6, 3.2, 2.7, 1.6],
            markLine: { symbol: 'none', lineStyle: { color: C.teal, type: 'solid', width: 1.5 },
              label: { formatter: 'Battery full above {c} kW', position: 'insideEndTop', color: C.teal },
              data: [{ yAxis: 4.5 }] },
          },
        ],
      }),
  ],
};

export const bar = {
  id: 'bar', title: 'Bar', symbol: 'chart.bar.fill',
  summary: 'Rectangles whose length shows a value, for comparing categories.',
  examples: [
    ex('simple', 'books-read', 'Books read per month',
      'Six vertical bars on a category axis.',
      ['category axis', 'single series'], {
        title: { text: 'Books read per month' },
        xAxis: { type: 'category', data: months.slice(0, 6) },
        yAxis: { type: 'value' },
        series: [{ type: 'bar', data: [3, 2, 4, 1, 5, 3] }],
      }),
    ex('advanced', 'volunteer-hours', 'Volunteer hours by team',
      'Horizontal stacked bars with inside labels, a legend and a shadow axis pointer.',
      ['stack', 'horizontal bars', 'inside labels', 'legend', 'emphasis focus'], {
        title: { text: 'Volunteer hours by team', subtext: 'Per quarter, community garden project' },
        tooltip: { trigger: 'axis', axisPointer: { type: 'shadow' } },
        legend: { top: 8, right: 16 },
        grid: { left: 110, right: 40, top: 80, bottom: 32 },
        xAxis: { type: 'value', name: 'Hours' },
        yAxis: { type: 'category', data: ['Composting', 'Seed library', 'Irrigation', 'Workshops', 'Harvest'] },
        series: ['Q1', 'Q2', 'Q3', 'Q4'].map((q, i) => ({
          name: q, type: 'bar', stack: 'total', label: { show: true },
          emphasis: { focus: 'series' },
          data: [[22, 30, 18, 26], [14, 18, 20, 16], [8, 26, 40, 12], [30, 24, 12, 34], [4, 20, 46, 28]].map((row) => row[i]),
        })),
      }),
    ex('showcase', 'greenhouse-harvest', 'Greenhouse harvest by crop',
      'Sorted horizontal bars with gradients, rounded ends, background tracks, rich-text value labels and a target line.',
      ['linear gradient', 'showBackground', 'rich text labels', 'markLine', 'borderRadius', 'sorted categories'], {
        title: { text: 'Greenhouse harvest by crop', subtext: 'Kilograms picked this season', left: 24, top: 16 },
        grid: { left: 120, right: 96, top: 84, bottom: 36 },
        xAxis: { type: 'value', max: 500, splitLine: { show: false }, axisLabel: { show: false } },
        yAxis: { type: 'category', inverse: true, axisLine: { show: false }, axisTick: { show: false },
          axisLabel: { fontSize: 13 },
          data: ['Tomatoes', 'Cucumbers', 'Peppers', 'Courgettes', 'Lettuce', 'Herbs'] },
        series: [{
          type: 'bar', barWidth: 22, showBackground: true,
          backgroundStyle: { color: rgba('#808080', 0.1), borderRadius: 11 },
          itemStyle: { borderRadius: 11, color: hgrad(C.teal, C.sky) },
          label: { show: true, position: 'right', distance: 10,
            formatter: '{v|{c}} {u|kg}', rich: { v: { fontSize: 14, fontWeight: 'bold' }, u: { fontSize: 11, opacity: 0.7 } } },
          data: [
            { value: 462, itemStyle: { color: hgrad(C.coral, C.rose) } },
            380, 296, 254, 188, { value: 96, itemStyle: { color: hgrad(C.violet, C.indigo) } },
          ],
          markLine: { symbol: 'none', lineStyle: { color: C.amber, type: [6, 4], width: 2 },
            label: { formatter: 'Target {c} kg', position: 'end', color: C.amber, fontWeight: 'bold' },
            data: [{ xAxis: 300 }] },
        }],
      }),
  ],
};

export const pie = {
  id: 'pie', title: 'Pie', symbol: 'chart.pie.fill',
  summary: 'Slices of a circle that show each part of a whole.',
  examples: [
    ex('simple', 'how-we-commute', 'How we commute',
      'Five slices with a legend.',
      ['legend', 'single series'], {
        title: { text: 'How we commute', left: 'center' },
        legend: { bottom: 8 },
        series: [{ type: 'pie', radius: '60%', data: [
          { name: 'Bike', value: 34 }, { name: 'Walk', value: 21 }, { name: 'Bus', value: 18 },
          { name: 'Train', value: 15 }, { name: 'Car', value: 12 }] }],
      }),
    ex('advanced', 'festival-tickets', 'Festival tickets and stages',
      'A labelled donut next to a Nightingale rose, with percentage labels and one title per chart.',
      ['donut', 'rose type', 'label formatter', 'percentPrecision', 'two series', 'title array'], {
        title: [{ text: 'Tickets by type', left: '25%', top: 12, textAlign: 'center' }, { text: 'Attendance by stage', left: '75%', top: 12, textAlign: 'center' }],
        tooltip: { trigger: 'item', formatter: '{a}<br/>{b}: {c} ({d}%)' },
        series: [
          { name: 'Tickets', type: 'pie', radius: ['24%', '42%'], center: ['27%', '55%'], percentPrecision: 0, label: { formatter: '{b}\n{d}%', overflow: 'none' },
            data: [{ name: 'Weekend pass', value: 5200 }, { name: 'Day ticket', value: 3100 }, { name: 'Camping', value: 1800 }, { name: 'Family', value: 950 }] },
          { name: 'Stages', type: 'pie', roseType: 'area', radius: ['8%', '44%'], center: ['73%', '55%'], itemStyle: { borderRadius: 4 },
            label: { formatter: '{b}', overflow: 'none' },
            data: [{ name: 'Main stage', value: 40 }, { name: 'Forest', value: 26 }, { name: 'Lakeside', value: 22 }, { name: 'Tent', value: 16 }, { name: 'Busker lane', value: 10 }] },
        ],
      }),
    ex('showcase', 'home-energy-use', 'Where the home energy goes',
      'A padded donut in the shared palette with rounded slices, rich-text labels and a headline in the middle.',
      ['donut', 'padAngle', 'borderRadius', 'rich text labels', 'series palette', 'centred title'], {
        title: { text: '{n|8.4}{u| MWh}\n{s|per year}', left: 'center', top: 'center',
          textStyle: { rich: { n: { fontSize: 36, lineHeight: 42, fontWeight: 'bold' }, u: { fontSize: 16, lineHeight: 42 }, s: { fontSize: 13, lineHeight: 18, opacity: 0.6 } } } },
        series: [{
          type: 'pie', radius: ['44%', '66%'], padAngle: 3, percentPrecision: 0, color: PALETTE,
          itemStyle: { borderRadius: 8 },
          label: { formatter: '{name|{b}}\n{pct|{d}%}', lineHeight: 18,
            rich: { name: { fontSize: 13 }, pct: { fontSize: 15, fontWeight: 'bold' } } },
          labelLine: { length: 14, length2: 18, smooth: true },
          data: [
            { name: 'Heating', value: 3200 }, { name: 'Hot water', value: 1500 }, { name: 'Cooking', value: 1100 },
            { name: 'Laundry', value: 900 }, { name: 'Lighting', value: 650 }, { name: 'Electronics', value: 600 }, { name: 'Other', value: 450 }],
        }],
      }),
  ],
};

const r1 = rng(11);
const roast = (cx, cy, n) => Array.from({ length: n }, () => [round(cx + (r1() - 0.5) * 3, 1), round(cy + (r1() - 0.5) * 3, 1)]);
const parks = [
  ['Willowmere', 42, 1.9, 7.8], ['Harbour Green', 18, 2.6, 6.1], ['Old Quarry', 65, 0.8, 8.9], ['Linden Row', 6, 1.2, 5.2],
  ['Foxglove Fields', 88, 2.1, 9.3], ['Mill Pond', 24, 1.4, 7.0], ['Castle Mound', 12, 3.1, 8.2], ['Riverside Walk', 35, 3.6, 6.6],
  ['Brambles', 9, 0.5, 4.8], ['Lantern Square', 3, 2.9, 5.9], ['Heathcliff Common', 120, 1.6, 8.6], ['Kestrel Hill', 54, 0.9, 7.4],
];

export const scatter = {
  id: 'scatter', title: 'Scatter', symbol: 'chart.dots.scatter',
  summary: 'Points placed by two values, for spotting relationships and clusters.',
  examples: [
    ex('simple', 'plant-height', 'Plant height and sunlight',
      'Eight points on two value axes.',
      ['value axes', 'single series'], {
        title: { text: 'Seedling height and daily sunlight' },
        xAxis: { type: 'value', name: 'Hours' },
        yAxis: { type: 'value', name: 'cm' },
        series: [{ type: 'scatter', symbolSize: 12, data: [[2, 4.1], [3, 5.0], [4, 6.2], [5, 6.8], [6, 8.1], [7, 8.4], [8, 9.9], [9, 10.2]] }],
      }),
    ex('advanced', 'coffee-roasts', 'Coffee roasts by acidity and body',
      'Three groups with different symbols, a legend, average mark lines and a trend line drawn from coordinates.',
      ['multiple series', 'symbols', 'legend', 'markLine average', 'markLine coordinates', 'axis names'], {
        title: { text: 'Coffee roasts by acidity and body', subtext: 'Cupping panel scores, 0–10' },
        tooltip: { trigger: 'item', formatter: '{a}: acidity {c}' },
        legend: { top: 8, right: 16 },
        grid: { left: 56, right: 40, top: 80, bottom: 52 },
        xAxis: { type: 'value', name: 'Acidity', nameLocation: 'middle', nameGap: 28, min: 0, max: 10 },
        yAxis: { type: 'value', name: 'Body', min: 0, max: 10 },
        series: [
          { name: 'Light', type: 'scatter', symbol: 'circle', symbolSize: 11, data: roast(7.8, 3.2, 12),
            markLine: { symbol: 'none', label: { formatter: 'trend' }, lineStyle: { type: 'dashed', color: '#888' },
              data: [[{ coord: [9.5, 1.5] }, { coord: [1.5, 9.0] }]] } },
          { name: 'Medium', type: 'scatter', symbol: 'diamond', symbolSize: 13, data: roast(5.4, 5.6, 12) },
          { name: 'Dark', type: 'scatter', symbol: 'triangle', symbolSize: 12, data: roast(2.8, 7.9, 12),
            markLine: { symbol: 'none', precision: 1, label: { formatter: 'mean {c}', position: 'insideEndTop' }, data: [{ type: 'average', name: 'Mean body' }] } },
        ],
      }),
    ex('showcase', 'city-parks', 'City parks: size, distance and rating',
      'A bubble chart with radial-gradient bubbles sized by area, a continuous visual map on rating and labels for the largest parks.',
      ['bubble size', 'radial gradient', 'visualMap continuous', 'labels', 'split lines'], {
        title: { text: 'City parks', subtext: 'Distance from the centre, visits and visitor rating; bubble area shows park size', left: 24, top: 16 },
        tooltip: { trigger: 'item' },
        grid: { left: 72, right: 120, top: 120, bottom: 56 },
        xAxis: { type: 'value', name: 'km from centre', nameLocation: 'middle', nameGap: 30, splitLine: { lineStyle: { type: 'dashed', color: hair } } },
        yAxis: { type: 'value', name: 'Visits per week (k)', splitLine: { lineStyle: { type: 'dashed', color: hair } } },
        visualMap: { type: 'continuous', dimension: 3, min: 4.5, max: 9.5, right: 16, top: 'middle', calculable: false,
          text: ['Rating 9.5', '4.5'], itemHeight: 140, precision: 1, inRange: { color: [C.sky, C.violet, C.rose] } },
        series: [{
          type: 'scatter',
          data: [],
        }],
      }),
  ],
};
// Bubble data: [km, visits k, size ha, rating, name]; size from hectares via sqrt.
{
  const s = scatter.examples[2].spec.series[0];
  delete s.symbolSize;
  s.data = parks.map(([name, ha, km, rating]) => ({
    name, value: [km, round(4 + rating * 1.6 + ha / 18, 1), ha, rating],
    symbolSize: round(10 + Math.sqrt(ha) * 5, 0),
    label: ha >= 60 ? { show: true, formatter: '{b}', position: 'top', fontWeight: 'bold' } : undefined,
  }));
  s.itemStyle = { opacity: 0.9, borderColor: 'rgba(255, 255, 255, 0.7)', borderWidth: 1.5, shadowBlur: 12, shadowColor: 'rgba(79, 70, 229, 0.3)' };
  s.emphasis = { label: { show: true, formatter: '{b}', position: 'top' } };
}

export const grids = {
  id: 'grids', title: 'Multiple grids and axes', symbol: 'rectangle.split.2x2',
  summary: 'Several plots in one chart: dual axes, stacked panels and small multiples.',
  examples: [
    ex('simple', 'ice-cream-and-heat', 'Ice cream sales and temperature',
      'Bars on the left axis and a line on a second y-axis on the right.',
      ['two y-axes', 'yAxisIndex', 'bar and line'], {
        title: { text: 'Ice cream sales and temperature' },
        legend: { top: 8, right: 16 },
        xAxis: { type: 'category', data: months.slice(3, 9) },
        yAxis: [{ type: 'value', name: 'Cones' }, { type: 'value', name: '°C' }],
        series: [
          { name: 'Cones sold', type: 'bar', data: [420, 610, 980, 1340, 1280, 760] },
          { name: 'Avg. temperature', type: 'line', yAxisIndex: 1, data: [13, 17, 21, 25, 24, 19] },
        ],
      }),
    ex('advanced', 'long-run', 'Pace and heart rate on a long run',
      'Two stacked grids share one kilometre axis, with a slider that zooms both and a mark area for the hill.',
      ['two grids', 'gridIndex', 'inverse axis', 'dataZoom on two axes', 'mark area'], (() => {
        const km = Array.from({ length: 22 }, (_, i) => `${i + 1}`);
        const pace = [5.4, 5.3, 5.2, 5.2, 5.1, 5.2, 5.0, 5.1, 5.3, 5.6, 5.8, 5.7, 5.2, 5.1, 5.1, 5.0, 5.2, 5.3, 5.4, 5.2, 5.0, 4.8];
        const hr = [138, 144, 148, 150, 152, 151, 155, 156, 160, 166, 171, 169, 158, 156, 157, 160, 162, 164, 167, 168, 172, 178];
        return {
          title: { text: 'Pace and heart rate on a long run', subtext: '22 km training run, split by kilometre' },
          tooltip: { trigger: 'axis' },
          legend: { top: 8, right: 16 },
          dataZoom: [{ type: 'slider', xAxisIndex: [0, 1], bottom: 8, height: 18, start: 0, end: 100 }],
          grid: [{ left: 64, right: 32, top: 80, height: 140 }, { left: 64, right: 32, top: 270, height: 130 }],
          xAxis: [{ type: 'category', data: km, gridIndex: 0, axisLabel: { show: false } }, { type: 'category', data: km, gridIndex: 1, name: 'km' }],
          yAxis: [{ type: 'value', name: 'min/km', nameLocation: 'start', gridIndex: 0, min: 4.5, max: 6, inverse: true },
            { type: 'value', name: 'bpm', gridIndex: 1, min: 130, max: 185 }],
          series: [
            { name: 'Pace', type: 'line', xAxisIndex: 0, yAxisIndex: 0, smooth: true, data: pace,
              markArea: { itemStyle: { color: 'rgba(128, 128, 128, 0.12)' }, data: [[{ name: 'Hill', xAxis: '10' }, { xAxis: '12' }]] } },
            { name: 'Heart rate', type: 'line', xAxisIndex: 1, yAxisIndex: 1, smooth: true, areaStyle: { opacity: 0.2 }, data: hr },
          ],
        };
      })()),
    ex('showcase', 'weather-station', 'Weather station at a glance',
      'Four small multiples in a 2 × 2 layout, each with its own grid, title, chart type and accent colour.',
      ['four grids', 'multiple titles', 'mixed series types', 'gradients', 'series palette'], (() => {
        const panels = [['Temperature', '°C', 'line', C.coral], ['Rainfall', 'mm', 'bar', C.sky], ['Wind', 'km/h', 'scatter', C.teal], ['Sunshine', 'h', 'line', C.amber]];
        const data = [
          [2, 3, 7, 11, 15, 18, 21, 20, 16, 11, 6, 3],
          [78, 61, 55, 49, 52, 46, 38, 51, 63, 82, 91, 85],
          [24, 22, 20, 17, 14, 12, 11, 12, 15, 19, 22, 25],
          [1.8, 2.9, 4.2, 5.8, 7.1, 7.8, 8.2, 7.4, 5.6, 3.7, 2.1, 1.5],
        ];
        const pos = [['5%', '14%'], ['55%', '14%'], ['5%', '60%'], ['55%', '60%']];
        return {
          title: [{ text: 'Weather station at a glance', subtext: 'Monthly means, Ravensholm ridge', left: 24, top: 12 },
            ...panels.map(([name, unit], i) => ({ text: `${name} (${unit})`, left: `${parseInt(pos[i][0]) + 3}%`, top: `${parseInt(pos[i][1]) + 1}%`, textStyle: { fontSize: 13, color: panels[i][3] } }))],
          tooltip: { trigger: 'axis' },
          grid: pos.map(([l, t]) => ({ left: `${parseInt(l) + 3}%`, top: `${parseInt(t) + 7}%`, width: '38%', height: '25%' })),
          xAxis: pos.map((_, i) => ({ type: 'category', gridIndex: i, data: months.map((m) => m[0]), boundaryGap: panels[i][2] === 'bar', axisTick: { show: false } })),
          yAxis: pos.map((_, i) => ({ type: 'value', gridIndex: i, splitNumber: 3, splitLine: { lineStyle: { color: hair } } })),
          series: panels.map(([name, , type, color], i) => {
            const s = { name, type, xAxisIndex: i, yAxisIndex: i, data: data[i], color };
            if (type === 'line') Object.assign(s, { smooth: true, symbol: 'none', lineStyle: { width: 2.5 }, areaStyle: { color: vgrad(rgba(color, 0.45), rgba(color, 0.02)) } });
            if (type === 'bar') Object.assign(s, { barWidth: '55%', itemStyle: { borderRadius: [3, 3, 0, 0], color: vgrad(color, rgba(color, 0.35)) } });
            if (type === 'scatter') Object.assign(s, { symbolSize: 9, itemStyle: { opacity: 0.85 } });
            return s;
          }),
        };
      })(), { size: [760, 560] }),
  ],
};

export const dataset = {
  id: 'dataset', title: 'Dataset and transforms', symbol: 'tablecells',
  summary: 'One shared table of data, mapped to series with encode and reshaped with filter and sort transforms.',
  examples: [
    ex('simple', 'bakery-week', 'Bakery sales from a table',
      'A dataset with a header row; each column after the first becomes a bar series.',
      ['dataset source', 'header row', 'automatic series mapping'], {
        title: { text: 'Bakery sales this week' },
        legend: { top: 8, right: 16 },
        dataset: { source: [['Day', 'Bread', 'Croissants', 'Muffins'], ['Mon', 42, 30, 18], ['Wed', 38, 26, 22], ['Fri', 55, 41, 25], ['Sat', 71, 58, 36]] },
        xAxis: { type: 'category' },
        yAxis: {},
        series: [{ type: 'bar' }, { type: 'bar' }, { type: 'bar' }],
      }),
    ex('advanced', 'hiking-trails', 'Hiking trails, filtered and sorted',
      'A filter transform keeps trails over 8 km and a sort transform orders them by climb; encode picks the columns.',
      ['filter transform', 'sort transform', 'fromDatasetIndex', 'encode', 'two series from one table'], {
        title: { text: 'Trails longer than 8 km', subtext: 'Sorted by total climb; dots show length' },
        tooltip: { trigger: 'axis' },
        legend: { top: 8, right: 16 },
        dataset: [
          { dimensions: ['trail', 'km', 'climb', 'region'], source: [
            ['Larch Ridge', 12.4, 820, 'North'], ['Ferny Gully', 6.1, 240, 'South'], ['Sky Lakes', 18.9, 1240, 'North'],
            ['Old Drove', 9.3, 310, 'East'], ['Saltmarsh Loop', 7.2, 40, 'East'], ['Cairn Traverse', 15.6, 1080, 'West'],
            ['Beech Hollow', 4.8, 150, 'South'], ['Two Tarns', 11.0, 640, 'West'], ['Moorland Way', 21.3, 560, 'North'], ['Quarry Steps', 8.6, 720, 'East']] },
          { transform: { type: 'filter', config: { dimension: 'km', '>': 8 } } },
          { fromDatasetIndex: 1, transform: { type: 'sort', config: { dimension: 'climb', order: 'desc' } } },
        ],
        grid: { left: 64, right: 64, top: 80, bottom: 56 },
        xAxis: { type: 'category', axisLabel: { interval: 0, rotate: 20 } },
        yAxis: [{ type: 'value', name: 'Climb (m)' }, { type: 'value', name: 'Length (km)', splitLine: { show: false } }],
        series: [
          { name: 'Climb', type: 'bar', datasetIndex: 2, encode: { x: 'trail', y: 'climb' } },
          { name: 'Length', type: 'scatter', datasetIndex: 2, yAxisIndex: 1, symbolSize: 14, encode: { x: 'trail', y: 'km' } },
        ],
      }),
    ex('showcase', 'reading-app', 'Reading minutes by genre',
      'One dataset drives a stacked area over months, a sorted ranking and a donut of the latest month, all in the shared palette.',
      ['shared dataset', 'seriesLayoutBy row', 'sort transform', 'encode itemName', 'multiple grids', 'series palette'], {
        title: { text: 'Reading minutes by genre', subtext: 'Readers of a reading app, thousands of minutes', left: 24, top: 12 },
        tooltip: { trigger: 'axis' },
        legend: { top: 18, right: 24, itemGap: 14 },
        dataset: [
          { source: [
            ['Genre', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun'],
            ['Mystery', 82, 88, 91, 95, 99, 104], ['Fantasy', 64, 70, 77, 81, 90, 97],
            ['History', 40, 42, 39, 45, 47, 44], ['Poetry', 12, 15, 21, 18, 16, 19], ['Travel', 22, 21, 26, 35, 48, 61]] },
          { transform: { type: 'sort', config: { dimension: 'Jun', order: 'asc' } } },
        ],
        grid: [{ left: 56, right: '46%', top: 96, bottom: 48 }, { left: '68%', right: 40, top: '62%', bottom: 40 }],
        xAxis: [{ type: 'category', gridIndex: 0, boundaryGap: false }, { type: 'value', gridIndex: 1, splitNumber: 2, splitLine: { show: false } }],
        yAxis: [{ type: 'value', gridIndex: 0, splitLine: { lineStyle: { type: 'dashed', color: hair } } }, { type: 'category', gridIndex: 1, axisTick: { show: false } }],
        series: [
          ...['Mystery', 'Fantasy', 'History', 'Poetry', 'Travel'].map((g, i) => ({
            type: 'line', seriesLayoutBy: 'row', stack: 'all', smooth: true, symbol: 'none', color: PALETTE[i],
            lineStyle: { width: 1.5 }, areaStyle: { opacity: 0.75 } })),
          { type: 'bar', datasetIndex: 1, xAxisIndex: 1, yAxisIndex: 1, encode: { x: 'Jun', y: 'Genre' }, barWidth: 10,
            colorBy: 'data', color: [C.amber, C.coral, C.violet, C.teal, C.indigo], itemStyle: { borderRadius: 5 },
            label: { show: true, position: 'right', fontSize: 11 }, tooltip: { show: false } },
          { type: 'pie', radius: ['18%', '27%'], center: ['78%', '35%'], color: PALETTE, padAngle: 2, percentPrecision: 0, itemStyle: { borderRadius: 4 },
            encode: { itemName: 'Genre', value: 'Jun' }, label: { formatter: '{d}%', fontSize: 11 }, labelLine: { length: 6, length2: 6 } },
        ],
      }),
  ],
};
