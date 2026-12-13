#!/usr/bin/env python3
"""Writes the ECharts gallery examples with invented, seeded data."""
import datetime, json, math, os, random

OUT = '/home/user/swift-diagram-gallery/Sources/DiagramGallery/Resources/Examples/echarts'
os.makedirs(OUT, exist_ok=True)
R = random.Random(612)
files = {}


def r1(x, n=1):
    return round(x, n)


def title(text, sub=None):
    t = {'text': text, 'left': 'center', 'top': 8}
    if sub:
        t['subtext'] = sub
    return t


def grad(top, bottom):
    return {'type': 'linear', 'x': 0, 'y': 0, 'x2': 0, 'y2': 1,
            'colorStops': [{'offset': 0, 'color': top}, {'offset': 1, 'color': bottom}]}


months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec']

# ---------- Comparisons ----------
online = [round(320 + 22 * i + 60 * math.sin(i / 1.8) + R.uniform(-25, 25)) for i in range(12)]
store = [round(410 - 6 * i + 70 * math.cos(i / 2.2) + R.uniform(-25, 25)) for i in range(12)]
files['bars-with-markers.json'] = {
    'title': title('Online versus in-store orders', '2026, orders per month'),
    'legend': {'top': 58, 'data': ['Online', 'In store']},
    'grid': {'left': 60, 'right': 30, 'top': 100, 'bottom': 40},
    'xAxis': {'type': 'category', 'data': months},
    'yAxis': {'type': 'value', 'name': 'Orders'},
    'series': [
        {'name': 'Online', 'type': 'bar', 'data': online, 'itemStyle': {'color': grad('#5470c6', '#91a7ff'), 'borderRadius': [4, 4, 0, 0]},
         'markPoint': {'data': [{'type': 'max', 'name': 'Peak'}, {'type': 'min', 'name': 'Low'}]},
         'markLine': {'data': [{'type': 'average', 'name': 'Average'}], 'lineStyle': {'type': 'dashed'}}},
        {'name': 'In store', 'type': 'bar', 'data': store, 'itemStyle': {'color': grad('#ee6666', '#ffb3b3'), 'borderRadius': [4, 4, 0, 0]},
         'markPoint': {'data': [{'type': 'max', 'name': 'Peak'}, {'type': 'min', 'name': 'Low'}]},
         'markLine': {'data': [{'type': 'average', 'name': 'Average'}], 'lineStyle': {'type': 'dashed'}}},
    ],
}

dims = [('Battery', 100), ('Camera', 100), ('Display', 100), ('Performance', 100), ('Durability', 100), ('Price value', 100)]
files['radar-comparison.json'] = {
    'title': title('Three phones compared', 'Review scores out of 100'),
    'legend': {'bottom': 10, 'data': ['Nimbus X', 'Pebble 9', 'Vertex Pro']},
    'radar': {'indicator': [{'name': n, 'max': m} for n, m in dims], 'center': ['50%', '55%'], 'radius': '62%',
              'shape': 'polygon', 'splitNumber': 5,
              'splitArea': {'areaStyle': {'color': ['rgba(84,112,198,0.02)', 'rgba(84,112,198,0.06)']}}},
    'series': [{'type': 'radar', 'symbolSize': 6, 'areaStyle': {'opacity': 0.18}, 'data': [
        {'name': 'Nimbus X', 'value': [88, 72, 81, 76, 90, 84]},
        {'name': 'Pebble 9', 'value': [70, 85, 78, 69, 74, 95]},
        {'name': 'Vertex Pro', 'value': [79, 94, 92, 95, 82, 61]},
    ]}],
}


def quartiles(xs):
    xs = sorted(xs)
    def q(p):
        k = (len(xs) - 1) * p
        f = math.floor(k)
        c = min(f + 1, len(xs) - 1)
        return xs[f] + (xs[c] - xs[f]) * (k - f)
    return q(0), q(0.25), q(0.5), q(0.75), q(1)


