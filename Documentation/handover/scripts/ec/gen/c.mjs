import { C, D, PALETTE, vgrad, hgrad, rgba, rng, round, months, days, hair, ex } from './common.mjs';

export const sunburst = {
  id: 'sunburst', title: 'Sunburst', symbol: 'circle.circle',
  summary: 'Rings of a hierarchy around a centre, each slice sized by value.',
  examples: [
    ex('simple', 'weekend-time', 'A weekend, hour by hour',
      'Two rings: activities and what they were.',
      ['two levels', 'labels'], {
        title: { text: 'A weekend, hour by hour' },
        series: [{ type: 'sunburst', radius: [0, '75%'], center: ['50%', '55%'], data: [
          { name: 'Rest', children: [{ name: 'Sleep', value: 17 }, { name: 'Naps', value: 2 }] },
          { name: 'Out', children: [{ name: 'Hike', value: 5 }, { name: 'Market', value: 2 }] },
          { name: 'Home', children: [{ name: 'Cooking', value: 4 }, { name: 'Reading', value: 3 }, { name: 'Chores', value: 3 }] }] }],
      }),
    ex('advanced', 'library-collection', 'A library collection',
      'Three levels with per-level radius, radial and tangential label rotation, and ancestor emphasis.',
      ['three levels', 'levels radius', 'label rotate', 'emphasis ancestor', 'sort none'], {
        title: { text: 'A library collection', subtext: 'Thousands of items by section and shelf' },
        series: [{
          type: 'sunburst', center: ['50%', '56%'], radius: [0, '86%'], sort: 'none', emphasis: { focus: 'ancestor' },
          itemStyle: { borderWidth: 2, borderColor: 'rgba(128, 128, 128, 0.25)' },
          levels: [{}, { r0: '0%', r: '28%', label: { rotate: 'tangential' } }, { r0: '28%', r: '62%', label: { align: 'right' } },
            { r0: '62%', r: '68%', label: { position: 'outside', padding: 3, silent: false, fontSize: 10 }, itemStyle: { borderWidth: 3 } }],
          data: [
            { name: 'Fiction', children: [
              { name: 'Novels', children: [{ name: 'Crime', value: 14 }, { name: 'Romance', value: 9 }, { name: 'Sci-fi', value: 8 }] },
              { name: 'Short stories', children: [{ name: 'Anthologies', value: 4 }, { name: 'Collections', value: 3 }] }] },
            { name: 'Non-fiction', children: [
              { name: 'Science', children: [{ name: 'Nature', value: 6 }, { name: 'Space', value: 4 }] },
              { name: 'History', children: [{ name: 'Local', value: 5 }, { name: 'World', value: 7 }] },
              { name: 'Cooking', children: [{ name: 'Baking', value: 3 }, { name: 'Vegetables', value: 2 }] }] },
            { name: 'Children', children: [
              { name: 'Picture books', children: [{ name: 'Animals', value: 6 }, { name: 'Bedtime', value: 4 }] },
              { name: 'First readers', children: [{ name: 'Phonics', value: 3 }, { name: 'Series', value: 5 }] }] },
          ],
        }],
      }),
    ex('showcase', 'tea-flavour-wheel', 'A tea flavour wheel',
      'A flavour wheel in the shared palette, with rounded segments, a padded centre, rotated labels and a rich-text centre title.',
      ['series palette', 'borderRadius', 'inner radius', 'radial labels', 'rich text title', 'levels styling'], {
        title: { text: '{t|Tea}\n{s|flavour wheel}', left: 'center', top: 'center',
          textStyle: { rich: { t: { fontSize: 26, lineHeight: 32, fontWeight: 'bold' }, s: { fontSize: 12, lineHeight: 16, opacity: 0.65 } } } },
        series: [{
          type: 'sunburst', radius: ['16%', '88%'], sort: 'none', color: [C.teal, C.amber, C.coral, C.violet, C.indigo],
          itemStyle: { borderRadius: 6, borderWidth: 2, borderColor: 'rgba(0, 0, 0, 0)' },
          label: { color: '#fff', fontSize: 12, minAngle: 6 },
          levels: [{}, { r0: '16%', r: '42%', label: { rotate: 'tangential', fontWeight: 'bold', fontSize: 13 } },
            { r0: '43%', r: '88%',  label: { rotate: 'radial', align: 'right', padding: [0, 6, 0, 0] } }],
          data: [
            { name: 'Green', children: ['Grassy', 'Seaweed', 'Pea shoot', 'Chestnut'].map((name, i) => ({ name, value: [5, 3, 3, 4][i] })) },
            { name: 'Sweet', children: ['Honey', 'Caramel', 'Malt', 'Vanilla'].map((name, i) => ({ name, value: [4, 3, 3, 2][i] })) },
            { name: 'Fruity', children: ['Stone fruit', 'Citrus', 'Berry', 'Muscat'].map((name, i) => ({ name, value: [4, 3, 3, 3][i] })) },
            { name: 'Floral', children: ['Jasmine', 'Rose', 'Orchid'].map((name, i) => ({ name, value: [4, 2, 3][i] })) },
            { name: 'Roasty', children: ['Toast', 'Smoke', 'Cocoa', 'Wood'].map((name, i) => ({ name, value: [3, 3, 2, 2][i] })) },
          ],
        }],
      }, { size: [600, 600] }),
  ],
};

