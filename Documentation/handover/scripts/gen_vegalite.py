#!/usr/bin/env python3
"""Writes the Vega-Lite gallery examples with invented, seeded data."""
import json, math, os, random

OUT = '/home/user/swift-diagram-gallery/Sources/DiagramGallery/Resources/Examples/vegalite'
SCHEMA = 'https://vega.github.io/schema/vega-lite/v6.json'
os.makedirs(OUT, exist_ok=True)
R = random.Random(20261213)
files = {}


def spec(name, body):
    files[name] = dict({'$schema': SCHEMA}, **body)


def r1(x, n=1):
    return round(x, n)


# ---------- Comparisons ----------
regions = ['North America', 'Europe', 'Asia Pacific', 'Latin America']
base = {'North America': 42, 'Europe': 35, 'Asia Pacific': 28, 'Latin America': 12}
rows = []
for qi, q in enumerate(['Q1', 'Q2', 'Q3', 'Q4']):
    for reg in regions:
        rows.append({'quarter': q, 'region': reg, 'revenue': r1(base[reg] * (1 + 0.07 * qi) + R.uniform(-3, 3))})
spec('grouped-bars.json', {
    'title': {'text': 'Quarterly revenue by region', 'subtitle': 'Fiscal year 2026, millions of US dollars'},
    'width': 560, 'height': 300,
    'data': {'values': rows},
    'mark': {'type': 'bar', 'cornerRadiusTopLeft': 3, 'cornerRadiusTopRight': 3},
    'encoding': {
        'x': {'field': 'quarter', 'type': 'ordinal', 'title': None, 'axis': {'labelAngle': 0}},
        'xOffset': {'field': 'region', 'sort': regions},
        'y': {'field': 'revenue', 'type': 'quantitative', 'title': 'Revenue ($M)'},
        'color': {'field': 'region', 'type': 'nominal', 'sort': regions, 'title': 'Region',
                  'scale': {'scheme': 'tableau10'}, 'legend': {'orient': 'top'}},
    },
})

products = [('Smart speakers', 18.4), ('Wearables', 12.1), ('Tablets', -6.3), ('Laptops', 4.2), ('E-readers', -14.8),
            ('Headphones', 9.7), ('Smart home hubs', 22.6), ('Desktop PCs', -9.1), ('Cameras', -3.4), ('Game consoles', 6.8),
            ('Monitors', 1.9), ('Routers', -1.2)]
spec('diverging-bars.json', {
    'title': {'text': 'Year-over-year unit sales change', 'subtitle': 'Consumer electronics, 2026 vs 2025'},
    'width': 520, 'height': 340,
    'data': {'values': [{'category': p, 'change': c} for p, c in products]},
    'transform': [{'calculate': "datum.change >= 0 ? 'Growth' : 'Decline'", 'as': 'direction'},
                  {'calculate': "(datum.change > 0 ? '+' : '') + format(datum.change, '.1f') + '%'", 'as': 'label'}],
    'encoding': {
        'y': {'field': 'category', 'type': 'nominal', 'sort': '-x', 'title': None},
        'x': {'field': 'change', 'type': 'quantitative', 'title': 'Change in units sold (%)', 'scale': {'domain': [-20, 28]}},
    },
    'layer': [
        {'mark': {'type': 'bar', 'cornerRadiusEnd': 3},
         'encoding': {'color': {'field': 'direction', 'type': 'nominal', 'title': None,
                                'scale': {'domain': ['Growth', 'Decline'], 'range': ['#2a9d8f', '#e76f51']},
                                'legend': {'orient': 'bottom-right'}}}},
        {'mark': {'type': 'text', 'fontSize': 10, 'dx': {'expr': 'datum.change >= 0 ? 4 : -4'},
                  'align': {'expr': "datum.change >= 0 ? 'left' : 'right'"}},
         'encoding': {'text': {'field': 'label'}}},
        {'mark': {'type': 'rule', 'strokeWidth': 1}, 'encoding': {'x': {'datum': 0}, 'y': {}}},
    ],
})

