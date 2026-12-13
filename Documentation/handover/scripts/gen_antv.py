#!/usr/bin/env python3
"""Writes the AntV G2 gallery examples with invented, seeded data."""
import json, math, os, random

OUT = '/home/user/swift-diagram-gallery/Sources/DiagramGallery/Resources/Examples/antv'
os.makedirs(OUT, exist_ok=True)
R = random.Random(4242)
files = {}


def r1(x, n=1):
    return round(x, n)


def title(t, sub):
    return {'title': t, 'subtitle': sub}


# ---------- Comparisons ----------
museums = ['Harbour Gallery', 'Science Hall', 'Natural History', 'Modern Art', 'Maritime']
seasons = ['Spring', 'Summer', 'Autumn', 'Winter']
rows = []
for m, b in zip(museums, [42, 65, 58, 37, 24]):
    for si, s in enumerate(seasons):
        f = [1.0, 1.45, 0.9, 0.7][si] * (1.2 if m == 'Maritime' and s == 'Summer' else 1)
        rows.append({'museum': m, 'season': s, 'visitors': round(b * f + R.uniform(-4, 4))})
files['dodged-bars.json'] = {
    'type': 'interval',
    'title': title('Museum attendance by season', 'Thousands of visitors in 2026, grouped with dodgeX'),
    'data': rows,
    'encode': {'x': 'museum', 'y': 'visitors', 'color': 'season'},
    'transform': [{'type': 'dodgeX'}],
    'scale': {'color': {'range': ['#7bc96f', '#f6c445', '#e0803a', '#5b8ff9']}},
    'axis': {'x': {'title': False}, 'y': {'title': 'Visitors (thousands)'}},
    'legend': {'color': {'position': 'top', 'layout': {'justifyContent': 'center'}}},
    'style': {'radiusTopLeft': 3, 'radiusTopRight': 3},
    'labels': [{'text': 'visitors', 'position': 'top', 'fontSize': 9, 'dy': -2}],
}

langs = [('Python', 1210), ('JavaScript', 1120), ('TypeScript', 940), ('Java', 690), ('Go', 520), ('Rust', 470), ('C#', 430),
         ('Kotlin', 310), ('Swift', 290), ('Ruby', 210), ('Elixir', 120), ('Zig', 80)]
files['radial-bars.json'] = {
    'type': 'interval',
    'title': title('Open-source repositories by language', 'Thousands of active repositories, radial bar chart'),
    'data': [{'language': l, 'repos': v} for l, v in langs],
    'encode': {'x': 'language', 'y': 'repos', 'color': 'repos'},
    'coordinate': {'type': 'radial', 'innerRadius': 0.15, 'endAngle': 4.71},
    'scale': {'color': {'type': 'sequential', 'palette': 'blues', 'domain': [0, 1300]}},
    'axis': {'x': {'title': False}, 'y': False},
    'legend': False,
    'style': {'radius': 20},
    'labels': [{'text': 'repos', 'position': 'outside', 'fontSize': 10}],
}

skills = ['Design', 'Frontend', 'Backend', 'Data', 'Testing', 'Operations', 'Writing']
teams = {'Atlas team': [72, 88, 64, 55, 70, 48, 80], 'Beacon team': [55, 62, 90, 84, 66, 78, 52], 'Comet team': [90, 70, 50, 60, 85, 60, 74]}
rows = [{'skill': s, 'team': t, 'score': v} for t, vals in teams.items() for s, v in zip(skills, vals)]
files['radar-profile.json'] = {
    'type': 'view',
    'title': title('Team skill profiles', 'Self-assessed capability, 0 to 100, on a polar coordinate'),
    'data': rows,
    'coordinate': {'type': 'polar'},
    'scale': {'x': {'padding': 0.5, 'align': 0}, 'y': {'domainMin': 0, 'domainMax': 100, 'tickCount': 5}},
    'axis': {'x': {'grid': True, 'gridLineDash': [0, 0], 'title': False}, 'y': {'zIndex': 1, 'title': False, 'gridConnect': 'line'}},
    'legend': {'color': {'position': 'bottom', 'layout': {'justifyContent': 'center'}}},
    'children': [
        {'type': 'area', 'encode': {'x': 'skill', 'y': 'score', 'color': 'team'}, 'style': {'fillOpacity': 0.15, 'closed': True}},
        {'type': 'line', 'encode': {'x': 'skill', 'y': 'score', 'color': 'team'}, 'style': {'lineWidth': 2, 'closed': True}},
        {'type': 'point', 'encode': {'x': 'skill', 'y': 'score', 'color': 'team'}, 'style': {'r': 3}},
    ],
}