labs = ['Lab A', 'Lab B', 'Lab C', 'Lab D', 'Lab E', 'Lab F']
boxes, outliers = [], []
for i, lab in enumerate(labs):
    mu, sd = 299780 + R.uniform(-30, 30), 25 + 8 * i
    xs = [R.gauss(mu, sd) for _ in range(20)]
    _, q1, med, q3, _ = quartiles(xs)
    iqr = q3 - q1
    inside = [x for x in xs if q1 - 1.5 * iqr <= x <= q3 + 1.5 * iqr]
    outliers += [[lab, round(x)] for x in xs if x not in inside]
    outliers.append([lab, round(q3 + 2.2 * iqr + 5)]) if i in (1, 4) else None
    boxes.append([round(min(inside)), round(q1), round(med), round(q3), round(max(inside))])
files['boxplot-labs.json'] = {
    'title': title('Speed of light measured by six labs', 'Invented repeated measurements, km/s, 20 runs per lab'),
    'grid': {'left': 80, 'right': 30, 'top': 80, 'bottom': 50},
    'xAxis': {'type': 'category', 'data': labs, 'boundaryGap': True},
    'yAxis': {'type': 'value', 'name': 'km/s', 'scale': True, 'splitArea': {'show': True}},
    'series': [
        {'name': 'Measurements', 'type': 'boxplot', 'data': boxes, 'itemStyle': {'color': '#e8f1fb', 'borderColor': '#3b6fb6', 'borderWidth': 1.5}},
        {'name': 'Outliers', 'type': 'scatter', 'data': outliers, 'symbolSize': 8, 'itemStyle': {'color': '#d9534f'}},
    ],
}

# ---------- Trends over time ----------
start = datetime.date(2026, 3, 1)
dates, aqi = [], []
v = 60
for d in range(92):
    day = start + datetime.timedelta(days=d)
    v = max(12, min(230, v + R.uniform(-22, 22) + (35 if d in (30, 31, 63) else 0) - (v - 70) * 0.15))
    dates.append(day.isoformat())
    aqi.append(round(v))
files['air-quality-visualmap.json'] = {
    'title': title('Air quality index, spring 2026', 'Line coloured by a piecewise visual map'),
    'grid': {'left': 50, 'right': 130, 'top': 80, 'bottom': 40},
    'xAxis': {'type': 'category', 'data': dates, 'axisLabel': {'interval': 14}},
    'yAxis': {'type': 'value', 'name': 'AQI'},
    'visualMap': {'type': 'piecewise', 'right': 10, 'top': 'middle', 'dimension': 1, 'outOfRange': {'color': '#999999'},
                  'pieces': [{'gt': 0, 'lte': 50, 'color': '#2e9e4f', 'label': 'Good'},
                             {'gt': 50, 'lte': 100, 'color': '#f2c12e', 'label': 'Moderate'},
                             {'gt': 100, 'lte': 150, 'color': '#f28c28', 'label': 'Unhealthy (sensitive)'},
                             {'gt': 150, 'lte': 200, 'color': '#d63c3c', 'label': 'Unhealthy'},
                             {'gt': 200, 'color': '#7e3b8a', 'label': 'Very unhealthy'}]},
    'series': [{'name': 'AQI', 'type': 'line', 'data': aqi, 'smooth': True, 'symbol': 'none', 'lineStyle': {'width': 2},
                'areaStyle': {'opacity': 0.15},
                'markLine': {'silent': True, 'symbol': 'none', 'lineStyle': {'color': '#999999', 'type': 'dashed'},
                             'data': [{'yAxis': 50}, {'yAxis': 100}, {'yAxis': 150}]},
                'markArea': {'itemStyle': {'color': 'rgba(126,59,138,0.08)'},
                             'data': [[{'name': 'Wildfire smoke', 'xAxis': dates[29]}, {'xAxis': dates[36]}]]}}],
}