export const tree = {
  id: 'tree', title: 'Tree', symbol: 'list.bullet.indent',
  summary: 'Parent and child nodes joined by branches, laid out top-down, left-right or radially.',
  examples: [
    ex('simple', 'recipe-book', 'A family recipe book',
      'A top-down tree of chapters and recipes.',
      ['orient top-down', 'labels'], {
        title: { text: 'A family recipe book' },
        series: [{ type: 'tree', orient: 'TB', top: 70, bottom: 60, left: 40, right: 40, symbolSize: 10,
          label: { position: 'top' }, leaves: { label: { position: 'bottom' } },
          data: [{ name: 'Recipes', children: [
            { name: 'Soups', children: [{ name: 'Lentil' }, { name: 'Leek' }] },
            { name: 'Mains', children: [{ name: 'Stew' }, { name: 'Pie' }, { name: 'Risotto' }] },
            { name: 'Desserts', children: [{ name: 'Crumble' }] }] }] }],
      }),
    ex('advanced', 'project-modules', 'Modules of an open-source project',
      'A left-to-right tree with polyline edges, collapsed branches, per-node styles and leaf labels on the right.',
      ['orient left-right', 'polyline edges', 'collapsed nodes', 'initialTreeDepth', 'per-node itemStyle'], {
        title: { text: 'Modules of an open-source map tile server' },
        series: [{
          type: 'tree', top: 60, bottom: 20, left: 90, right: 150, symbolSize: 9, edgeShape: 'polyline', edgeForkPosition: '60%',
          initialTreeDepth: 3, label: { position: 'left', verticalAlign: 'middle', align: 'right' },
          leaves: { label: { position: 'right', align: 'left' } }, lineStyle: { width: 1.5 },
          data: [{ name: 'tilekit', children: [
            { name: 'core', children: [{ name: 'geometry' }, { name: 'projection' }, { name: 'cache', children: [{ name: 'memory' }, { name: 'disk' }] }] },
            { name: 'render', children: [{ name: 'raster' }, { name: 'vector', children: [{ name: 'style' }, { name: 'labels' }] }] },
            { name: 'server', children: [{ name: 'http' }, { name: 'auth' }, { name: 'metrics' }] },
            { name: 'plugins', collapsed: true, itemStyle: { color: C.amber, borderColor: C.amber },
              children: [{ name: 'terrain' }, { name: 'heatmap' }, { name: 'weather' }] },
            { name: 'tools', children: [{ name: 'seed' }, { name: 'import' }] }] }],
        }],
      }),
    ex('showcase', 'invented-languages', 'Family tree of invented languages',
      'A radial tree with per-branch colours from the shared palette, sized nodes and curved edges.',
      ['radial layout', 'per-branch colours', 'symbol sizes', 'curved edges', 'rich text title'], (() => {
        const fam = [
          ['Coastal', C.teal, { Saltic: ['Old Saltic', 'Marrow', 'Tidewick'], Brine: ['Low Brine', 'High Brine'] }],
          ['Highland', C.indigo, { Cairnish: ['Peakspeech', 'Scree', 'Ridgecant'], Fellic: ['Tarnish', 'Moss'] }],
          ['River', C.coral, { Delta: ['Silt', 'Reedtongue', 'Ford'], Upland: ['Springer', 'Rill'] }],
          ['Forest', C.violet, { Loamic: ['Barkish', 'Fernspeak'], Canopy: ['Bough', 'Leafcant', 'Hollow'] }],
        ];
        const node = (name, color, size, children) => ({ name, itemStyle: { color, borderColor: color }, lineStyle: { color: rgba(color, 0.6) }, symbolSize: size, children });
        return {
          title: { text: '{t|Proto-Vael}\n{s|and its descendants}', left: 24, top: 16,
            textStyle: { rich: { t: { fontSize: 20, lineHeight: 26, fontWeight: 'bold' }, s: { fontSize: 12, lineHeight: 18, opacity: 0.65 } } } },
          series: [{
            type: 'tree', layout: 'radial', top: '12%', bottom: '12%', symbol: 'circle', initialTreeDepth: -1,
            lineStyle: { width: 2, curveness: 0.5 }, label: { fontSize: 12 },
            data: [{ name: 'Proto-Vael', symbolSize: 22, itemStyle: { color: C.amber, borderColor: C.amber }, label: { fontWeight: 'bold', fontSize: 13 },
              children: fam.map(([name, color, subs]) => node(name, color, 15,
                Object.entries(subs).map(([s, leaves]) => node(s, color, 10, leaves.map((l) => node(l, color, 6)))))) }],
          }],
        };
      })(), { size: [720, 720] }),
  ],
};