# ---------- Trends over time ----------
devices = {'Smart TV': (210, 6.5), 'Phone': (150, 4.0), 'Laptop': (120, -1.5), 'Tablet': (60, -0.6), 'Console': (40, 1.2)}
rows = []
for q in range(12):
    quarter = f'Q{q % 4 + 1} {2024 + q // 4}'
    for d, (b, g) in devices.items():
        winter = 25 * math.cos((q % 4) / 4 * 2 * math.pi)
        rows.append({'quarter': quarter, 'device': d, 'hours': round(max(5, b + 3 * g * q + winter * b / 200 + R.uniform(-8, 8)))})
files['stacked-area.json'] = {
    'type': 'view',
    'title': title('Streaming hours by device', 'Millions of hours per month, quarterly averages, stacked with stackY'),
    'data': rows,
    'encode': {'x': 'quarter', 'y': 'hours', 'color': 'device'},
    'transform': [{'type': 'stackY'}],
    'axis': {'x': {'title': False, 'labelAutoHide': True}, 'y': {'title': 'Hours (millions)'}},
    'legend': {'color': {'position': 'top', 'layout': {'justifyContent': 'center'}}},
    'children': [
        {'type': 'area', 'style': {'fillOpacity': 0.75, 'shape': 'smooth'}},
        {'type': 'line', 'style': {'stroke': '#ffffff', 'lineWidth': 1, 'shape': 'smooth'}},
    ],
}

browsers = {'Orbit': (48, -0.9), 'Lumen': (22, 0.7), 'Kite': (14, 0.35), 'Fjord': (10, -0.15), 'Other': (6, 0.0)}
rows = []
for y in range(2014, 2027):
    for b, (s, g) in browsers.items():
        rows.append({'year': str(y), 'browser': b, 'share': r1(max(1, s + g * (y - 2014) + R.uniform(-1.2, 1.2)))})
files['normalized-area.json'] = {
    'type': 'area',
    'title': title('Browser market share', 'Normalized stacked areas, 2014 to 2026'),
    'data': rows,
    'encode': {'x': 'year', 'y': 'share', 'color': 'browser'},
    'transform': [{'type': 'stackY'}, {'type': 'normalizeY'}],
    'scale': {'color': {'palette': 'set2'}},
    'axis': {'x': {'title': False}, 'y': {'title': 'Share', 'labelFormatter': '.0%'}},
    'legend': {'color': {'position': 'right'}},
    'style': {'fillOpacity': 0.9},
    'labels': [{'text': 'browser', 'selector': 'last', 'position': 'right', 'fontSize': 11, 'fill': '#ffffff', 'dx': -48}],
}

genres = {'True crime': 1.0, 'Comedy': 2.1, 'News': 0.2, 'History': 3.4, 'Science': 4.6, 'Sport': 5.5}
rows = []
for w in range(1, 41):
    for gname, ph in genres.items():
        rows.append({'week': w, 'genre': gname, 'listeners': r1(max(1, 12 + 9 * math.sin(w / 5 + ph) + 4 * math.sin(w / 2.3 + ph * 2) + R.uniform(-2, 2)))})
files['streamgraph.json'] = {
    'type': 'area',
    'title': title('Podcast listening by genre', 'A streamgraph centred with symmetryY, 40 weeks'),
    'data': rows,
    'encode': {'x': 'week', 'y': 'listeners', 'color': 'genre', 'shape': 'smooth'},
    'transform': [{'type': 'stackY'}, {'type': 'symmetryY'}],
    'scale': {'color': {'palette': 'spectral'}},
    'axis': {'x': {'title': 'Week of 2026'}, 'y': False},
    'legend': {'color': {'position': 'bottom', 'layout': {'justifyContent': 'center'}}},
    'style': {'fillOpacity': 0.9},
}

months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec']
rows = []
for i, m in enumerate(months):
    mean = 12 + 10 * -math.cos(i / 12 * 2 * math.pi) + R.uniform(-1, 1)
    spread = 4 + R.uniform(0, 2)
    rows.append({'month': m, 'low': r1(mean - spread), 'high': r1(mean + spread), 'mean': r1(mean),
                 'record': r1(mean + spread + 6 + R.uniform(0, 4))})
