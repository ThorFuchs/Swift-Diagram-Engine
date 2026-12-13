import { P, rng, normal, round, months, ex } from './util.mjs';

const MID = '#64748B';

const leaves = (pairs) => pairs.map(([name, value]) => ({ name, value }));
// The partition mark reads a value on every node, so parents carry the sum of their children.
const summed = (node) => {
  if (!node.children) return node;
  const children = node.children.map(summed);
  return { name: node.name, value: children.reduce((n, c) => n + c.value, 0), children };
};

const partition = {
  id: 'partition', title: 'Partition and sunburst', symbol: 'circle.circle',
  summary: 'Partition marks lay out a hierarchy as adjacent bands, as an icicle or, on a polar coordinate, a sunburst.',
  examples: [
    ex('simple', 'kitchen-cupboard', 'What is in the kitchen cupboard', 'An icicle chart: the partition mark on a plain coordinate.',
      ['partition mark', 'icicle layout', 'hierarchical data'], {
        type: 'partition',
        title: 'Items in the kitchen cupboard',
        data: [
          summed({
            name: 'Cupboard',
            children: [
              { name: 'Baking', children: leaves([['Flour', 4], ['Sugar', 3], ['Yeast', 1]]) },
              { name: 'Spices', children: leaves([['Cumin', 1], ['Paprika', 1], ['Pepper', 2]]) },
              { name: 'Tins', children: leaves([['Tomatoes', 5], ['Beans', 4]]) },
            ],
          }),
        ],
        encode: { value: 'value', name: 'name' },
        axis: false,
        legend: false,
        labels: [{ text: 'name', position: 'inside', fontSize: 11 }],
      }),
    ex('advanced', 'photo-library', 'Space used by a photo library', 'A sunburst: the partition mark on a polar coordinate with inner radius and inside labels that hide when they do not fit.',
      ['polar coordinate', 'sunburst', 'inside labels', 'overflowHide', 'innerRadius'], {
        type: 'partition',
        title: { title: 'Space used by a photo library', subtitle: 'Gigabytes by year and album' },
        data: [
          summed({
            name: 'Library',
            children: [
              { name: '2023', children: leaves([['Iceland trip', 18], ['Wedding', 26], ['Everyday', 11]]) },
              { name: '2024', children: leaves([['Garden', 7], ['Concerts', 14], ['Everyday', 12], ['Bike tour', 9]]) },
              { name: '2025', children: leaves([['New baby', 38], ['Everyday', 15]]) },
              { name: '2026', children: leaves([['Coast walk', 12], ['School play', 6], ['Everyday', 10]]) },
            ],
          }),
        ],
        encode: { value: 'value', name: 'name' },
        axis: false,
        legend: false,
        coordinate: { type: 'polar', innerRadius: 0.25 },
        scale: { color: { range: [P[0], P[1], P[2], P[3]] } },
        labels: [{ text: 'name', position: 'inside', fontSize: 10, fill: '#ffffff', transform: [{ type: 'overflowHide' }] }],
        style: { inset: 0.6 },
      }, { size: [640, 560] }),
    ex('showcase', 'conference-programme', 'A conference programme', 'A sunburst in the shared palette with tracks, sessions and talks, rounded segments and a centre caption.',
      ['sunburst', 'three levels', 'palette', 'centre text', 'rounded corners'], {
        type: 'view',
        title: { title: 'Open Source Summit, day one', subtitle: 'Minutes of talks per track and session' },
        children: [
          {
            type: 'partition',
            coordinate: { type: 'polar', innerRadius: 0.3 },
            data: [
              summed({
                name: 'Day one',
                children: [
                  { name: 'Web', children: [{ name: 'Morning', children: leaves([['Signals', 30], ['Edge', 25], ['A11y', 20]]) }, { name: 'Afternoon', children: leaves([['CSS', 30], ['Forms', 20]]) }] },
                  { name: 'Data', children: [{ name: 'Morning', children: leaves([['Streams', 35], ['Lakes', 25]]) }, { name: 'Afternoon', children: leaves([['Vectors', 30], ['Charts', 25], ['Ethics', 20]]) }] },
                  { name: 'Systems', children: [{ name: 'Morning', children: leaves([['Kernels', 40], ['eBPF', 25]]) }, { name: 'Afternoon', children: leaves([['Rust', 35], ['Builds', 20]]) }] },
                  { name: 'Community', children: [{ name: 'All day', children: leaves([['Mentoring', 30], ['Docs', 25], ['Funding', 25]]) }] },
                ],
              }),
            ],
            encode: { value: 'value', name: 'name' },
            axis: false,
            legend: false,
            scale: { color: { range: [P[0], P[1], P[2], P[4]] } },
            labels: [{ text: 'name', position: 'inside', fontSize: 10, fill: '#ffffff', fontWeight: 'bold', transform: [{ type: 'overflowHide' }] }],
            style: { inset: 1, radius: 4, fillOpacity: 0.92 },
          },
          { type: 'text', style: { text: '18 talks', x: '50%', y: '50%', fontSize: 22, fontWeight: 'bold', fill: '#6366F1', textAlign: 'center', textBaseline: 'bottom' } },
          { type: 'text', style: { text: '10:00-17:30', x: '50%', y: '50%', dy: 4, fontSize: 11, fill: MID, textAlign: 'center', textBaseline: 'top' } },
        ],
      }, { size: [640, 600] }),
  ],
};