cities = ['Groningen', 'Utrecht', 'Copenhagen', 'Münster', 'Ferrara', 'Malmö', 'Antwerp', 'Ghent', 'Freiburg', 'Bern',
          'Oulu', 'Bologna', 'Leiden', 'Delft', 'Tartu']
share = sorted([r1(R.uniform(22, 58)) for _ in cities], reverse=True)
spec('lollipop-ranking.json', {
    'title': {'text': 'Share of trips made by bicycle', 'subtitle': 'Fifteen mid-sized European cities, invented survey data'},
    'width': 520, 'height': 360,
    'data': {'values': [{'city': c, 'share': s} for c, s in zip(cities, share)]},
    'encoding': {
        'y': {'field': 'city', 'type': 'nominal', 'sort': '-x', 'title': None},
        'x': {'field': 'share', 'type': 'quantitative', 'title': 'Trips by bicycle (%)', 'scale': {'domain': [0, 65]}},
    },
    'layer': [
        {'mark': {'type': 'rule', 'strokeWidth': 2, 'color': '#9db4c0'}, 'encoding': {'x2': {'datum': 0}}},
        {'mark': {'type': 'circle', 'size': 140, 'opacity': 1},
         'encoding': {'color': {'field': 'share', 'type': 'quantitative', 'scale': {'scheme': 'tealblues'}, 'legend': None}}},
        {'mark': {'type': 'text', 'dx': 12, 'align': 'left', 'fontSize': 10},
         'encoding': {'text': {'field': 'share', 'format': '.1f'}}},
    ],
})

# ---------- Trends over time ----------
platforms = {'iOS': (120, 2.6), 'Android': (150, 3.4), 'Web': (90, 0.9)}
rows = []
for m in range(36):
    y, mo = 2024 + m // 12, m % 12 + 1
    for p, (b, g) in platforms.items():
        season = 6 * math.sin((mo - 3) / 12 * 2 * math.pi)
        rows.append({'month': f'{y}-{mo:02d}-01', 'platform': p, 'users': r1(b + g * m + season + R.uniform(-4, 4))})
spec('multi-line-labels.json', {
    'title': {'text': 'Monthly active users by platform', 'subtitle': 'Thousands of users, January 2024 to December 2026'},
    'width': 560, 'height': 300,
    'data': {'values': rows},
    'encoding': {
        'x': {'field': 'month', 'type': 'temporal', 'title': None, 'axis': {'format': '%b %Y', 'tickCount': {'interval': 'month', 'step': 6}}},
        'y': {'field': 'users', 'type': 'quantitative', 'title': 'Active users (thousands)'},
        'color': {'field': 'platform', 'type': 'nominal', 'legend': None, 'scale': {'scheme': 'set2'}},
    },
    'layer': [
        {'mark': {'type': 'line', 'strokeWidth': 2.5, 'interpolate': 'monotone'}},
        {'transform': [{'filter': "datum.month == '2026-12-01'"}],
         'mark': {'type': 'circle', 'size': 60}},
        {'transform': [{'filter': "datum.month == '2026-12-01'"}],
         'mark': {'type': 'text', 'align': 'left', 'dx': 8, 'fontWeight': 'bold'},
         'encoding': {'text': {'field': 'platform'}}},
    ],
})

sources = {'Coal': (38, -1.6), 'Natural gas': (22, 0.2), 'Nuclear': (18, -0.2), 'Hydro': (12, 0.05), 'Wind': (2, 1.1), 'Solar': (0.5, 0.9)}
rows = []
for yi, year in enumerate(range(2006, 2027)):
    for s, (b, g) in sources.items():
        v = b + g * yi + (0.04 * yi * yi if s == 'Solar' else 0) + R.uniform(-0.6, 0.6)
        rows.append({'year': year, 'source': s, 'twh': r1(max(v, 0.2))})