price = 84.0
ohlc, cdates = [], []
day = datetime.date(2026, 9, 1)
while len(ohlc) < 45:
    if day.weekday() < 5:
        o = price
        c = o + R.gauss(0.15, 1.6)
        hi = max(o, c) + abs(R.gauss(0, 0.8))
        lo = min(o, c) - abs(R.gauss(0, 0.8))
        ohlc.append([r1(o, 2), r1(c, 2), r1(lo, 2), r1(hi, 2)])
        cdates.append(day.strftime('%m-%d'))
        price = c
    day += datetime.timedelta(days=1)


def ma(n):
    out = []
    for i in range(len(ohlc)):
        out.append('-' if i < n - 1 else r1(sum(x[1] for x in ohlc[i - n + 1:i + 1]) / n, 2))
    return out


volume = [round(R.uniform(1.2, 4.5) * 1e6 * (1.6 if abs(x[1] - x[0]) > 2 else 1)) for x in ohlc]
files['candlestick-volume.json'] = {
    'title': title('Fictional share price, autumn 2026', 'Daily candles with moving averages and traded volume'),
    'legend': {'top': 56, 'data': ['Daily', 'MA5', 'MA10']},
    'grid': [{'left': 60, 'right': 30, 'top': 90, 'height': '52%'}, {'left': 60, 'right': 30, 'top': '80%', 'height': '12%'}],
    'xAxis': [{'type': 'category', 'data': cdates, 'boundaryGap': True, 'axisLabel': {'show': False}},
              {'type': 'category', 'gridIndex': 1, 'data': cdates, 'boundaryGap': True}],
    'yAxis': [{'scale': True, 'name': 'USD', 'splitArea': {'show': True}},
              {'gridIndex': 1, 'splitNumber': 2, 'axisLabel': {'show': False}, 'splitLine': {'show': False}}],
    'series': [
        {'name': 'Daily', 'type': 'candlestick', 'data': ohlc,
         'itemStyle': {'color': '#14b143', 'color0': '#ef232a', 'borderColor': '#14b143', 'borderColor0': '#ef232a'}},
        {'name': 'MA5', 'type': 'line', 'data': ma(5), 'smooth': True, 'showSymbol': False, 'lineStyle': {'width': 1.5}},
        {'name': 'MA10', 'type': 'line', 'data': ma(10), 'smooth': True, 'showSymbol': False, 'lineStyle': {'width': 1.5}},
        {'name': 'Volume', 'type': 'bar', 'xAxisIndex': 1, 'yAxisIndex': 1, 'data': volume, 'itemStyle': {'color': '#7fa7d9'}},
    ],
}

topics = {'Politics': (30, 0.2), 'Climate': (12, 0.9), 'Technology': (18, 0.5), 'Sport': (22, 1.7), 'Culture': (10, 2.5), 'Health': (15, 3.3)}
river = []
for d in range(30):
    day = (datetime.date(2026, 11, 1) + datetime.timedelta(days=d)).isoformat()
    for t, (b, ph) in topics.items():
        river.append([day, r1(max(2, b + 9 * math.sin(d / 4 + ph) + R.uniform(-3, 3))), t])
files['theme-river.json'] = {
    'title': title('Newsroom coverage by topic', 'Articles published per day, November 2026'),
    'legend': {'top': 56, 'data': list(topics)},
    'singleAxis': {'top': 100, 'bottom': 40, 'left': 40, 'right': 40, 'type': 'time', 'axisLabel': {'formatter': '{MMM} {d}'}},
    'series': [{'type': 'themeRiver', 'data': river, 'label': {'show': False}, 'emphasis': {'focus': 'self'}}],
}