const sankey = {
  id: 'sankey', title: 'Sankey', symbol: 'arrow.triangle.branch',
  summary: 'Sankey marks show flows between stages as links whose width is the quantity.',
  examples: [
    ex('simple', 'household-water', 'Where household water goes', 'Five flows from source to use with the sankey mark.',
      ['sankey mark', 'links data'], {
        type: 'sankey',
        title: 'Household water per day (litres)',
        data: {
          value: {
            links: [
              { source: 'Mains', target: 'Kitchen', value: 40 }, { source: 'Mains', target: 'Bathroom', value: 90 },
              { source: 'Rain barrel', target: 'Garden', value: 30 }, { source: 'Mains', target: 'Garden', value: 10 },
              { source: 'Mains', target: 'Laundry', value: 25 },
            ],
          },
        },
      }),
    ex('advanced', 'school-energy', 'Energy flows of a school', 'Three stages of flow with node alignment, padding, bold labels and translucent links.',
      ['multi-stage flow', 'nodeAlign', 'nodePadding', 'links coloured by source', 'link opacity'], {
        type: 'sankey',
        title: { title: 'Energy flows of a secondary school', subtitle: 'Megawatt-hours per year, from supply to use' },
        data: {
          value: {
            links: [
              { source: 'Grid', target: 'Electricity', value: 210 }, { source: 'Rooftop solar', target: 'Electricity', value: 95 },
              { source: 'Gas', target: 'Heat', value: 380 }, { source: 'Heat pump', target: 'Heat', value: 120 }, { source: 'Electricity', target: 'Heat pump', value: 40 },
              { source: 'Electricity', target: 'Lighting', value: 85 }, { source: 'Electricity', target: 'Computers', value: 70 }, { source: 'Electricity', target: 'Kitchen', value: 55 },
              { source: 'Electricity', target: 'Sports hall', value: 55 },
              { source: 'Heat', target: 'Classrooms', value: 310 }, { source: 'Heat', target: 'Sports hall', value: 120 }, { source: 'Heat', target: 'Hot water', value: 70 },
            ],
          },
        },
        layout: { nodeAlign: 'justify', nodePadding: 0.04 },
        encode: { linkColor: '{a.source.key}' },
        scale: { color: { range: P } },
        style: { labelSpacing: 6, labelFontSize: 11, labelFontWeight: 'bold', nodeLineWidth: 0, linkFillOpacity: 0.3 },
      }),
    ex('showcase', 'festival-visitors', 'How festival visitors spent their evening', 'Flows from gate to stage to food court in the shared palette, with wide nodes, rounded labels and soft links.',
      ['sankey', 'palette', 'links coloured by source', 'nodeWidth', 'linkFillOpacity', 'label spacing'], {
        type: 'sankey',
        title: { title: 'An evening at the Riverside Folk Festival', subtitle: 'Visitors tracked by wristband from gate to first stage to where they ate, Saturday' },
        data: {
          value: {
            links: [
              { source: 'North gate', target: 'Main stage', value: 1800 }, { source: 'North gate', target: 'Tent stage', value: 900 },
              { source: 'River gate', target: 'Main stage', value: 1200 }, { source: 'River gate', target: 'Acoustic barn', value: 1100 },
              { source: 'Camp gate', target: 'Tent stage', value: 700 }, { source: 'Camp gate', target: 'Acoustic barn', value: 500 },
              { source: 'Main stage', target: 'Street food', value: 1700 }, { source: 'Main stage', target: 'Picnic lawn', value: 900 }, { source: 'Main stage', target: 'Went home', value: 400 },
              { source: 'Tent stage', target: 'Street food', value: 800 }, { source: 'Tent stage', target: 'Beer garden', value: 800 },
              { source: 'Acoustic barn', target: 'Picnic lawn', value: 700 }, { source: 'Acoustic barn', target: 'Beer garden', value: 600 }, { source: 'Acoustic barn', target: 'Went home', value: 300 },
            ],
          },
        },
        layout: { nodeAlign: 'justify', nodeWidth: 0.02, nodePadding: 0.05 },
        encode: { linkColor: '{a.source.key}' },
        scale: { color: { range: [P[0], P[5], P[1], P[2], P[4], P[3], P[6], MID, '#14B8A6', '#A78BFA'] } },
        style: { labelSpacing: 8, labelFontSize: 12, labelFontWeight: 'bold', nodeLineWidth: 0, nodeRadius: 3, linkFillOpacity: 0.28 },
      }, { size: [760, 500] }),
  ],
};