spec('stacked-area-mix.json', {
    'title': {'text': 'Electricity generation mix', 'subtitle': 'Share of a fictional grid, 2006 to 2026'},
    'width': 560, 'height': 300,
    'data': {'values': rows},
    'mark': {'type': 'area', 'interpolate': 'monotone', 'line': {'strokeWidth': 0.5}},
    'encoding': {
        'x': {'field': 'year', 'type': 'quantitative', 'title': None, 'axis': {'format': 'd', 'tickCount': 10}, 'scale': {'nice': False}},
        'y': {'field': 'twh', 'type': 'quantitative', 'stack': 'normalize', 'title': 'Share of generation', 'axis': {'format': '%'}},
        'color': {'field': 'source', 'type': 'nominal', 'title': 'Source', 'sort': list(sources),
                  'scale': {'domain': list(sources), 'range': ['#5c5c5c', '#e9a03b', '#9b5de5', '#277da1', '#43aa8b', '#f9c74f']}},
        'order': {'field': 'source_order', 'type': 'quantitative'},
    },
    'transform': [{'calculate': "indexof(['Coal','Natural gas','Nuclear','Hydro','Wind','Solar'], datum.source)", 'as': 'source_order'}],
})

rows = []
for d in range(1, 31):
    obs = d <= 16
    t = 14 + 6 * math.sin((d - 4) / 9) + R.uniform(-1.2, 1.2)
    spread = 0 if obs else 0.35 * (d - 16) + 0.8
    rows.append({'date': f'2026-06-{d:02d}', 'temp': r1(t), 'low': r1(t - spread), 'high': r1(t + spread),
                 'kind': 'Observed' if obs else 'Forecast'})
spec('forecast-band.json', {
    'title': {'text': 'Daily mean temperature with forecast range', 'subtitle': 'June 2026, widening uncertainty after the last observation'},
    'width': 560, 'height': 300,
    'data': {'values': rows},
    'encoding': {'x': {'field': 'date', 'type': 'temporal', 'title': None, 'axis': {'format': '%b %d'}}},
    'layer': [
        {'transform': [{'filter': "datum.kind == 'Forecast'"}],
         'mark': {'type': 'area', 'opacity': 0.25, 'color': '#f4a261', 'interpolate': 'monotone'},
         'encoding': {'y': {'field': 'low', 'type': 'quantitative', 'title': 'Temperature (°C)', 'scale': {'zero': False}},
                      'y2': {'field': 'high'}}},
        {'mark': {'type': 'line', 'interpolate': 'monotone', 'strokeWidth': 2.5},
         'encoding': {'y': {'field': 'temp', 'type': 'quantitative'},
                      'color': {'field': 'kind', 'type': 'nominal', 'title': None,
                                'scale': {'domain': ['Observed', 'Forecast'], 'range': ['#264653', '#e76f51']}},
                      'strokeDash': {'field': 'kind', 'type': 'nominal', 'legend': None,
                                     'scale': {'domain': ['Observed', 'Forecast'], 'range': [[1, 0], [6, 4]]}}}},
        {'transform': [{'filter': "datum.date == '2026-06-16'"}],
         'mark': {'type': 'rule', 'strokeDash': [2, 2], 'color': '#888888'}},
        {'transform': [{'filter': "datum.date == '2026-06-16'"}],
         'mark': {'type': 'text', 'text': 'Today', 'dx': 4, 'align': 'left', 'baseline': 'top', 'color': '#888888'},
         'encoding': {'y': {'value': 4}}},
    ],
})

# ---------- Distributions ----------
modes = {'Bicycle': (19, 5), 'Bus': (34, 9), 'Car': (27, 11), 'Train': (41, 8)}
rows = []
for m, (mu, sd) in modes.items():
    for _ in range(45):
        rows.append({'mode': m, 'minutes': r1(max(4, R.gauss(mu, sd)))})