files['temperature-range.json'] = {
    'type': 'view',
    'title': title('Monthly temperatures in a coastal town', 'Daily low to high range, mean line and record highs, °C'),
    'data': rows,
    'axis': {'x': {'title': False}, 'y': {'title': 'Temperature (°C)'}},
    'children': [
        {'type': 'interval', 'encode': {'x': 'month', 'y': ['low', 'high'], 'color': 'mean'},
         'scale': {'color': {'type': 'sequential', 'palette': 'rdYlBu', 'domain': [26, 0]}},
         'legend': False, 'style': {'radius': 6, 'fillOpacity': 0.85}},
        {'type': 'line', 'encode': {'x': 'month', 'y': 'mean'}, 'style': {'stroke': '#555555', 'lineWidth': 2, 'shape': 'smooth'}},
        {'type': 'point', 'encode': {'x': 'month', 'y': 'record', 'shape': 'triangle'}, 'style': {'fill': '#d62728', 'r': 4}},
        {'type': 'text', 'encode': {'x': 'month', 'y': 'record', 'text': 'record'},
         'style': {'dy': -10, 'fontSize': 9, 'textAlign': 'center'}},
    ],
}

# ---------- Part to whole ----------
spend = [('Rent', 1450), ('Groceries', 520), ('Transport', 310), ('Utilities', 210), ('Dining out', 230), ('Health', 150), ('Leisure', 180)]
total = sum(v for _, v in spend)
files['donut-labels.json'] = {
    'type': 'view',
    'title': title('Where the money goes', 'A monthly budget as a donut with outside labels'),
    'coordinate': {'type': 'theta', 'innerRadius': 0.62, 'outerRadius': 0.8},
    'children': [
        {'type': 'interval', 'data': [{'item': k, 'amount': v, 'share': r1(100 * v / total)} for k, v in spend],
         'encode': {'y': 'amount', 'color': 'item'},
         'transform': [{'type': 'stackY'}],
         'scale': {'color': {'palette': 'tableau10'}},
         'legend': {'color': {'position': 'right', 'rowPadding': 6}},
         'style': {'stroke': '#ffffff', 'lineWidth': 2, 'radius': 4},
         'labels': [{'text': '{a.item + \': \' + a.share + \'%\'}', 'position': 'outside', 'connector': True, 'fontSize': 11}]},
        {'type': 'text', 'style': {'text': f'${total:,}', 'x': '50%', 'y': '50%', 'fontSize': 26, 'fontWeight': 'bold',
                                   'textAlign': 'center', 'textBaseline': 'bottom'}},
        {'type': 'text', 'style': {'text': 'per month', 'x': '50%', 'y': '50%', 'fontSize': 12, 'textAlign': 'center',
                                   'textBaseline': 'top', 'dy': 4, 'fillOpacity': 0.6}},
    ],
}

apps = {
    'Games': {'Puzzle': 410, 'Strategy': 360, 'Action': 520, 'Casual': 300, 'Sports': 140},
    'Entertainment': {'Video': 480, 'Music': 260, 'Podcasts': 70},
    'Productivity': {'Notes': 120, 'Office': 210, 'Calendars': 60},
    'Social': {'Messaging': 190, 'Dating': 230, 'Photo': 150},
    'Education': {'Languages': 170, 'Kids': 90, 'Courses': 110},
    'Health': {'Fitness': 160, 'Sleep': 55, 'Meditation': 85},
}
files['treemap.json'] = {
    'type': 'treemap',
    'title': title('App store revenue by category', 'Millions of US dollars, squarified treemap'),
    'data': {'value': {'name': 'Apps', 'children': [{'name': g, 'children': [{'name': n, 'value': v} for n, v in items.items()]}
                                                    for g, items in apps.items()]}},
    'layout': {'tile': 'treemapSquarify', 'paddingInner': 2, 'paddingOuter': 2},
    'encode': {'value': 'value'},
    'style': {'labelText': '{a.data.name}', 'labelFontSize': 11, 'labelFill': '#ffffff', 'labelDx': 4, 'labelDy': 4, 'fillOpacity': 0.9},
    'legend': {'color': {'position': 'bottom', 'layout': {'justifyContent': 'center'}}},
}