const chord = {
  id: 'chord', title: 'Chord', symbol: 'circle.dashed.inset.filled',
  summary: 'Chord marks connect groups around a circle with ribbons sized by flow.',
  examples: [
    ex('simple', 'book-swaps', 'Book swaps between friends', 'Four people and the books they lent each other, with the chord mark.',
      ['chord mark', 'links data'], {
        type: 'chord',
        title: 'Books lent between four friends',
        data: {
          value: {
            links: [
              { source: 'Ada', target: 'Ben', value: 6 }, { source: 'Ben', target: 'Cleo', value: 4 }, { source: 'Cleo', target: 'Dan', value: 5 },
              { source: 'Dan', target: 'Ada', value: 3 }, { source: 'Ada', target: 'Cleo', value: 2 },
            ],
          },
        },
      }),
    ex('advanced', 'student-exchange', 'A student exchange network', 'Six universities with exchange flows, a custom colour range, label styling and node thickness.',
      ['chord layout', 'nodeWidthRatio', 'colour range', 'label styling', 'link opacity'], {
        type: 'chord',
        title: { title: 'Exchange students between six universities', subtitle: 'Students per year; ribbons start at the sending university' },
        data: {
          value: {
            links: [
              ['Aldridge', 'Brenmoor', 24], ['Aldridge', 'Carrow', 12], ['Aldridge', 'Dunlin', 8], ['Brenmoor', 'Aldridge', 18], ['Brenmoor', 'Easton', 15],
              ['Carrow', 'Fellgate', 20], ['Carrow', 'Brenmoor', 9], ['Dunlin', 'Easton', 14], ['Dunlin', 'Aldridge', 11], ['Easton', 'Fellgate', 10],
              ['Easton', 'Carrow', 7], ['Fellgate', 'Dunlin', 16], ['Fellgate', 'Aldridge', 6],
            ].map(([source, target, value]) => ({ source, target, value })),
          },
        },
        layout: { nodeWidthRatio: 0.06, nodePaddingRatio: 0.04 },
        scale: { color: { range: P } },
        style: { labelFontSize: 12, labelFontWeight: 'bold', linkFillOpacity: 0.45 },
      }, { size: [640, 600] }),
    ex('showcase', 'trade-winds', 'Trade between island ports', 'A chord diagram of cargo between seven ports in the shared palette, with thick arcs and soft ribbons.',
      ['chord', 'palette', 'thick nodes', 'soft ribbons', 'title and subtitle'], {
        type: 'chord',
        title: { title: 'Cargo between the Seven Harbours', subtitle: 'Containers shipped per month between island ports of an imaginary archipelago' },
        data: {
          value: {
            links: [
              ['Port Ember', 'Saltreach', 320], ['Port Ember', 'Kelpmouth', 140], ['Saltreach', 'Gullhaven', 260], ['Saltreach', 'Port Ember', 180],
              ['Kelpmouth', 'Driftwood', 210], ['Kelpmouth', 'Saltreach', 90], ['Gullhaven', 'Lanternby', 240], ['Gullhaven', 'Port Ember', 120],
              ['Driftwood', 'Moonquay', 150], ['Driftwood', 'Gullhaven', 70], ['Lanternby', 'Moonquay', 190], ['Lanternby', 'Kelpmouth', 110],
              ['Moonquay', 'Port Ember', 230], ['Moonquay', 'Saltreach', 60],
            ].map(([source, target, value]) => ({ source, target, value })),
          },
        },
        layout: { nodeWidthRatio: 0.09, nodePaddingRatio: 0.05 },
        scale: { color: { range: P } },
        paddingLeft: 40,
        paddingRight: 40,
        style: { labelFontSize: 12, labelFontWeight: 'bold', linkFillOpacity: 0.32, nodeFillOpacity: 0.95 },
      }, { size: [680, 640] }),
  ],
};

const bandLinks = [
  ['Ava', 'Bo'], ['Ava', 'Cy'], ['Bo', 'Dee'], ['Cy', 'Sol'], ['Dee', 'Sol'], ['Ava', 'Eli'], ['Eli', 'Fay'], ['Fay', 'Gus'], ['Gus', 'Hal'],
  ['Hal', 'Rae'], ['Eli', 'Rae'], ['Ivy', 'Jem'], ['Jem', 'Kit'], ['Kit', 'Lou'], ['Lou', 'Max'], ['Max', 'Tam'], ['Ivy', 'Tam'], ['Hal', 'Ivy'],
  ['Nia', 'Oz'], ['Oz', 'Pia'], ['Pia', 'Quin'], ['Quin', 'Nia'], ['Max', 'Nia'], ['Dee', 'Oz'], ['Kit', 'Gus'], ['Ava', 'Sol'], ['Bo', 'Cy'],
  ['Jem', 'Lou'], ['Eli', 'Hal'], ['Oz', 'Quin'],
];