export const sankey = {
  id: 'sankey', title: 'Sankey', symbol: 'arrow.triangle.branch',
  summary: 'Flows between stages drawn as bands whose width is the amount.',
  examples: [
    ex('simple', 'monthly-budget', 'A monthly budget',
      'Income splits into five spending lines.',
      ['nodes and links', 'link values'], {
        title: { text: 'Where a monthly salary goes' },
        series: [{ type: 'sankey', top: 60, bottom: 20, left: 20, right: 90, data: ['Salary', 'Rent', 'Food', 'Transport', 'Savings', 'Fun'].map((name) => ({ name })),
          links: [['Rent', 1200], ['Food', 520], ['Transport', 180], ['Savings', 600], ['Fun', 300]].map(([target, value]) => ({ source: 'Salary', target, value })) }],
      }),
    ex('advanced', 'household-water', 'Household water use',
      'Three stages with per-depth colours, gradient links, node alignment and value labels.',
      ['three stages', 'levels by depth', 'gradient links', 'nodeAlign', 'label formatter'], {
        title: { text: 'Household water use', subtext: 'Litres per day, a family of four' },
        tooltip: { trigger: 'item' },
        series: [{
          type: 'sankey', top: 80, bottom: 20, left: 20, right: 110, nodeAlign: 'justify', nodeGap: 12,
          lineStyle: { color: 'gradient', curveness: 0.5, opacity: 0.35 },
          label: { formatter: '{b}' },
          levels: [{ depth: 0, itemStyle: { color: C.sky } }, { depth: 1, itemStyle: { color: C.teal } }, { depth: 2, itemStyle: { color: C.indigo } }],
          data: ['Mains', 'Rain tank', 'Kitchen', 'Bathroom', 'Laundry', 'Garden', 'Drinking', 'Dishes', 'Shower', 'Toilet', 'Washing', 'Beds', 'Lawn'].map((name) => ({ name })),
          links: [
            ['Mains', 'Kitchen', 90], ['Mains', 'Bathroom', 310], ['Mains', 'Laundry', 70], ['Rain tank', 'Garden', 140], ['Rain tank', 'Laundry', 30], ['Rain tank', 'Bathroom', 40],
            ['Kitchen', 'Drinking', 20], ['Kitchen', 'Dishes', 70], ['Bathroom', 'Shower', 210], ['Bathroom', 'Toilet', 140], ['Laundry', 'Washing', 100],
            ['Garden', 'Beds', 90], ['Garden', 'Lawn', 50]].map(([source, target, value]) => ({ source, target, value })),
        }],
      }),
    ex('showcase', 'island-energy', 'Energy on Mirrin Island',
      'Sources, carriers and uses in the shared palette, with source-coloured links, rounded nodes and rich-text labels with values.',
      ['per-node colours', 'source-coloured links', 'rich text labels', 'node width and gap', 'emphasis adjacency'], (() => {
        const nodes = [
          ['Wind', C.sky], ['Solar', C.amber], ['Tidal', C.teal], ['Imported fuel', C.rose],
          ['Grid', C.indigo], ['Heat network', C.coral], ['Fuel depot', C.violet],
          ['Homes', C.indigo], ['Harbour', C.teal], ['Farms', C.amber], ['Ferries', C.violet], ['Losses', '#94A3B8']];
        const links = [
          ['Wind', 'Grid', 48], ['Solar', 'Grid', 22], ['Solar', 'Heat network', 6], ['Tidal', 'Grid', 18], ['Imported fuel', 'Fuel depot', 30], ['Imported fuel', 'Heat network', 10],
          ['Grid', 'Homes', 38], ['Grid', 'Harbour', 20], ['Grid', 'Farms', 16], ['Grid', 'Losses', 8], ['Grid', 'Heat network', 6],
          ['Heat network', 'Homes', 18], ['Heat network', 'Losses', 4], ['Fuel depot', 'Ferries', 22], ['Fuel depot', 'Farms', 6], ['Fuel depot', 'Losses', 2]];
        return {
          title: { text: 'Energy on Mirrin Island', subtext: 'Gigawatt-hours a year, from source to use', left: 24, top: 16 },
          tooltip: { trigger: 'item' },
          series: [{
            type: 'sankey', top: 90, bottom: 24, left: 24, right: 130, nodeWidth: 14, nodeGap: 14, layoutIterations: 64,
            emphasis: { focus: 'adjacency' },
            itemStyle: { borderRadius: 4, borderWidth: 0 },
            lineStyle: { color: 'source', opacity: 0.3, curveness: 0.55 },
            label: { formatter: '{n|{b}}', rich: { n: { fontSize: 13 } } },
            data: nodes.map(([name, color]) => ({ name, itemStyle: { color } })),
            links: links.map(([source, target, value]) => ({ source, target, value })),
          }],
        };
      })()),
  ],
};