org = {
    'Product': {'Design': 14, 'Research': 6, 'Product management': 9},
    'Engineering': {'Platform': 32, 'Mobile': 18, 'Web': 24, 'Data': 16, 'Security': 8},
    'Go to market': {'Sales': 27, 'Marketing': 15, 'Partnerships': 6},
    'Operations': {'Finance': 9, 'People': 7, 'Legal': 4, 'Facilities': 5},
    'Support': {'Customer support': 21, 'Success': 11},
}
files['circle-packing.json'] = {
    'type': 'pack',
    'title': title('Company headcount by team', 'Circle packing of 22 teams in five divisions'),
    'data': {'value': {'name': 'Company', 'children': [{'name': d, 'children': [{'name': t, 'value': v} for t, v in teams_.items()]}
                                                       for d, teams_ in org.items()]}},
    'layout': {'padding': 6},
    'encode': {'value': 'value', 'color': 'depth'},
    'scale': {'color': {'domain': [0, 1, 2], 'range': ['#e8eef7', '#9db8e0', '#3d6fb6']}},
    'legend': False,
    'style': {'labelText': '{a.depth === 2 ? a.data.name : \'\'}', 'labelFontSize': 10, 'labelFill': '#ffffff',
              'labelWordWrap': True, 'labelMaxLines': 2, 'stroke': '#ffffff', 'lineWidth': 1},
}

disk = {
    'Media': {'Photos': 86, 'Videos': 142, 'Music': 38},
    'Applications': {'Creative tools': 34, 'Developer tools': 41, 'Games': 58},
    'Documents': {'Projects': 22, 'Archives': 17, 'Mail': 9},
    'System': {'Caches': 14, 'Libraries': 26, 'Snapshots': 31},
}
files['sunburst-partition.json'] = {
    'type': 'partition',
    'title': title('Disk usage by folder', 'A partition mark on a polar coordinate, gigabytes'),
    'data': [{'name': 'Disk', 'value': sum(sum(i.values()) for i in disk.values()),
              'children': [{'name': f, 'value': sum(items.values()), 'children': [{'name': n, 'value': v} for n, v in items.items()]}
                           for f, items in disk.items()]}],
    'encode': {'value': 'value', 'name': 'name'},
    'coordinate': {'type': 'polar', 'innerRadius': 0.2},
    'labels': [{'text': 'name', 'position': 'inside', 'fontSize': 10, 'transform': [{'type': 'overflowHide'}]}],
    'style': {'stroke': '#ffffff', 'lineWidth': 1},
    'axis': False,
    'legend': False,
}

# ---------- Distributions & flows ----------
clinics = {'North clinic': (18, 6), 'Riverside': (32, 11), 'Old town': (24, 5), 'Harbour': (40, 14)}
raw = []
for c, (mu, sd) in clinics.items():
    for _ in range(40):
        raw.append({'clinic': c, 'wait': r1(max(2, R.gauss(mu, sd)))})
files['violin.json'] = {
    'type': 'view',
    'title': title('Waiting times at four clinics', 'Violins from a kernel density estimate with box plots, minutes'),
    'data': raw,
    'axis': {'x': {'title': False}, 'y': {'title': 'Wait (minutes)'}},
    'legend': False,
    'children': [
        {'type': 'density',
         'data': {'type': 'inline', 'value': raw, 'transform': [{'type': 'kde', 'field': 'wait', 'groupBy': ['clinic'], 'size': 30}]},
         'encode': {'x': 'clinic', 'y': 'y', 'size': 'size', 'color': 'clinic', 'series': 'clinic'},
         'style': {'fillOpacity': 0.45}},
        {'type': 'boxplot', 'encode': {'x': 'clinic', 'y': 'wait', 'color': 'clinic', 'shape': 'violin'},
         'style': {'opacity': 0.8, 'strokeOpacity': 0.8, 'point': False}},
    ],
}

days = ['Weekday', 'Weekend']
rows = []
for d in days:
    for g in ['Morning people', 'Night owls']:
        for _ in range(18):
            sleep = R.uniform(5.2, 9.2)
            steps = 4000 + 900 * (sleep - 5) + (2500 if g == 'Morning people' else 0) - (1800 if d == 'Weekend' and g == 'Night owls' else 0) + R.gauss(0, 900)
            rows.append({'schedule': d, 'chronotype': g, 'sleep': r1(sleep, 2), 'steps': round(steps), 'age': R.randint(20, 65)})
files['faceted-scatter.json'] = {
    'type': 'facetRect',
    'title': title('Sleep and daily steps', 'Faceted scatter plots by schedule; point size shows age'),
    'data': rows,
    'encode': {'x': 'schedule'},
    'axis': {'x': {'title': False}},
    'children': [{
        'type': 'point',
        'encode': {'x': 'sleep', 'y': 'steps', 'color': 'chronotype', 'size': 'age', 'shape': 'point'},
        'scale': {'size': {'range': [3, 9]}, 'color': {'range': ['#e8684a', '#5b8ff9']}},
        'axis': {'x': {'title': 'Sleep (hours)'}, 'y': {'title': 'Steps'}},
        'legend': {'color': {'position': 'top'}, 'size': False},
        'style': {'fillOpacity': 0.65, 'stroke': '#ffffff', 'lineWidth': 0.5},
    }],
}