const forceGraph = {
  id: 'force-graph', title: 'Force graph', symbol: 'point.3.filled.connected.trianglepath.dotted',
  summary: 'Force graph marks place nodes with a force simulation; the bundled engine seeds it, so layouts repeat exactly.',
  examples: [
    ex('simple', 'reading-club', 'A reading club\'s friendships', 'Seven members and who introduced whom, laid out by the force simulation.',
      ['forceGraph mark', 'nodes and links', 'node labels', 'deterministic layout'], {
        type: 'forceGraph',
        title: 'Who introduced whom to the reading club',
        data: {
          value: {
            nodes: ['Ines', 'Jon', 'Kai', 'Lena', 'Milo', 'Nora', 'Omar'].map((id) => ({ id })),
            links: [['Ines', 'Jon'], ['Ines', 'Kai'], ['Jon', 'Lena'], ['Kai', 'Milo'], ['Kai', 'Nora'], ['Nora', 'Omar']].map(([source, target]) => ({ source, target })),
          },
        },
        encode: { nodeColor: 'id' },
        insetTop: 30,
        insetBottom: 20,
        insetLeft: 30,
        insetRight: 30,
        nodeLabels: [{ text: 'id', dy: -12, textAlign: 'center' }],
      }),
    ex('advanced', 'band-collaborations', 'Collaborations in a local music scene', 'Twenty musicians coloured by genre and sized by how many people they have played with.',
      ['node colour by group', 'node size by degree', 'node labels', 'link styling', 'inset'], {
        type: 'forceGraph',
        title: { title: 'Who has played with whom', subtitle: 'Colour shows the main genre: jazz indigo, folk teal, rock coral, electronic violet; size shows collaborators' },
        data: {
          value: {
            nodes: [
              ['Ava', 'Jazz'], ['Bo', 'Jazz'], ['Cy', 'Jazz'], ['Dee', 'Jazz'], ['Eli', 'Folk'], ['Fay', 'Folk'], ['Gus', 'Folk'], ['Hal', 'Folk'],
              ['Ivy', 'Rock'], ['Jem', 'Rock'], ['Kit', 'Rock'], ['Lou', 'Rock'], ['Max', 'Rock'], ['Nia', 'Electronic'], ['Oz', 'Electronic'],
              ['Pia', 'Electronic'], ['Quin', 'Electronic'], ['Rae', 'Folk'], ['Sol', 'Jazz'], ['Tam', 'Rock'],
            ].map(([id, genre]) => ({ id, genre, collaborations: bandLinks.filter((l) => l.includes(id)).length })),
            links: bandLinks.map(([source, target]) => ({ source, target })),
          },
        },
        encode: { nodeColor: 'genre', nodeSize: 'collaborations' },
        scale: { color: { domain: ['Jazz', 'Folk', 'Rock', 'Electronic'], range: [P[0], P[1], P[2], P[4]] }, size: { range: [8, 20] } },
        insetTop: 30,
        insetBottom: 20,
        insetLeft: 20,
        insetRight: 20,
        style: { linkStroke: MID, linkStrokeOpacity: 0.5, nodeLineWidth: 0 },
        nodeLabels: [{ text: 'id', fontSize: 10, dy: -14, textAlign: 'center' }],
      }),
    ex('showcase', 'package-dependencies', 'Dependencies of an open-source toolkit', 'Packages sized by downloads and coloured by layer, with soft links and labels, in the shared palette.',
      ['node size encoding', 'node colour by layer', 'palette', 'node labels', 'soft links', 'inset'], {
        type: 'forceGraph',
        title: { title: 'Inside the Lattice toolkit', subtitle: 'Node size shows weekly downloads; core indigo, interface teal, network sky, tooling coral' },
        data: {
          value: {
            nodes: [
              ['core', 'Core', 90], ['events', 'Core', 55], ['store', 'Core', 60], ['schema', 'Core', 40],
              ['ui', 'Interface', 70], ['icons', 'Interface', 30], ['forms', 'Interface', 45], ['charts', 'Interface', 35], ['themes', 'Interface', 25],
              ['http', 'Network', 50], ['sync', 'Network', 30], ['auth', 'Network', 35],
              ['cli', 'Tooling', 40], ['test-kit', 'Tooling', 30], ['lint', 'Tooling', 20], ['docs', 'Tooling', 15],
            ].map(([id, layer, downloads]) => ({ id, layer, downloads })),
            links: [
              ['events', 'core'], ['store', 'core'], ['store', 'events'], ['schema', 'core'], ['ui', 'core'], ['ui', 'events'], ['icons', 'ui'],
              ['forms', 'ui'], ['forms', 'schema'], ['charts', 'ui'], ['themes', 'ui'], ['http', 'core'], ['sync', 'http'], ['sync', 'store'],
              ['auth', 'http'], ['cli', 'core'], ['cli', 'schema'], ['test-kit', 'core'], ['lint', 'cli'], ['docs', 'cli'], ['docs', 'themes'],
            ].map(([source, target]) => ({ source, target })),
          },
        },
        encode: { nodeColor: 'layer', nodeSize: 'downloads' },
        scale: { color: { domain: ['Core', 'Interface', 'Network', 'Tooling'], range: [P[0], P[1], P[5], P[2]] }, size: { range: [10, 34] } },
        insetTop: 40,
        insetBottom: 30,
        insetLeft: 30,
        insetRight: 30,
        style: { linkStroke: MID, linkStrokeOpacity: 0.45, linkLineWidth: 1.5, nodeLineWidth: 0, nodeFillOpacity: 0.92 },
        nodeLabels: [{ text: 'id', fontSize: 11, fontWeight: 'bold', fill: MID, dy: -22, textAlign: 'center' }],
      }, { size: [760, 560] }),
  ],
};