cal = []
d0 = datetime.date(2026, 1, 1)
for i in range(365):
    day = d0 + datetime.timedelta(days=i)
    weekend = day.weekday() >= 5
    base = 1.5 if weekend else 7
    burst = 10 if 120 < i < 140 or 290 < i < 300 else 0
    n = max(0, round(R.gauss(base + burst, 3)))
    if 200 < i < 214:
        n = R.choice([0, 0, 1])
    cal.append([day.isoformat(), n])
files['calendar-heatmap.json'] = {
    'title': title('Commits per day in 2026', 'A calendar heatmap with a continuous visual map'),
    'visualMap': {'min': 0, 'max': 22, 'type': 'continuous', 'orient': 'horizontal', 'left': 'center', 'bottom': 20,
                  'inRange': {'color': ['#ebedf0', '#9be9a8', '#40c463', '#30a14e', '#216e39']}, 'text': ['More', 'Less'],
                  'calculable': False, 'itemHeight': 160},
    'calendar': {'range': '2026', 'top': 120, 'left': 40, 'right': 20, 'cellSize': ['auto', 15],
                 'itemStyle': {'borderWidth': 2, 'borderColor': 'rgba(255,255,255,0.8)'},
                 'splitLine': {'show': False}, 'yearLabel': {'show': False}, 'dayLabel': {'firstDay': 1, 'nameMap': 'en'},
                 'monthLabel': {'nameMap': 'en'}},
    'series': [{'type': 'heatmap', 'coordinateSystem': 'calendar', 'data': cal}],
}

# ---------- Part to whole ----------
budget = {
    'Housing': {'Rent': 1450, 'Utilities': 210, 'Insurance': 65},
    'Food': {'Groceries': 520, 'Restaurants': 230, 'Coffee': 60},
    'Transport': {'Transit pass': 95, 'Car payment': 310, 'Fuel': 140},
    'Lifestyle': {'Streaming': 38, 'Gym': 55, 'Hobbies': 120, 'Travel': 260},
    'Savings': {'Pension': 400, 'Emergency fund': 250},
}
files['sunburst-budget.json'] = {
    'title': title('Monthly household budget', 'Sunburst of categories and line items, USD'),
    'series': [{'type': 'sunburst', 'radius': ['12%', '82%'], 'center': ['50%', '56%'], 'sort': 'desc',
                'itemStyle': {'borderWidth': 2, 'borderColor': '#ffffff', 'borderRadius': 4},
                'label': {'rotate': 'radial', 'fontSize': 10},
                'levels': [{}, {'r0': '12%', 'r': '45%', 'label': {'rotate': 'tangential', 'fontSize': 12, 'fontWeight': 'bold'}},
                           {'r0': '45%', 'r': '82%', 'label': {'align': 'right'}, 'itemStyle': {'opacity': 0.8}}],
                'data': [{'name': k, 'children': [{'name': n, 'value': v} for n, v in items.items()]} for k, items in budget.items()]}],
}

sources = [('Organic search', 1840), ('Direct', 1120), ('Newsletter', 760), ('Social', 640), ('Referral', 420), ('Paid ads', 380)]
regions = [('North', 28), ('East', 22), ('South', 34), ('West', 40), ('Central', 18), ('Islands', 12), ('Coast', 26), ('Highlands', 15)]
files['donut-and-rose.json'] = {
    'title': title('Visitor sources and regional reach', 'A labelled donut beside a Nightingale rose'),
    'legend': {'bottom': 6, 'type': 'scroll'},
    'series': [
        {'name': 'Sources', 'type': 'pie', 'radius': ['34%', '58%'], 'center': ['27%', '52%'], 'avoidLabelOverlap': True,
         'itemStyle': {'borderRadius': 6, 'borderColor': '#ffffff', 'borderWidth': 2},
         'label': {'formatter': '{b}\n{d}%', 'fontSize': 11}, 'labelLine': {'length': 8, 'length2': 8},
         'data': [{'name': n, 'value': v} for n, v in sources]},
        {'name': 'Regions', 'type': 'pie', 'roseType': 'area', 'radius': ['10%', '58%'], 'center': ['74%', '52%'],
         'itemStyle': {'borderRadius': 5}, 'label': {'formatter': '{b}', 'fontSize': 11},
         'data': [{'name': n, 'value': v} for n, v in regions]},
    ],
}