const people = ['Ada', 'Bram', 'Cleo', 'Dev', 'Elif', 'Femi', 'Gus', 'Hana', 'Ivo', 'Juno', 'Kai', 'Lena', 'Milo', 'Nell'];
export const graph = {
  id: 'graph', title: 'Graph', symbol: 'point.3.filled.connected.trianglepath.dotted',
  summary: 'Nodes and links in a network, placed by hand, in a circle or by a force layout.',
  examples: [
    ex('simple', 'tram-stops', 'Tram stops',
      'Five stops at fixed positions joined by links.',
      ['layout none', 'fixed positions', 'labels'], {
        title: { text: 'Tram line 4' },
        series: [{ type: 'graph', layout: 'none', symbolSize: 26, label: { show: true, position: 'bottom' }, lineStyle: { width: 3 },
          data: [{ name: 'Depot', x: 0, y: 0 }, { name: 'Market', x: 100, y: 30 }, { name: 'Library', x: 200, y: 0 }, { name: 'Harbour', x: 300, y: 40 }, { name: 'Park', x: 200, y: 90 }],
          links: [['Depot', 'Market'], ['Market', 'Library'], ['Library', 'Harbour'], ['Market', 'Park']].map(([source, target]) => ({ source, target })) }],
      }),
    ex('advanced', 'book-club', 'Who read the same books',
      'A circular layout with categories and a legend, node sizes by books read and link widths by shared titles.',
      ['circular layout', 'categories', 'legend', 'rotateLabel', 'link width', 'node size'], (() => {
        const r = rng(3);
        const clubs = ['Tuesday club', 'Saturday club', 'Online club'];
        const links = [];
        for (let i = 0; i < people.length; i++) for (let j = i + 1; j < people.length; j++) {
          const same = i % 3 === j % 3;
          if (r() < (same ? 0.55 : 0.12)) links.push({ source: people[i], target: people[j], value: 1 + Math.floor(r() * 4) });
        }
        return {
          title: { text: 'Who read the same books', subtext: 'Shared titles between book club members this year' },
          legend: { bottom: 8, data: clubs },
          series: [{
            type: 'graph', layout: 'circular', circular: { rotateLabel: true }, top: 80, bottom: 60,
            categories: clubs.map((name) => ({ name })),
            label: { show: true, position: 'right' }, lineStyle: { color: 'source', curveness: 0.3, opacity: 0.6 },
            data: people.map((name, i) => ({ name, category: i % 3, symbolSize: 10 + Math.round(r() * 18) })),
            links: links.map((l) => ({ ...l, lineStyle: { width: l.value } })),
          }],
        };
      })()),
    ex('showcase', 'contributor-network', 'Contributors of an open-source project',
      'A seeded force layout of contributors and repositories with palette categories, glowing hubs, arrows and curved edges.',
      ['force layout', 'categories', 'edge arrows', 'shadow glow', 'curved edges', 'legend'], (() => {
        const repos = ['parser', 'renderer', 'cli', 'docs'];
        const r = rng(9);
        const data = repos.map((name, i) => ({ name, category: i, symbolSize: 56, label: { show: true, fontWeight: 'bold', fontSize: 11, color: '#fff' },
          itemStyle: { shadowBlur: 18, shadowColor: rgba(PALETTE[i], 0.6), borderColor: 'rgba(255, 255, 255, 0.8)', borderWidth: 2 } }));
        const links = [];
        people.forEach((name, i) => {
          const home = i % 4;
          data.push({ name, category: home, symbolSize: 12 + Math.round(r() * 10), label: { show: true, position: 'right', fontSize: 11 } });
          links.push({ source: name, target: repos[home], lineStyle: { width: 2 } });
          if (r() < 0.45) links.push({ source: name, target: repos[(home + 1 + Math.floor(r() * 3)) % 4], lineStyle: { width: 1, type: 'dashed' } });
        });
        return {
          title: { text: 'Contributors of an open-source project', subtext: 'Main repository (solid) and occasional ones (dashed)', left: 24, top: 16 },
          legend: { right: 24, top: 24, orient: 'vertical', data: repos },
          color: PALETTE,
          series: [{
            type: 'graph', layout: 'force', top: 90, bottom: 30, zoom: 0.8, color: PALETTE,
            force: { repulsion: 340, edgeLength: [50, 100], gravity: 0.16, layoutAnimation: false },
            categories: repos.map((name) => ({ name })),
            edgeSymbol: ['none', 'arrow'], edgeSymbolSize: 7,
            lineStyle: { color: 'target', opacity: 0.55, curveness: 0.15 },
            data, links,
          }],
        };
      })()),
  ],
};
// Top-level color is stripped by the package's locked theme; the series carries the palette instead.
delete graph.examples[2].spec.color;