const recipeTree = {
  name: 'Bread',
  children: [
    { name: 'Yeasted', children: [{ name: 'Sandwich loaf' }, { name: 'Brioche' }, { name: 'Focaccia' }] },
    { name: 'Sourdough', children: [{ name: 'Country loaf' }, { name: 'Rye' }] },
    { name: 'Quick breads', children: [{ name: 'Soda bread' }, { name: 'Cornbread' }, { name: 'Scones' }] },
    { name: 'Flatbreads', children: [{ name: 'Naan' }, { name: 'Tortilla' }] },
  ],
};

const tree = {
  id: 'tree', title: 'Tree', symbol: 'list.bullet.indent',
  summary: 'Tree marks lay out a hierarchy as nodes joined by smooth links, growing upwards or, transposed, left to right.',
  examples: [
    ex('simple', 'family-recipes', 'Kinds of bread', 'A small hierarchy drawn by the tree mark in its default upward orientation, with node labels.',
      ['tree mark', 'hierarchical data', 'node labels'], {
        type: 'view',
        title: 'Kinds of bread',
        insetTop: 24,
        insetLeft: 30,
        insetRight: 30,
        children: [
          {
            type: 'tree',
            data: { value: recipeTree },
            nodeLabels: [{ text: 'name', dy: -10, textAlign: 'center', fontSize: 11 }],
          },
        ],
      }),
    ex('advanced', 'support-site', 'Pages of a help centre', 'A left-to-right tree: the tree mark inside a view with a transposed coordinate, styled nodes and links.',
      ['transpose coordinate', 'left-to-right layout', 'node styling', 'link styling', 'node labels'], {
        type: 'view',
        title: { title: 'Structure of a help centre', subtitle: 'Sections and their pages' },
        coordinate: { transform: [{ type: 'transpose' }] },
        paddingRight: 70,
        children: [
          {
            type: 'tree',
            data: {
              value: {
                name: 'Help',
                children: [
                  { name: 'Getting started', children: [{ name: 'Install' }, { name: 'Sign in' }, { name: 'First project' }] },
                  { name: 'Account', children: [{ name: 'Billing' }, { name: 'Privacy' }] },
                  { name: 'Projects', children: [{ name: 'Create' }, { name: 'Share' }, { name: 'Archive' }] },
                  { name: 'Troubleshooting', children: [{ name: 'Sync errors' }, { name: 'Working offline' }] },
                ],
              },
            },
            encode: { nodeSize: 6 },
            style: { nodeFill: P[0], nodeStroke: P[0], linkStroke: MID, linkStrokeOpacity: 0.6, linkLineWidth: 1.5 },
            nodeLabels: [{ text: 'name', dx: 10, textAlign: 'start', textBaseline: 'middle', fontSize: 11 }],
          },
        ],
      }, { size: [760, 440] }),
    ex('showcase', 'language-family', 'A family of invented languages', 'An upward-growing family tree with nodes coloured by generation in the shared palette and bold labels.',
      ['tree mark', 'node colour by depth', 'palette', 'node size', 'link styling'], {
        type: 'view',
        title: { title: 'The Elarin language family', subtitle: 'Branches and daughter languages of a constructed-language project, growing from the proto-language' },
        insetTop: 28,
        insetLeft: 30,
        insetRight: 30,
        children: [{
        type: 'tree',
        data: {
          value: {
            name: 'Proto-Elarin',
            children: [
              { name: 'Northern', children: [{ name: 'Vessic', children: [{ name: 'Vesk' }, { name: 'Lirr' }] }, { name: 'Torran' }, { name: 'Ul' }] },
              { name: 'Coastal', children: [{ name: 'Marisk' }, { name: 'Sennai', children: [{ name: 'Osse' }, { name: 'Penn' }] }] },
              { name: 'Highland', children: [{ name: 'Krev' }, { name: 'Odhra' }, { name: 'Pell' }, { name: 'Zun' }] },
              { name: 'Isolates', children: [{ name: 'Quen' }, { name: 'Ristel' }] },
            ],
          },
        },
        encode: { nodeSize: 9, nodeColor: 'depth' },
        scale: { nodeColor: { type: 'ordinal', domain: [0, 1, 2, 3], range: [P[2], P[0], P[1], P[5]] } },
        style: { linkStroke: P[4], linkStrokeOpacity: 0.45, linkLineWidth: 2.5, nodeLineWidth: 0 },
        nodeLabels: [{ text: 'name', dy: -14, textAlign: 'center', fontSize: 11, fill: MID, fontWeight: 'bold' }],
        }],
      }, { size: [760, 560] }),
  ],
};