journeys = [
    ('Search', 'Landing page', 420), ('Social', 'Landing page', 260), ('Email', 'Product page', 180), ('Search', 'Product page', 210),
    ('Social', 'Blog', 140), ('Landing page', 'Product page', 380), ('Landing page', 'Exit', 300), ('Blog', 'Product page', 70),
    ('Blog', 'Exit', 70), ('Product page', 'Cart', 420), ('Product page', 'Exit', 420), ('Cart', 'Checkout', 290),
    ('Cart', 'Exit', 130), ('Checkout', 'Purchase', 240), ('Checkout', 'Exit', 50),
]
files['sankey-journeys.json'] = {
    'type': 'sankey',
    'title': title('How visitors move through a web shop', 'Sessions from traffic source to purchase in one week'),
    'data': {'value': {'links': [{'source': s, 'target': t, 'value': v} for s, t, v in journeys]}},
    'layout': {'nodeAlign': 'justify', 'nodePadding': 0.04},
    'scale': {'color': {'palette': 'tableau10'}},
    'style': {'labelSpacing': 4, 'labelFontSize': 11, 'labelFontWeight': 'bold', 'nodeLineWidth': 1.2, 'linkFillOpacity': 0.35},
}

sections = [
    ('Comparisons', 'chart.bar', [
        ('dodged-bars.json', 'Museum attendance by season', 'Grouped bars with dodgeX, a custom colour range and value labels.'),
        ('radial-bars.json', 'Repositories by language', 'Rounded bars on a radial coordinate with a sequential colour scale.'),
        ('radar-profile.json', 'Team skill profiles', 'A radar chart layering area, line and point marks on a polar coordinate.'),
    ]),
    ('Trends over time', 'chart.line.uptrend.xyaxis', [
        ('stacked-area.json', 'Streaming hours by device', 'Smooth stacked areas outlined by a white line layer.'),
        ('normalized-area.json', 'Browser market share', 'Stacked areas normalized to 100% with labels on the last values.'),
        ('streamgraph.json', 'Podcast listening by genre', 'A streamgraph centred around zero with symmetryY.'),
        ('temperature-range.json', 'Monthly temperature ranges', 'Floating range bars, a mean line and annotated record points.'),
    ]),
    ('Part to whole', 'chart.pie', [
        ('donut-labels.json', 'Monthly budget donut', 'A donut with expression labels and centred summary text.'),
        ('treemap.json', 'App store revenue', 'A squarified treemap coloured by category.'),
        ('circle-packing.json', 'Company headcount', 'Circle packing of a three-level hierarchy.'),
        ('sunburst-partition.json', 'Disk usage by folder', 'A partition mark turned into a sunburst by a polar coordinate.'),
    ]),
    ('Distributions & flows', 'point.3.connected.trianglepath.dotted', [
        ('violin.json', 'Clinic waiting times', 'Violins from a KDE data transform overlaid with box plots.'),
        ('faceted-scatter.json', 'Sleep and daily steps', 'A facetRect of bubble scatter plots with colour and size channels.'),
        ('sankey-journeys.json', 'Web shop visitor journeys', 'A Sankey diagram of sessions from traffic source to purchase.'),
    ]),
]


def norm(o):
    if isinstance(o, float) and o.is_integer():
        return int(o)
    if isinstance(o, dict):
        return {k: norm(v) for k, v in o.items()}
    if isinstance(o, list):
        return [norm(v) for v in o]
    return o


files = {k: norm(v) for k, v in files.items()}
for f in os.listdir(OUT):
    os.remove(os.path.join(OUT, f))
for name, body in files.items():
    with open(os.path.join(OUT, name), 'w') as f:
        f.write(json.dumps(body, indent=2, ensure_ascii=False) + '\n')
manifest = {'sections': [{'title': t, 'symbol': s, 'examples': [{'file': f, 'title': ti, 'summary': su} for f, ti, su in ex]}
                         for t, s, ex in sections]}
assert sorted(f for _, _, ex in sections for f, _, _ in ex) == sorted(files)
with open(os.path.join(OUT, 'sections.json'), 'w') as f:
    f.write(json.dumps(manifest, indent=2, ensure_ascii=False) + '\n')
print(len(files), 'examples')