export const polarBar = {
  id: 'polar-bar', title: 'Polar bar', symbol: 'circle.dashed',
  summary: 'Bars on a polar coordinate system, as radial bars, rose charts or circular progress.',
  examples: [
    ex('simple', 'daylight-hours', 'Hours of daylight',
      'Twelve bars on a category angle axis.',
      ['polar', 'angleAxis category', 'radiusAxis'], {
        title: { text: 'Hours of daylight by month' },
        polar: { radius: '70%', center: ['50%', '55%'] },
        angleAxis: { type: 'category', data: months },
        radiusAxis: {},
        series: [{ type: 'bar', coordinateSystem: 'polar', data: [7.8, 9.6, 11.8, 14.1, 16.1, 17.2, 16.6, 14.8, 12.6, 10.3, 8.3, 7.3] }],
      }),
    ex('advanced', 'wind-rose', 'Wind rose',
      'Stacked polar bars by speed band over sixteen compass directions, with a legend.',
      ['stacked polar bars', 'compass directions', 'legend', 'startAngle', 'axis styling'], (() => {
        const dirs = ['N', 'NNE', 'NE', 'ENE', 'E', 'ESE', 'SE', 'SSE', 'S', 'SSW', 'SW', 'WSW', 'W', 'WNW', 'NW', 'NNW'];
        const base = [3, 2, 2, 1.5, 2, 2.5, 3, 4, 6, 8, 10, 11, 9, 7, 5, 4];
        const bands = [['0–10 km/h', 0.5], ['10–20 km/h', 0.35], ['20–30 km/h', 0.2], ['30+ km/h', 0.08]];
        return {
          title: { text: 'Wind rose, Ravensholm ridge', subtext: 'Share of hours, last year' },
          legend: { bottom: 8 },
          polar: { radius: ['6%', '70%'], center: ['50%', '54%'] },
          angleAxis: { type: 'category', data: dirs, startAngle: 90 + 360 / 32, axisTick: { show: false } },
          radiusAxis: { axisLabel: { formatter: '{value}%', fontSize: 10 }, axisLine: { show: false }, axisTick: { show: false }, splitNumber: 3 },
          series: bands.map(([name, k]) => ({ name, type: 'bar', coordinateSystem: 'polar', stack: 'wind', barCategoryGap: '8%',
            data: base.map((b) => round(b * k, 2)) })),
        };
      })()),
    ex('showcase', 'fitness-goals', 'Weekly fitness goals',
      'Concentric progress rings drawn as rounded polar bars over a background track, with rich labels at each ring start.',
      ['radial bars', 'roundCap', 'showBackground', 'gradients', 'rich text labels', 'radiusAxis category'], (() => {
        const goals = [['Steps', 82, C.indigo, C.violet], ['Active minutes', 64, C.teal, C.sky], ['Workouts', 75, C.coral, C.rose], ['Sleep', 91, C.amber, C.coral]];
        return {
          title: { text: 'Weekly fitness goals', subtext: 'Share of each target reached', left: 24, top: 16 },
          polar: { radius: ['22%', '84%'], center: ['58%', '56%'] },
          angleAxis: { max: 100, startAngle: 90, show: false },
          radiusAxis: { type: 'category', data: goals.map((g) => g[0]), show: false },
          series: [{
            type: 'bar', coordinateSystem: 'polar', roundCap: true, barWidth: 18, showBackground: true,
            backgroundStyle: { color: 'rgba(128, 128, 128, 0.12)' },
            label: { show: true, position: 'start', distance: 14, formatter: '{n|{b}}  {v|{c}%}',
              rich: { n: { fontSize: 12 }, v: { fontSize: 13, fontWeight: 'bold' } } },
            data: goals.map(([name, value, a, b]) => ({ name, value, itemStyle: { color: hgrad(a, b) } })),
          }],
        };
      })()),
  ],
};