const gauge = {
  id: 'gauge', title: 'Gauge', symbol: 'gauge.with.dots.needle.67percent',
  summary: 'Gauge marks show one value against a scale, with optional threshold bands.',
  examples: [
    ex('simple', 'reading-goal', 'Reading goal', 'One value out of a total with the default gauge.',
      ['gauge mark', 'target and total'], {
        type: 'gauge',
        title: 'Books read towards a yearly goal of 40',
        data: { value: { target: 27, total: 40, name: 'Books' } },
        legend: false,
      }),
    ex('advanced', 'server-load', 'Server load with thresholds', 'Three threshold bands with a custom colour range and a formatted centre text.',
      ['thresholds', 'colour range', 'text content', 'pointer styling'], {
        type: 'gauge',
        title: { title: 'Build server load', subtitle: 'Share of CPU in use, last five minutes' },
        data: { value: { target: 0.68, total: 1, name: 'Load', thresholds: [0.5, 0.8, 1] } },
        legend: false,
        scale: { color: { range: [P[1], P[3], P[6]] } },
        style: { textContent: "{'68% busy'}", textFontSize: 22, textFill: MID, pointerStroke: MID, pinStroke: MID },
      }),
    ex('showcase', 'air-quality', 'Air quality index', 'A five-band gauge in a softened shared palette with rounded arcs and a large readout.',
      ['five thresholds', 'palette', 'rounded arcs', 'custom text', 'pin styling'], {
        type: 'gauge',
        title: { title: 'Air quality right now', subtitle: 'Index for the city centre, 0 to 300' },
        data: { value: { target: 112, total: 300, name: 'AQI', thresholds: [50, 100, 150, 200, 300] } },
        legend: false,
        scale: { color: { range: [P[1], '#14B8A6', P[3], P[2], P[6]] } },
        style: {
          arcLineWidth: 0, arcRadius: 6, textContent: "{'112 · moderate'}", textFontSize: 24, textFontWeight: 'bold', textFill: '#F59E0B',
          pointerStroke: MID, pointerLineWidth: 3, pinStroke: MID, pinFill: '#F59E0B', pinR: 8,
        },
      }),
  ],
};

const liquid = {
  id: 'liquid', title: 'Liquid fill', symbol: 'drop.fill',
  summary: 'Liquid marks show one share as a wave filling a shape.',
  examples: [
    ex('simple', 'water-tank', 'Rain tank level', 'One percentage in the default liquid shape.',
      ['liquid mark', 'single value'], {
        type: 'liquid',
        title: 'Rain tank level',
        data: 0.64,
        style: { contentFill: '#ffffff' },
      }),
    ex('advanced', 'fundraiser', 'A fundraiser thermometer', 'A rectangular liquid with a tight outline, a custom colour, wave settings and text.',
      ['rect shape', 'outline', 'wave length', 'content text', 'fill colour'], {
        type: 'liquid',
        title: { title: 'Library roof fundraiser', subtitle: '€18,600 of €24,000 raised' },
        data: 0.775,
        style: {
          shape: 'rect', fill: P[1], stroke: P[1], outlineBorder: 3, outlineDistance: 0, waveLength: 140,
          contentText: '78%', contentFill: '#ffffff', contentFontSize: 40, contentFontWeight: 'bold',
        },
      }, { size: [420, 480] }),
    ex('showcase', 'coffee-pin', 'Today\'s coffee beans', 'A pin-shaped liquid in the shared palette with gradient fill, thick outline and a caption.',
      ['pin shape', 'gradient fill', 'outline styling', 'content text', 'palette'], {
        type: 'liquid',
        title: { title: 'Beans left in the office grinder', subtitle: 'Refill at 25%' },
        data: 0.58,
        style: {
          shape: 'pin', fill: 'l(90) 0:#818CF8 1:#4F46E5', stroke: P[0], outlineBorder: 4, outlineDistance: 0, waveLength: 110,
          contentText: '58%', contentFill: '#ffffff', contentFontSize: 34, contentFontWeight: 'bold',
        },
      }, { size: [480, 520] }),
  ],
};

// G2 does not pass a dark theme to the axes inside facets and space compositions; mid-tone axes read on both.
const axisMid = { labelFill: MID, labelFillOpacity: 1, titleFill: MID, lineStroke: MID, tickStroke: MID, gridStroke: MID, gridStrokeOpacity: 0.25 };

const facetData = () => {
  const r = rng(101);
  const out = [];
  for (const market of ['Harbour market', 'Hill market', 'Station market']) {
    for (const stall of ['Bakery', 'Cheese', 'Flowers', 'Fruit']) {
      out.push({ market, stall, sales: Math.round(80 + r() * 140) });
    }
  }
  return out;
};