spec('density-overlay.json', {
    'title': {'text': 'Distribution of commute times', 'subtitle': 'Kernel density estimates for 180 invented commuters'},
    'width': 560, 'height': 280,
    'data': {'values': rows},
    'transform': [{'density': 'minutes', 'groupby': ['mode'], 'extent': [0, 75], 'bandwidth': 3.5}],
    'mark': {'type': 'area', 'opacity': 0.45, 'interpolate': 'monotone', 'line': {'strokeWidth': 1.5}},
    'encoding': {
        'x': {'field': 'value', 'type': 'quantitative', 'title': 'Commute time (minutes)'},
        'y': {'field': 'density', 'type': 'quantitative', 'title': 'Density', 'stack': None},
        'color': {'field': 'mode', 'type': 'nominal', 'title': 'Mode', 'scale': {'scheme': 'category10'}},
    },
})

depts = {'Engineering': (118, 22), 'Design': (92, 15), 'Marketing': (84, 18), 'Sales': (76, 25), 'Support': (58, 9), 'Finance': (97, 17)}
rows = []
for dpt, (mu, sd) in depts.items():
    for _ in range(9):
        rows.append({'department': dpt, 'salary': round(max(38, R.gauss(mu, sd)))})
    rows.append({'department': dpt, 'salary': round(mu + sd * 3.1)})
spec('boxplot-salaries.json', {
    'title': {'text': 'Salary spread by department', 'subtitle': 'Box plots with Tukey whiskers and outliers, thousands of US dollars'},
    'width': 520, 'height': 300,
    'data': {'values': rows},
    'mark': {'type': 'boxplot', 'extent': 1.5, 'size': 34, 'median': {'color': 'white', 'strokeWidth': 2}},
    'encoding': {
        'x': {'field': 'department', 'type': 'nominal', 'title': None, 'sort': {'op': 'median', 'field': 'salary', 'order': 'descending'},
              'axis': {'labelAngle': 0}},
        'y': {'field': 'salary', 'type': 'quantitative', 'title': 'Annual salary ($K)', 'scale': {'zero': False}},
        'color': {'field': 'department', 'type': 'nominal', 'legend': None, 'scale': {'scheme': 'tableau10'}},
    },
})

days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']
rows = []
for di, d in enumerate(days):
    for h in range(24):
        weekend = di >= 5
        work = math.exp(-((h - (11 if not weekend else 15)) ** 2) / 18)
        evening = math.exp(-((h - 20) ** 2) / 8)
        v = 40 + 420 * work * (0.6 if weekend else 1) + 260 * evening * (1.3 if weekend else 1) + R.uniform(0, 30)
        rows.append({'day': d, 'hour': h, 'visits': round(v)})
spec('weekly-heatmap.json', {
    'title': {'text': 'Website visits by weekday and hour', 'subtitle': 'Average sessions per hour over a quarter'},
    'width': 600, 'height': 220,
    'data': {'values': rows},
    'mark': {'type': 'rect', 'cornerRadius': 2, 'stroke': 'white', 'strokeWidth': 1},
    'encoding': {
        'x': {'field': 'hour', 'type': 'ordinal', 'title': 'Hour of day', 'axis': {'labelAngle': 0}},
        'y': {'field': 'day', 'type': 'ordinal', 'sort': days, 'title': None},
        'color': {'field': 'visits', 'type': 'quantitative', 'title': 'Sessions', 'scale': {'scheme': 'inferno', 'reverse': True}},
    },
})

# ---------- Relationships & composition ----------
names = ['Aldermoor', 'Brightwater', 'Caldera Bay', 'Dunmore', 'Eastvale', 'Fernhill', 'Glenrock', 'Harrowgate', 'Ironbridge',
         'Juniper Falls', 'Kingsport', 'Lakemont', 'Millbrook', 'Northwick', 'Oakridge', 'Port Lyra', 'Queensbury', 'Riverton',
         'Stonehaven', 'Thornbury', 'Upton Vale', 'Westmere', 'Yarrowby', 'Zephyr Point', 'Ashford', 'Briarwood', 'Coldharbour',
         'Driftwood', 'Elmstead', 'Foxley', 'Greystone', 'Highcliff', 'Ivydale', 'Kestrel Bay']