services = {
    'Compute': {'Virtual machines': 4200, 'Containers': 2600, 'Functions': 900, 'GPU instances': 3100},
    'Storage': {'Object storage': 1800, 'Block volumes': 1200, 'Backups': 650, 'Archive': 240},
    'Data': {'Managed SQL': 2300, 'Data warehouse': 2900, 'Streaming': 800, 'Cache': 520},
    'Network': {'Egress': 1400, 'Load balancers': 610, 'CDN': 880, 'DNS': 90},
    'Other': {'Monitoring': 540, 'Secrets': 60, 'Support plan': 1200},
}
files['treemap-cloud-spend.json'] = {
    'title': title('Monthly cloud spend by service', 'Treemap of 19 line items in five groups, USD'),
    'series': [{'type': 'treemap', 'top': 70, 'bottom': 20, 'left': 10, 'right': 10, 'roam': False, 'nodeClick': False,
                'breadcrumb': {'show': False},
                'label': {'show': True, 'formatter': '{b}\n${c}', 'fontSize': 11},
                'upperLabel': {'show': True, 'height': 22, 'fontWeight': 'bold', 'color': '#ffffff', 'formatter': '{b}'},
                'levels': [{'itemStyle': {'borderWidth': 0, 'gapWidth': 4}, 'upperLabel': {'show': False}},
                           {'itemStyle': {'borderWidth': 4, 'gapWidth': 2, 'borderColorSaturation': 0.6}, 'colorSaturation': [0.35, 0.6]}],
                'data': [{'name': g, 'children': [{'name': n, 'value': v} for n, v in items.items()]} for g, items in services.items()]}],
}

files['gauges-progress.json'] = {
    'title': title('Data centre health', 'Three gauges with progress arcs and live-style readouts'),
    'series': [
        {'type': 'gauge', 'center': ['20%', '58%'], 'radius': '34%', 'startAngle': 210, 'endAngle': -30, 'min': 0, 'max': 100,
         'progress': {'show': True, 'width': 14, 'roundCap': True}, 'axisLine': {'lineStyle': {'width': 14}},
         'pointer': {'show': False}, 'axisTick': {'show': False}, 'splitLine': {'show': False}, 'axisLabel': {'show': False},
         'itemStyle': {'color': '#3ba272'}, 'title': {'offsetCenter': [0, '72%'], 'fontSize': 13},
         'detail': {'valueAnimation': False, 'offsetCenter': [0, '0%'], 'fontSize': 26, 'formatter': '{value}%'},
         'data': [{'value': 72, 'name': 'CPU load'}]},
        {'type': 'gauge', 'center': ['50%', '58%'], 'radius': '40%', 'min': 0, 'max': 40, 'splitNumber': 8,
         'progress': {'show': True, 'width': 10}, 'axisLine': {'lineStyle': {'width': 10}},
         'pointer': {'length': '60%', 'width': 5}, 'anchor': {'show': True, 'size': 12, 'itemStyle': {'borderWidth': 2, 'borderColor': '#5470c6'}},
         'axisTick': {'distance': -18, 'length': 6}, 'splitLine': {'distance': -22, 'length': 12},
         'axisLabel': {'distance': 4, 'fontSize': 10}, 'title': {'offsetCenter': [0, '80%'], 'fontSize': 13},
         'detail': {'offsetCenter': [0, '45%'], 'fontSize': 22, 'formatter': '{value} °C'},
         'data': [{'value': 27.5, 'name': 'Inlet temperature'}]},
        {'type': 'gauge', 'center': ['80%', '58%'], 'radius': '34%', 'startAngle': 90, 'endAngle': -270, 'min': 0, 'max': 100,
         'progress': {'show': True, 'width': 14, 'roundCap': True, 'itemStyle': {'color': '#ee6666'}},
         'axisLine': {'lineStyle': {'width': 14}}, 'pointer': {'show': False}, 'axisTick': {'show': False},
         'splitLine': {'show': False}, 'axisLabel': {'show': False}, 'title': {'offsetCenter': [0, '30%'], 'fontSize': 13},
         'detail': {'offsetCenter': [0, '-10%'], 'fontSize': 26, 'formatter': '{value}%'},
         'data': [{'value': 91, 'name': 'Disk used'}]},
    ],
}