const facet = {
  id: 'facet', title: 'Facets', symbol: 'square.grid.3x2',
  summary: 'FacetRect and repeatMatrix split data into small multiples that share scales.',
  examples: [
    ex('simple', 'market-stalls', 'Sales at three markets', 'facetRect splits one bar chart into three columns by market.',
      ['facetRect', 'small multiples', 'shared scales'], {
        type: 'facetRect',
        title: 'Saturday sales by stall (€)',
        data: facetData(),
        encode: { x: 'market' },
        paddingLeft: 50,
        paddingBottom: 40,
        children: [{ type: 'interval', encode: { x: 'stall', y: 'sales' } }],
      }, { darkSafe: false }),
    ex('advanced', 'penguin-measurements', 'Measurements of three penguin colonies', 'A repeatMatrix scatter-plot matrix of three measurements, coloured by colony.',
      ['repeatMatrix', 'scatter-plot matrix', 'colour by group', 'palette', 'shared legend'], {
        type: 'repeatMatrix',
        title: { title: 'Measurements of penguins at three colonies', subtitle: 'Every pair of measurements, 45 birds' },
        data: (() => {
          const r = rng(111);
          const colonies = [['North Cape', 46, 17, 4.1], ['Ice Shelf', 39, 18.5, 3.6], ['Rock Bay', 48, 15, 5.0]];
          return colonies.flatMap(([colony, bill, depth, mass]) => Array.from({ length: 15 }, () => ({
            colony, bill: round(normal(r, bill, 2), 1), depth: round(normal(r, depth, 0.8), 1), mass: round(normal(r, mass, 0.35), 2),
          })));
        })(),
        encode: { position: ['bill', 'depth', 'mass'] },
        paddingLeft: 60,
        paddingBottom: 50,
        children: [{ type: 'point', encode: { color: 'colony' }, scale: { color: { range: [P[0], P[1], P[2]] } }, style: { fillOpacity: 0.7, r: 3 } }],
      }, { darkSafe: false, size: [720, 620] }),
    ex('showcase', 'city-seasons', 'Seasons in four cities', 'A 2 × 2 grid of temperature areas with facetRect rows and columns, the shared palette and per-panel colours.',
      ['facetRect rows and columns', 'area and line layers', 'palette', 'shared y scale', 'mid-tone axes'], {
        type: 'facetRect',
        title: { title: 'Seasons in four imaginary cities', subtitle: 'Average daily high per month (1 = January), °C' },
        data: (() => {
          const cities = [['Aurelia', 'Coast', 'North', 6, 22], ['Borealis', 'Inland', 'North', -4, 24], ['Corallis', 'Coast', 'South', 18, 29], ['Dunerra', 'Inland', 'South', 14, 38]];
          return cities.flatMap(([city, setting, region, low, high]) => months.map((month, i) => ({
            city, setting, region, month: i + 1, high: round(low + (high - low) * (0.5 - 0.5 * Math.cos(((i - (region === 'South' ? 6 : 0)) / 12) * 2 * Math.PI)), 1),
          })));
        })(),
        encode: { x: 'setting', y: 'region' },
        paddingLeft: 50,
        paddingBottom: 36,
        axis: { y: { title: false, labelFill: MID }, x: { title: false, labelFill: MID } },
        children: [
          {
            type: 'area', encode: { x: 'month', y: 'high', color: 'city', shape: 'smooth' },
            scale: { color: { domain: ['Aurelia', 'Borealis', 'Corallis', 'Dunerra'], range: [P[0], P[1], P[2], P[3]] }, x: { domain: [1, 12] } },
            style: { fillOpacity: 0.2 }, legend: { color: { position: 'top', title: false } },
            axis: { x: { ...axisMid, title: false, tickCount: 6 }, y: { ...axisMid, title: false } },
          },
          {
            type: 'line', encode: { x: 'month', y: 'high', color: 'city', shape: 'smooth' },
            scale: { color: { domain: ['Aurelia', 'Borealis', 'Corallis', 'Dunerra'], range: [P[0], P[1], P[2], P[3]] } },
            axis: { x: { ...axisMid, title: false, tickCount: 6 }, y: { ...axisMid, title: false } },
            style: { lineWidth: 2.5 },
          },
        ],
      }, { size: [760, 560] }),
  ],
};