climates = ['Coastal', 'Continental', 'Mountain', 'Desert']
rows = []
for n in names:
    c = R.choice(climates)
    pop = round(math.exp(R.uniform(math.log(60), math.log(2400))))
    rent = r1(700 + 0.35 * pop + R.uniform(-250, 350) + (250 if c == 'Coastal' else 0), 0)
    happy = r1(7.6 - pop / 1400 + R.uniform(-0.7, 0.7) + (0.3 if c == 'Mountain' else 0), 2)
    rows.append({'city': n, 'climate': c, 'population': pop, 'rent': rent, 'wellbeing': happy})
spec('bubble-scatter.json', {
    'title': {'text': 'Rent versus wellbeing in 34 towns', 'subtitle': 'Bubble area shows population (thousands); invented data'},
    'width': 560, 'height': 340,
    'data': {'values': rows},
    'encoding': {
        'x': {'field': 'rent', 'type': 'quantitative', 'title': 'Median monthly rent ($)', 'scale': {'zero': False}},
        'y': {'field': 'wellbeing', 'type': 'quantitative', 'title': 'Wellbeing score (0–10)', 'scale': {'zero': False}},
    },
    'layer': [
        {'mark': {'type': 'circle', 'opacity': 0.7, 'stroke': 'white', 'strokeWidth': 1},
         'encoding': {'size': {'field': 'population', 'type': 'quantitative', 'title': 'Population (K)', 'scale': {'range': [30, 1600]}},
                      'color': {'field': 'climate', 'type': 'nominal', 'title': 'Climate', 'scale': {'scheme': 'dark2'}}}},
        {'transform': [{'filter': 'datum.population > 1300'}],
         'mark': {'type': 'text', 'fontSize': 10, 'dy': -14},
         'encoding': {'text': {'field': 'city'}}},
        {'mark': {'type': 'line', 'color': '#888888', 'strokeDash': [4, 3]},
         'transform': [{'regression': 'wellbeing', 'on': 'rent'}]},
    ],
})

cultivars = {'Amber': (5.0, 3.4, 1.5), 'Basalt': (5.9, 2.8, 4.3), 'Cobalt': (6.6, 3.0, 5.5)}
rows = []
for cv, (a, b, c) in cultivars.items():
    for _ in range(16):
        k = R.gauss(0, 1)
        rows.append({'cultivar': cv, 'Leaf length': r1(a + 0.4 * k + R.gauss(0, 0.2), 2),
                     'Leaf width': r1(b + 0.2 * k + R.gauss(0, 0.2), 2), 'Stem height': r1(c + 0.35 * k + R.gauss(0, 0.25), 2)})
fields = ['Leaf length', 'Leaf width', 'Stem height']
spec('scatter-matrix.json', {
    'title': {'text': 'Plant measurements across three cultivars', 'subtitle': 'A repeated scatter plot matrix, centimetres', 'anchor': 'middle'},
    'data': {'values': rows},
    'repeat': {'row': fields, 'column': list(reversed(fields))},
    'spec': {
        'width': 150, 'height': 150,
        'mark': {'type': 'point', 'filled': True, 'size': 30, 'opacity': 0.75},
        'encoding': {
            'x': {'field': {'repeat': 'column'}, 'type': 'quantitative', 'scale': {'zero': False}},
            'y': {'field': {'repeat': 'row'}, 'type': 'quantitative', 'scale': {'zero': False}},
            'color': {'field': 'cultivar', 'type': 'nominal', 'title': 'Cultivar', 'scale': {'scheme': 'set1'}},
            'shape': {'field': 'cultivar', 'type': 'nominal'},
        },
    },
})

stations = {'Reykjavík': (1, 11, 0), 'Lisbon': (11, 23, 0), 'Cairo': (14, 29, 0), 'Singapore': (27, 28.5, 0),
            'Sydney': (23, 13, 6), 'Montréal': (-10, 21, 0)}
months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec']
rows = []
for s, (winter, summer, shift) in stations.items():
    for i, m in enumerate(months):
        phase = math.cos((i - 6 - shift) / 12 * 2 * math.pi) if s != 'Sydney' else math.cos((i) / 12 * 2 * math.pi)
        t = (winter + summer) / 2 + (summer - winter) / 2 * (-phase if s != 'Sydney' else phase)
        t += R.uniform(-0.8, 0.8)
        rng = 3 + (summer - winter) / 6 + R.uniform(0, 1.5)
        rows.append({'station': s, 'month': m, 'temp': r1(t), 'low': r1(t - rng), 'high': r1(t + rng)})