// A deterministic year of practice minutes.
function year(seed, y, scale, rest = 0.18) {
  const r = rng(seed); const out = []; const t = new Date(Date.UTC(y, 0, 1));
  while (t.getUTCFullYear() === y) {
    const wd = t.getUTCDay(); const season = 0.7 + 0.3 * Math.sin((t.getUTCMonth() - 2) / 12 * 2 * Math.PI);
    const v = r() < rest ? 0 : Math.round(scale * season * (wd === 0 || wd === 6 ? 1.4 : 1) * (0.4 + r()));
    out.push([t.toISOString().slice(0, 10), v]); t.setUTCDate(t.getUTCDate() + 1);
  }
  return out;
}
export const calendar = {
  id: 'calendar', title: 'Calendar heatmap', symbol: 'calendar',
  summary: 'Days of a calendar coloured by value, for daily habits and activity.',
  examples: [
    ex('simple', 'march-runs', 'Runs in March',
      'One month of days coloured by kilometres run.',
      ['calendar coordinate', 'cellSize', 'visualMap'], {
        title: { text: 'Kilometres run in March' },
        visualMap: { min: 0, max: 12, orient: 'horizontal', left: 'center', bottom: 16, text: ['12 km', '0'] },
        calendar: { range: '2026-03', cellSize: [44, 44], top: 90, left: 'center', orient: 'horizontal', itemStyle: { color: 'rgba(128, 128, 128, 0.14)', borderColor: 'rgba(128, 128, 128, 0.45)' } },
        series: [{ type: 'heatmap', coordinateSystem: 'calendar',
          data: [[2, 6], [4, 9], [7, 12], [9, 5], [12, 4], [14, 10], [17, 5], [19, 7], [22, 11], [25, 4], [27, 8], [29, 12], [31, 3]].map(([d, v]) => [`2026-03-${String(d).padStart(2, '0')}`, v]) }],
      }),
    ex('advanced', 'repository-commits', 'Commits per day',
      'A full year in a horizontal calendar with a piecewise visual map, Monday-first weeks and month labels.',
      ['full year', 'visualMap piecewise', 'firstDay', 'dayLabel', 'monthLabel', 'splitLine'], {
        title: { text: 'Commits per day', subtext: 'A small open-source project, 2026' },
        tooltip: { position: 'top' },
        visualMap: { type: 'piecewise', orient: 'horizontal', left: 'center', bottom: 24,
          pieces: [{ value: 0, label: 'none' }, { min: 1, max: 4 }, { min: 5, max: 9 }, { min: 10, max: 19 }, { min: 20 }],
          inRange: { color: ['rgba(128, 128, 128, 0.18)', '#99F6E4', '#2DD4BF', '#0D9488', '#115E59'] } },
        calendar: { range: '2026', top: 96, left: 40, right: 20, cellSize: ['auto', 18], dayLabel: { firstDay: 1, nameMap: 'en' },
          yearLabel: { show: false }, splitLine: { lineStyle: { color: 'rgba(128, 128, 128, 0.5)' } },
          itemStyle: { color: 'rgba(128, 128, 128, 0.06)', borderColor: 'rgba(128, 128, 128, 0.2)' } },
        series: [{ type: 'heatmap', coordinateSystem: 'calendar', data: year(4, 2026, 9, 0.25) }],
      }, { size: [960, 320] }),
    ex('showcase', 'practice-two-years', 'Two years of cello practice',
      'Two stacked calendars with rounded cells in the shared indigo-to-coral ramp, a gradient visual map and the year in rich text.',
      ['two calendars', 'calendarIndex', 'visualMap continuous', 'rounded cells', 'gradient ramp', 'yearLabel'], {
        title: { text: 'Two years of cello practice', subtext: 'Minutes per day', left: 24, top: 16 },
        tooltip: { position: 'top' },
        visualMap: { min: 0, max: 90, type: 'continuous', orient: 'horizontal', right: 24, top: 24, itemWidth: 12, itemHeight: 160,
          text: ['90 min', '0'], inRange: { color: ['rgba(128, 128, 128, 0.15)', '#C7D2FE', C.violet, C.indigo, C.coral] } },
        calendar: ['2025', '2026'].map((range, i) => ({
          range, top: 110 + i * 170, left: 70, right: 24, cellSize: ['auto', 16], splitLine: { show: false },
          dayLabel: { firstDay: 1, nameMap: ['S', 'M', 'T', 'W', 'T', 'F', 'S'], fontSize: 10 },
          monthLabel: { fontSize: 11 }, yearLabel: { position: 'left', margin: 36, fontSize: 18, fontWeight: 'bold', color: [C.violet, C.indigo][i] },
          itemStyle: { color: 'rgba(0, 0, 0, 0)', borderWidth: 3, borderColor: 'rgba(0, 0, 0, 0)', borderRadius: 4 } })),
        series: [2025, 2026].map((y, i) => ({ type: 'heatmap', coordinateSystem: 'calendar', calendarIndex: i,
          itemStyle: { borderRadius: 3, borderWidth: 2, borderColor: 'rgba(0, 0, 0, 0)' }, data: year(30 + i, y, 38 + i * 12, 0.2) })),
      }, { size: [960, 440] }),
  ],
};