# ---------- Flows & networks ----------
links = [
    ('Natural gas', 'Power plants', 38), ('Coal', 'Power plants', 22), ('Wind', 'Power plants', 14), ('Solar', 'Power plants', 9),
    ('Nuclear', 'Power plants', 17), ('Natural gas', 'Heating', 26), ('Oil', 'Transport', 52), ('Oil', 'Industry', 11),
    ('Power plants', 'Electricity', 61), ('Power plants', 'Conversion losses', 39), ('Electricity', 'Homes', 22),
    ('Electricity', 'Industry', 24), ('Electricity', 'Commercial', 15), ('Heating', 'Homes', 18), ('Heating', 'Commercial', 8),
    ('Transport', 'Useful energy', 14), ('Transport', 'Rejected heat', 38), ('Homes', 'Useful energy', 26),
    ('Homes', 'Rejected heat', 14), ('Industry', 'Useful energy', 23), ('Industry', 'Rejected heat', 12),
    ('Commercial', 'Useful energy', 15), ('Commercial', 'Rejected heat', 8),
]
nodes = []
for s, t, _ in links:
    for n in (s, t):
        if n not in nodes:
            nodes.append(n)
files['sankey-energy.json'] = {
    'title': title('National energy flow', 'Sankey diagram from primary sources to end use, exajoules'),
    'series': [{'type': 'sankey', 'top': 70, 'bottom': 20, 'left': 20, 'right': 110, 'nodeWidth': 14, 'nodeGap': 10,
                'layoutIterations': 64, 'emphasis': {'focus': 'adjacency'},
                'lineStyle': {'color': 'gradient', 'curveness': 0.5, 'opacity': 0.35},
                'label': {'fontSize': 11},
                'data': [{'name': n} for n in nodes],
                'links': [{'source': s, 'target': t, 'value': v} for s, t, v in links]}],
}

groups = ['Machine learning', 'Databases', 'Systems', 'Theory']
people = [('Ada', 0), ('Bao', 0), ('Chen', 0), ('Dara', 0), ('Elif', 0), ('Femi', 1), ('Greta', 1), ('Hiro', 1), ('Ines', 1),
          ('Jonas', 2), ('Kofi', 2), ('Lena', 2), ('Mateo', 2), ('Nia', 2), ('Omar', 3), ('Priya', 3), ('Quinn', 3), ('Rosa', 3)]
edges = set()
for i, (a, ga) in enumerate(people):
    for j, (b, gb) in enumerate(people):
        if i < j and R.random() < (0.45 if ga == gb else 0.06):
            edges.add((a, b))
deg = {n: 0 for n, _ in people}
for a, b in edges:
    deg[a] += 1
    deg[b] += 1
files['circular-graph.json'] = {
    'title': title('Co-authorship network', 'Circular graph layout; node size shows number of collaborators'),
    'legend': {'bottom': 8, 'data': groups},
    'series': [{'type': 'graph', 'layout': 'circular', 'circular': {'rotateLabel': True}, 'center': ['50%', '52%'], 'radius': '60%',
                'top': 80, 'bottom': 50,
                'categories': [{'name': g} for g in groups],
                'label': {'show': True, 'position': 'right', 'fontSize': 11},
                'lineStyle': {'color': 'source', 'curveness': 0.3, 'width': 1.5, 'opacity': 0.6},
                'data': [{'name': n, 'category': g, 'symbolSize': 10 + 3 * deg[n], 'value': deg[n]} for n, g in people],
                'links': [{'source': a, 'target': b} for a, b in sorted(edges)]}],
}