spec('small-multiples.json', {
    'title': {'text': 'Climate normals for six cities', 'subtitle': 'Faceted small multiples: mean temperature with the daily range', 'anchor': 'middle'},
    'data': {'values': rows},
    'facet': {'field': 'station', 'type': 'nominal', 'title': None, 'header': {'labelFontSize': 13, 'labelFontWeight': 'bold'}},
    'columns': 3,
    'spec': {
        'width': 170, 'height': 120,
        'encoding': {'x': {'field': 'month', 'type': 'ordinal', 'sort': months, 'title': None,
                           'axis': {'labelExpr': 'substring(datum.label, 0, 1)', 'labelAngle': 0}}},
        'layer': [
            {'mark': {'type': 'area', 'opacity': 0.3, 'interpolate': 'monotone'},
             'encoding': {'y': {'field': 'low', 'type': 'quantitative', 'title': 'Temperature (°C)'}, 'y2': {'field': 'high'},
                          'color': {'field': 'station', 'type': 'nominal', 'legend': None, 'scale': {'scheme': 'tableau10'}}}},
            {'mark': {'type': 'line', 'strokeWidth': 2, 'interpolate': 'monotone', 'point': {'size': 16, 'filled': True}},
             'encoding': {'y': {'field': 'temp', 'type': 'quantitative'},
                          'color': {'field': 'station', 'type': 'nominal', 'legend': None}}},
            {'mark': {'type': 'rule', 'color': '#999999', 'strokeDash': [2, 2]}, 'encoding': {'y': {'datum': 0}}},
        ],
    },
})

weeks = []
for w in range(1, 27):
    weeks.append({'week': w, 'orders': round(820 + 14 * w + 90 * math.sin(w / 2.5) + R.uniform(-40, 40))})
channels = [{'channel': 'Online', 'share': 46}, {'channel': 'Flagship store', 'share': 24}, {'channel': 'Marketplace', 'share': 18},
            {'channel': 'Wholesale', 'share': 12}]
cats = [{'category': c, 'margin': m} for c, m in [('Outerwear', 41), ('Footwear', 36), ('Accessories', 52), ('Knitwear', 33), ('Denim', 28)]]
spec('dashboard-concat.json', {
    'title': {'text': 'Retail performance overview, first half of 2026', 'anchor': 'start', 'fontSize': 16},
    'config': {'view': {'stroke': None}},
    'vconcat': [
        {'width': 600, 'height': 150, 'title': {'text': 'Weekly orders', 'fontSize': 12, 'anchor': 'start'},
         'data': {'values': weeks},
         'layer': [
             {'mark': {'type': 'area', 'opacity': 0.2, 'color': '#4361ee', 'interpolate': 'monotone'},
              'encoding': {'x': {'field': 'week', 'type': 'quantitative', 'title': 'Week', 'scale': {'nice': False}},
                           'y': {'field': 'orders', 'type': 'quantitative', 'title': 'Orders', 'scale': {'zero': False}}}},
             {'mark': {'type': 'line', 'color': '#4361ee', 'strokeWidth': 2, 'interpolate': 'monotone'},
              'encoding': {'x': {'field': 'week', 'type': 'quantitative'}, 'y': {'field': 'orders', 'type': 'quantitative'}}},
             {'mark': {'type': 'rule', 'color': '#f72585', 'strokeDash': [4, 3]},
              'encoding': {'y': {'aggregate': 'mean', 'field': 'orders', 'type': 'quantitative'}}},
         ]},
        {'hconcat': [
            {'width': 260, 'height': 170, 'title': {'text': 'Sales by channel', 'fontSize': 12, 'anchor': 'start'},
             'data': {'values': channels},
             'layer': [
                 {'mark': {'type': 'arc', 'innerRadius': 45, 'outerRadius': 80, 'padAngle': 0.02, 'cornerRadius': 3},
                  'encoding': {'theta': {'field': 'share', 'type': 'quantitative', 'stack': True},
                               'color': {'field': 'channel', 'type': 'nominal', 'title': 'Channel', 'scale': {'scheme': 'tableau10'}}}},
                 {'mark': {'type': 'text', 'radius': 96, 'fontSize': 10},
                  'encoding': {'theta': {'field': 'share', 'type': 'quantitative', 'stack': True},
                               'text': {'field': 'share', 'type': 'quantitative', 'format': '.0f'}}},
             ]},
            {'width': 280, 'height': 170, 'title': {'text': 'Gross margin by category (%)', 'fontSize': 12, 'anchor': 'start'},
             'data': {'values': cats},
             'encoding': {'y': {'field': 'category', 'type': 'nominal', 'sort': '-x', 'title': None},
                          'x': {'field': 'margin', 'type': 'quantitative', 'title': None, 'axis': None}},
             'layer': [
                 {'mark': {'type': 'bar', 'color': '#4cc9f0', 'cornerRadiusEnd': 4}},
                 {'mark': {'type': 'text', 'align': 'left', 'dx': 4}, 'encoding': {'text': {'field': 'margin'}}},
             ]},
        ], 'resolve': {'scale': {'color': 'independent'}}},
    ],
})