export const effectScatter = {
  id: 'effect-scatter', title: 'Effect scatter', symbol: 'dot.radiowaves.left.and.right',
  summary: 'Scatter points with a ripple effect that draws attention to a few values.',
  examples: [
    ex('simple', 'sensor-alerts', 'Sensor alerts',
      'Five highlighted readings on value axes.',
      ['effectScatter', 'rippleEffect'], {
        title: { text: 'Sensor alerts' },
        xAxis: { type: 'value', name: 'Hour' },
        yAxis: { type: 'value', name: '°C' },
        series: [{ type: 'effectScatter', symbolSize: 16, rippleEffect: { scale: 3 }, data: [[2, 31], [7, 34], [11, 38], [15, 35], [21, 30]] }],
      }),
    ex('advanced', 'meteor-sightings', 'Meteor sightings',
      'All sightings as a plain scatter, with the five brightest highlighted by an effect scatter and labels.',
      ['scatter plus effectScatter', 'labels', 'symbol size', 'legend', 'stroke ripple'], (() => {
        const r = rng(14);
        const all = Array.from({ length: 60 }, () => [round(0.2 + r() * 3.6, 1), round(-0.4 + r() * 4.4, 1)]);
        const bright = [[0.6, -1.8], [1.5, -1.1], [2.3, -2.4], [3.0, -0.9], [3.6, -1.5]];
        return {
          title: { text: 'Meteor sightings', subtext: 'Duration and magnitude, one August night (brighter is lower)' },
          legend: { top: 8, right: 16 },
          xAxis: { type: 'value', name: 'seconds', nameLocation: 'middle', nameGap: 26 },
          yAxis: { type: 'value', name: 'magnitude', inverse: true, min: -3, max: 4 },
          grid: { left: 56, right: 32, top: 80, bottom: 48 },
          series: [
            { name: 'All sightings', type: 'scatter', symbolSize: 7, itemStyle: { opacity: 0.55 }, data: all },
            { name: 'Five brightest', type: 'effectScatter', symbolSize: 16, rippleEffect: { brushType: 'stroke', scale: 2.6 }, z: 3,
              label: { show: true, formatter: 'mag {@[1]}', position: 'right', distance: 10, fontSize: 11 }, data: bright },
          ],
        };
      })()),
    ex('showcase', 'drone-sweep', 'Drones on the radar sweep',
      'Contacts on a polar radar plot: a gradient sweep sector, quiet contacts as dots and alerts as coral effect scatters with halos.',
      ['polar coordinate', 'effectScatter on polar', 'gradient sweep', 'halo symbols', 'rich text labels', 'dark-friendly styling'], (() => {
        const r = rng(27);
        const quiet = Array.from({ length: 22 }, () => [round(0.8 + r() * 4, 2), Math.round(r() * 360)]);
        const alerts = [[3.6, 48, 'VX-12'], [1.9, 162, 'Kite'], [4.4, 296, 'Swift-3']];
        return {
          title: { text: 'Harbour airspace', subtext: 'Contacts within 5 km, alerts in coral', left: 24, top: 16 },
          polar: { radius: '78%', center: ['50%', '55%'] },
          angleAxis: { type: 'value', min: 0, max: 360, startAngle: 90, interval: 45, clockwise: true,
            axisLabel: { formatter: '{value}°' }, splitLine: { lineStyle: { color: rgba(C.teal, 0.25) } }, axisLine: { lineStyle: { color: rgba(C.teal, 0.6) } } },
          radiusAxis: { min: 0, max: 5, interval: 1, axisLabel: { formatter: '{value} km', fontSize: 10 }, splitLine: { lineStyle: { color: rgba(C.teal, 0.25), type: 'dashed' } }, axisLine: { show: false } },
          series: [
            { type: 'bar', coordinateSystem: 'polar', silent: true, barWidth: 0, data: [] },
            { name: 'Sweep', type: 'pie', silent: true, radius: [0, '78%'], center: ['50%', '55%'], startAngle: 90, clockwise: true, label: { show: false },
              data: [{ value: 38, itemStyle: { color: hgrad(rgba(C.teal, 0), rgba(C.teal, 0.35)) } }, { value: 322, itemStyle: { color: 'rgba(0, 0, 0, 0)' } }] },
            { name: 'Contacts', type: 'scatter', coordinateSystem: 'polar', symbolSize: 7, itemStyle: { color: C.teal, opacity: 0.85 }, data: quiet },
            { name: 'Halo', type: 'scatter', coordinateSystem: 'polar', symbolSize: 34, silent: true, itemStyle: { color: rgba(C.coral, 0.18), borderColor: rgba(C.coral, 0.5), borderWidth: 1 },
              data: alerts.map(([d, a]) => [d, a]) },
            { name: 'Alerts', type: 'effectScatter', coordinateSystem: 'polar', symbolSize: 13, rippleEffect: { scale: 3.5, brushType: 'stroke' },
              itemStyle: { color: C.coral, shadowBlur: 12, shadowColor: rgba(C.coral, 0.8) },
              label: { show: true, position: 'right', distance: 14, formatter: '{n|{b}}', rich: { n: { fontSize: 12, fontWeight: 'bold', color: '#fff', backgroundColor: C.coral, padding: [3, 6], borderRadius: 6 } } },
              data: alerts.map(([d, a, name]) => ({ name, value: [d, a] })) },
          ],
        };
      })(), { size: [640, 600] }),
  ],
};
// The polar placeholder series is unnecessary; drop it.
effectScatter.examples[2].spec.series.shift();