makes = ['Aurora', 'Borealis', 'Cascade']
cars = []
for i in range(30):
    m = makes[i % 3]
    hp = R.uniform(90, 160) + 60 * (i % 3)
    weight = 1000 + hp * 4.2 + R.uniform(-120, 120)
    cars.append([round(hp), round(weight), r1(9.2 - hp / 60 + R.uniform(-0.6, 0.6)), r1(16 - hp / 30 + R.uniform(-1.5, 1.5)),
                 R.choice([4, 4, 6, 6, 8]) if m != 'Aurora' else R.choice([3, 4, 4]), m])
files['parallel-cars.json'] = {
    'title': title('Thirty concept cars across five measures', 'Parallel coordinates coloured by maker'),
    'legend': {'bottom': 6, 'data': makes},
    'parallel': {'left': 60, 'right': 80, 'top': 90, 'bottom': 60, 'parallelAxisDefault': {'nameLocation': 'end', 'nameGap': 14}},
    'parallelAxis': [{'dim': 0, 'name': 'Power (hp)'}, {'dim': 1, 'name': 'Weight (kg)'},
                     {'dim': 2, 'name': 'Economy (km/l)'}, {'dim': 3, 'name': '0–100 (s)', 'inverse': True},
                     {'dim': 4, 'name': 'Cylinders', 'type': 'category', 'data': [3, 4, 6, 8]}],
    'series': [{'name': m, 'type': 'parallel', 'smooth': True, 'lineStyle': {'width': 2, 'opacity': 0.55},
                'data': [c[:5] for c in cars if c[5] == m]} for m in makes],
}

sections = [
    ('Comparisons', 'chart.bar', [
        ('bars-with-markers.json', 'Online versus in-store orders', 'Gradient bars with max/min mark points and an average mark line.'),
        ('radar-comparison.json', 'Three phones compared', 'A radar chart with filled, overlapping series.'),
        ('boxplot-labs.json', 'Repeated measurements by lab', 'Box plots from precomputed quartiles with outliers as a scatter series.'),
    ]),
    ('Trends over time', 'chart.line.uptrend.xyaxis', [
        ('air-quality-visualmap.json', 'Air quality index', 'A line coloured by a piecewise visual map, with mark lines and a mark area.'),
        ('candlestick-volume.json', 'Share price with volume', 'Candlesticks with moving averages and a volume panel on a second grid.'),
        ('theme-river.json', 'Newsroom coverage by topic', 'A theme river over a time single axis.'),
        ('calendar-heatmap.json', 'Commits per day', 'A year-long calendar heatmap with a continuous visual map.'),
    ]),
    ('Part to whole', 'chart.pie', [
        ('sunburst-budget.json', 'Monthly household budget', 'A two-level sunburst with radial and tangential labels.'),
        ('donut-and-rose.json', 'Visitor sources and regions', 'A labelled donut next to a Nightingale rose chart.'),
        ('treemap-cloud-spend.json', 'Cloud spend by service', 'A nested treemap with group headers and value labels.'),
        ('gauges-progress.json', 'Data centre health', 'Three gauge styles with progress arcs, a pointer and a ring.'),
    ]),
    ('Flows & networks', 'point.3.connected.trianglepath.dotted', [
        ('sankey-energy.json', 'National energy flow', 'A multi-level Sankey diagram with gradient links.'),
        ('circular-graph.json', 'Co-authorship network', 'A graph in a circular layout with categories and sized nodes.'),
        ('parallel-cars.json', 'Concept cars compared', 'Parallel coordinates with value and category axes.'),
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