// Compositions: G2 does not pass the root theme to spaceFlex/spaceLayer children, so text is styled explicitly here.
const composition = {
  id: 'composition', title: 'Layer and flex compositions', symbol: 'rectangle.split.2x1',
  summary: 'SpaceLayer stacks views on top of each other and spaceFlex places them side by side or in columns.',
  examples: [
    ex('simple', 'two-panels', 'Two panels side by side', 'spaceFlex places a column chart and a line chart next to each other.',
      ['spaceFlex', 'side by side'], {
        type: 'spaceFlex',
        children: [
          { type: 'interval', data: [['Q1', 12], ['Q2', 18], ['Q3', 15], ['Q4', 22]].map(([quarter, orders]) => ({ quarter, orders })), encode: { x: 'quarter', y: 'orders' } },
          { type: 'line', data: [['Q1', 3.1], ['Q2', 3.6], ['Q3', 3.4], ['Q4', 4.2]].map(([quarter, rating]) => ({ quarter, rating })), encode: { x: 'quarter', y: 'rating' } },
        ],
      }, { darkSafe: false }),
    ex('advanced', 'cafe-week', 'A week at a café', 'spaceFlex with ratios: a wide hourly line next to a narrow breakdown, with explicit mid-tone text so both read on dark backgrounds.',
      ['spaceFlex ratio', 'nested views', 'explicit axis colours', 'palette', 'per-view titles'], {
        type: 'spaceFlex',
        ratio: [2, 1],
        children: [
          {
            type: 'view',
            title: { title: 'Customers per hour', titleFill: MID, subtitle: 'Average weekday', subtitleFill: MID },
            data: [7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18].map((h, i) => ({ hour: `${h}:00`, customers: [8, 26, 31, 18, 15, 34, 29, 14, 12, 19, 22, 9][i] })),
            axis: { x: { ...axisMid, title: false, labelAutoHide: true }, y: { ...axisMid, title: false } },
            children: [
              { type: 'area', encode: { x: 'hour', y: 'customers', shape: 'smooth' }, style: { fill: P[0], fillOpacity: 0.15 } },
              { type: 'line', encode: { x: 'hour', y: 'customers', shape: 'smooth' }, style: { stroke: P[0], lineWidth: 2 } },
            ],
          },
          {
            type: 'interval',
            title: { title: 'Orders by type', titleFill: MID, subtitle: 'Share of the week', subtitleFill: MID },
            data: [['Coffee', 54], ['Tea', 14], ['Pastry', 21], ['Lunch', 11]].map(([item, share]) => ({ item, share })),
            encode: { x: 'item', y: 'share', color: 'item' },
            scale: { color: { range: [P[2], P[1], P[3], P[4]] } },
            axis: { x: { ...axisMid, title: false }, y: { ...axisMid, title: false, labelFormatter: '~d' } },
            legend: false,
            style: { radiusTopLeft: 4, radiusTopRight: 4 },
          },
        ],
      }),
    ex('showcase', 'running-dashboard', 'A runner\'s month', 'A small dashboard: spaceFlex columns and rows, with spaceLayer overlaying a donut on the distance chart, all in the shared palette.',
      ['spaceFlex rows and columns', 'spaceLayer overlay', 'dashboard', 'palette', 'explicit text colours'], {
        type: 'spaceFlex',
        direction: 'col',
        ratio: [1.25, 1],
        children: [
          {
            type: 'spaceLayer',
            children: [
              {
                type: 'rect',
                title: { title: 'Kilometres per day, March', titleFill: MID, subtitle: '182 km in 23 runs', subtitleFill: MID },
                data: Array.from({ length: 31 }, (_, d) => ({ from: d + 0.62, to: d + 1.38, zero: 0, km: [5, 0, 8, 6, 0, 12, 21, 6, 0, 8, 5, 0, 10, 18, 5, 0, 7, 6, 0, 11, 24, 0, 6, 8, 0, 9, 5, 0, 7, 10, 0][d] })),
                encode: { x: ['from', 'to'], y: ['zero', 'km'], color: "{a.km >= 18 ? 'Long run' : 'Easy run'}" },
                scale: { color: { domain: ['Easy run', 'Long run'], range: [P[5], P[0]] }, x: { domain: [0.5, 31.5], nice: false }, y: { domain: [0, 30] } },
                axis: { x: { ...axisMid, title: 'Day', tickCount: 6 }, y: { ...axisMid, title: false } },
                legend: { color: { position: 'top', title: false, itemLabelFill: MID } },
                style: { radiusTopLeft: 3, radiusTopRight: 3 },
                paddingRight: 220,
              },
              {
                type: 'view',
                coordinate: { type: 'theta', innerRadius: 0.62 },
                paddingLeft: 540,
                paddingTop: 40,
                paddingBottom: 16,
                children: [
                  {
                    type: 'interval',
                    data: [['Road', 104], ['Trail', 52], ['Track', 26]].map(([surface, km]) => ({ surface, km })),
                    encode: { y: 'km', color: 'surface' },
                    transform: [{ type: 'stackY' }],
                    scale: { color: { range: [P[1], P[3], P[2]] } },
                    legend: false,
                    style: { inset: 1, radius: 3 },
                    labels: [{ text: 'surface', position: 'inside', fontSize: 10, fill: '#ffffff', fontWeight: 'bold' }],
                  },
                  { type: 'text', style: { text: 'By surface', x: '50%', y: '50%', fontSize: 11, fill: MID, textAlign: 'center', textBaseline: 'middle' } },
                ],
              },
            ],
          },
          {
            type: 'spaceFlex',
            ratio: [1, 1],
            children: [
              {
                type: 'view',
                title: { title: 'Average pace (min/km)', titleFill: MID },
                data: [['W1', 5.9], ['W2', 5.7], ['W3', 5.6], ['W4', 5.4], ['W5', 5.35]].map(([week, pace]) => ({ week, pace })),
                axis: { x: { ...axisMid, title: false }, y: { ...axisMid, title: false } },
                scale: { y: { domain: [5, 6.2] } },
                children: [
                  { type: 'line', encode: { x: 'week', y: 'pace' }, style: { stroke: P[1], lineWidth: 2.5 } },
                  { type: 'point', encode: { x: 'week', y: 'pace', shape: 'point' }, style: { fill: P[1], r: 4, lineWidth: 0 } },
                ],
              },
              {
                type: 'interval',
                title: { title: 'Sleep before runs (h)', titleFill: MID },
                data: [['Mon', 7.2], ['Tue', 6.8], ['Wed', 7.5], ['Thu', 6.4], ['Fri', 7.9], ['Sat', 8.4], ['Sun', 7.7]].map(([day, hours]) => ({ day, hours })),
                encode: { x: 'day', y: 'hours' },
                axis: { x: { ...axisMid, title: false }, y: { ...axisMid, title: false } },
                style: { fill: P[4], radiusTopLeft: 4, radiusTopRight: 4 },
              },
            ],
          },
        ],
      }, { size: [760, 600] }),
  ],
};

export default [partition, sankey, chord, forceGraph, tree, gauge, liquid, facet, composition];