sections = [
    ('Comparisons', 'chart.bar', [
        ('grouped-bars.json', 'Quarterly revenue by region', 'Grouped bars with an x-offset channel and a shared colour legend.'),
        ('diverging-bars.json', 'Year-over-year sales change', 'Diverging bars with conditional colours and computed text labels.'),
        ('lollipop-ranking.json', 'Cycling share ranking', 'A sorted lollipop chart layered from rules, circles and labels.'),
    ]),
    ('Trends over time', 'chart.line.uptrend.xyaxis', [
        ('multi-line-labels.json', 'Monthly active users by platform', 'Smoothed multi-series lines with direct end labels instead of a legend.'),
        ('stacked-area-mix.json', 'Electricity generation mix', 'A normalized stacked area chart with a custom colour range.'),
        ('forecast-band.json', 'Temperature forecast with uncertainty', 'Layered band, dashed forecast line and annotated reference rule.'),
    ]),
    ('Distributions', 'chart.bar.xaxis', [
        ('density-overlay.json', 'Commute time densities', 'Grouped kernel density estimates drawn as overlapping areas.'),
        ('boxplot-salaries.json', 'Salary spread by department', 'Box plots sorted by median with outliers beyond the whiskers.'),
        ('weekly-heatmap.json', 'Website visits by weekday and hour', 'A 7 by 24 rect heatmap with a sequential colour scale.'),
    ]),
    ('Relationships & composition', 'square.grid.3x3', [
        ('bubble-scatter.json', 'Rent versus wellbeing', 'A bubble chart with size and colour channels, labels and a regression line.'),
        ('scatter-matrix.json', 'Scatter plot matrix', 'Repeat composition builds a 3 by 3 matrix of scatter plots.'),
        ('small-multiples.json', 'Climate normals for six cities', 'Faceted small multiples, each a layer of a range band, a line and a zero rule.'),
        ('dashboard-concat.json', 'Retail performance dashboard', 'Vertical and horizontal concatenation combine an area, a donut and bars.'),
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
for name, body in files.items():
    with open(os.path.join(OUT, name), 'w') as f:
        f.write(json.dumps(body, indent=2, ensure_ascii=False) + '\n')
manifest = {'sections': [{'title': t, 'symbol': s, 'examples': [{'file': f, 'title': ti, 'summary': su} for f, ti, su in ex]}
                         for t, s, ex in sections]}
assert sorted(f for _, _, ex in sections for f, _, _ in ex) == sorted(files)
with open(os.path.join(OUT, 'sections.json'), 'w') as f:
    f.write(json.dumps(manifest, indent=2, ensure_ascii=False) + '\n')
print(len(files), 'examples')
