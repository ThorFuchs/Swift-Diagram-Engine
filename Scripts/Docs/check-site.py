#!/usr/bin/env python3
"""Checks a built documentation site before it is published.

    python3 Scripts/Docs/check-site.py SITE [--source DIR] [--expect-modules A,B]
                                            [--expect-version V] [--expect-sha SHA]
                                            [--external] [--report FILE]

SITE is the output of Scripts/Docs/site.py. The checks:

  structure   the pages, the 404 page and build-info.json exist; every module's
              route, data file and navigator index exist and its archive is
              built for <prefix>/<Module>/.
  links       every href, src and srcset of every HTML page resolves to a file
              of the site, stays below the path prefix, and every #fragment of
              a page exists. Every image has an alternative text and a size.
  docc        every local reference in the DocC render JSON (topics, images,
              downloads, videos) resolves inside its archive.
  version     the pages, the DocC header bar and build-info.json state
              the same version and commit, and the expected ones if given.
  drawings    every drawing of gallery/manifest.json is a well-formed SVG that
              runs no script and loads nothing from outside, and a PDF of one
              page of the same size that is not blank. Of the quick start and the
              commands, too.
  engines     every example of engines/manifest.json is on its engine's page, with
              its own picture, and the overview image has the stated size.
  data        in every chart of the shared dataset, the bars have the heights and
              the order of the rows, grouped or stacked as the view says, with the
              category and segment names. The specification holds every value.
  leaks       no page names the build machine's checkout paths.
  external    with --external: every https link of the pages answers. Links to a
              path of the documented commit are looked up in --source instead.

Exit status 1 lists every problem; 0 prints a summary.

Adapted from Scripts/Docs/check-site.py of Swift Math Engine (Apache-2.0).
"""
import argparse
import glob
import html.parser
import json
import os
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import xml.etree.ElementTree


class Links(html.parser.HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.urls = []
        self.ids = set()
        self.images = []

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        if 'id' in attrs:
            self.ids.add(attrs['id'])
        if tag == 'img':
            self.images.append(attrs)
        for name in ('href', 'src'):
            if attrs.get(name):
                self.urls.append((tag, attrs[name]))
        if attrs.get('srcset'):
            for part in attrs['srcset'].split(','):
                if part.strip():
                    self.urls.append((tag, part.strip().split()[0]))


def read(path):
    with open(path, encoding='utf-8', errors='replace') as f:
        return f.read()


def parse(path):
    parser = Links()
    parser.feed(read(path))
    return parser


class Checker:
    def __init__(self, args):
        self.args = args
        self.site = os.path.abspath(args.site)
        self.problems = []
        self.counts = {}
        info_path = os.path.join(self.site, 'build-info.json')
        if not os.path.exists(info_path):
            self.fail('structure', 'build-info.json is missing')
            self.info = {}
        else:
            self.info = json.loads(read(info_path))
        self.prefix = self.info.get('pathPrefix', '/')

    def fail(self, area, message):
        self.problems.append(f'[{area}] {message}')

    def count(self, area, n=1):
        self.counts[area] = self.counts.get(area, 0) + n

    def local_file(self, path):
        """The file that a site path (below the prefix) serves, or None."""
        path = urllib.parse.unquote(path)
        full = os.path.normpath(os.path.join(self.site, path.lstrip('/')))
        if not (full == self.site or full.startswith(self.site + os.sep)):
            return None
        if os.path.isdir(full):
            full = os.path.join(full, 'index.html')
        return full if os.path.isfile(full) else None

    # -------------------------------------------------------------------
    def structure(self):
        for name in [*self.info.get('pages', ['index.html']), '404.html', 'build-info.json']:
            if not os.path.isfile(os.path.join(self.site, name)):
                self.fail('structure', f'{name} is missing')
        modules = self.info.get('modules', {})
        if not modules:
            self.fail('structure', 'build-info.json lists no modules')
        if self.args.expect_modules:
            expected = set(self.args.expect_modules.split(','))
            if set(modules) != expected:
                self.fail('structure', f'modules {sorted(modules)} differ from the expected {sorted(expected)}')
        for name, route in modules.items():
            found = re.fullmatch(rf'{re.escape(name)}/documentation/([^/]+)/', route)
            lower = found.group(1) if found else name.lower()
            if not found:
                self.fail('structure', f'{name}: unexpected route {route}')
            for needed in (f'{route}index.html', f'{name}/data/documentation/{lower}.json',
                           f'{name}/index/index.json', f'{name}/index.html', f'{name}/theme-settings.json'):
                if not os.path.isfile(os.path.join(self.site, needed)):
                    self.fail('structure', f'{name}: {needed} is missing')
            shell = os.path.join(self.site, name, 'index.html')
            if os.path.isfile(shell):
                text = read(shell)
                if f'var baseUrl = "{self.prefix}{name}/"' not in text:
                    self.fail('structure', f'{name}: index.html is not built for {self.prefix}{name}/')
            self.count('modules')
        for key, route in self.info.get('articles', {}).items():
            if not os.path.isfile(os.path.join(self.site, route, 'index.html')):
                self.fail('structure', f'article {key}: {route}index.html is missing')
            self.count('articles')

    # -------------------------------------------------------------------
    def links(self):
        pages = {}
        for page in sorted(glob.glob(os.path.join(self.site, '**', '*.html'), recursive=True)):
            relative = os.path.relpath(page, self.site)
            top = relative.split(os.sep, 1)[0]
            # The DocC route pages are copies of one shell: check one per archive.
            if top in self.info.get('modules', {}) and relative != os.path.join(top, 'index.html'):
                continue
            pages[relative] = parse(page)
        self.ids = {os.path.join(self.site, page): parsed.ids for page, parsed in pages.items()}
        for page, parsed in pages.items():
            page_dir = '/' + os.path.dirname(page).replace(os.sep, '/')
            for tag, url in parsed.urls:
                self.check_url(page, page_dir, url, parsed.ids)
            for image in parsed.images:
                if 'alt' not in image:
                    self.fail('links', f'{page}: {image.get("src")} has no alternative text')
                if not (image.get('width') and image.get('height')):
                    self.fail('links', f'{page}: {image.get("src")} has no size')
            self.count('pages')

    def check_url(self, page, page_dir, url, ids):
        parts = urllib.parse.urlsplit(url)
        if parts.scheme in ('http', 'https'):
            if parts.scheme == 'http':
                self.fail('links', f'{page}: insecure link {url}')
            self.external.add(url.split('#')[0])
            return
        if parts.scheme in ('mailto', 'data') or url.startswith('javascript:'):
            return
        if parts.scheme or parts.netloc:
            self.fail('links', f'{page}: unexpected link {url}')
            return
        if not parts.path:
            if parts.fragment and parts.fragment not in ids:
                self.fail('links', f'{page}: no element with id "{parts.fragment}"')
            self.count('links')
            return
        if parts.path.startswith('/'):
            if not parts.path.startswith(self.prefix):
                self.fail('links', f'{page}: {url} escapes the prefix {self.prefix}')
                return
            path = parts.path[len(self.prefix):]
        else:
            path = os.path.normpath(os.path.join(page_dir, parts.path)).lstrip('/')
            if path.startswith('..'):
                self.fail('links', f'{page}: {url} leaves the site')
                return
        target = self.local_file(path)
        if not target:
            self.fail('links', f'{page}: {url} does not resolve')
        elif parts.fragment and target in self.ids:
            if parts.fragment not in self.ids[target]:
                self.fail('links', f'{page}: {url}: no element with id "{parts.fragment}"')
        self.count('links')

    # -------------------------------------------------------------------
    def docc(self):
        for name in self.info.get('modules', {}):
            root = os.path.join(self.site, name)
            for path in glob.glob(os.path.join(root, 'data', '**', '*.json'), recursive=True):
                data = json.loads(read(path))
                for key, ref in (data.get('references') or {}).items():
                    for url in reference_urls(ref):
                        self.check_docc_url(name, os.path.relpath(path, self.site), url)
                self.count('docc pages')

    def check_docc_url(self, module, page, url):
        parts = urllib.parse.urlsplit(url)
        if parts.scheme or parts.netloc or not parts.path.startswith('/'):
            return
        path = urllib.parse.unquote(parts.path)
        root = os.path.join(self.site, module)
        candidates = [root + path, root + '/data' + path.rstrip('/') + '.json', os.path.join(root + path, 'index.html')]
        if not any(os.path.isfile(c) for c in candidates):
            self.fail('docc', f'{page}: {url} does not resolve in {module}')
        self.count('docc references')

    # -------------------------------------------------------------------
    def version(self):
        version, commit = self.info.get('version'), self.info.get('commit')
        if self.args.expect_version and version != self.args.expect_version:
            self.fail('version', f'build-info.json says {version}, expected {self.args.expect_version}')
        if self.args.expect_sha and commit != self.args.expect_sha:
            self.fail('version', f'build-info.json says commit {commit}, expected {self.args.expect_sha}')
        if self.info.get('mode') == 'release':
            if (self.info.get('tag') or '').lstrip('v') != version:
                self.fail('version', f'release tag {self.info.get("tag")} does not match version {version}')
        elif self.info.get('mode') != 'preview':
            self.fail('version', f'unknown mode {self.info.get("mode")}')
        pages = self.info.get('pages', ['index.html'])
        for page in pages:
            path = os.path.join(self.site, page)
            if not os.path.isfile(path):
                continue
            text = read(path)
            if f'<meta name="swift-diagram-docs:version" content="{version}">' not in text:
                self.fail('version', f'{page} states another version')
            if f'<meta name="swift-diagram-docs:commit" content="{commit}">' not in text:
                self.fail('version', f'{page} states another commit')
            if self.info.get('mode') == 'preview' and 'class="preview-banner"' not in text:
                self.fail('version', f'{page}: a preview lacks its preview banner')
            if self.info.get('mode') == 'release' and 'class="preview-banner"' in text:
                self.fail('version', f'{page}: a release shows the preview banner')
            if page == 'index.html':
                line = f'from: "{version}")' if self.info.get('mode') == 'release' else f'revision: "{commit}")'
                if line not in text.replace('&quot;', '"'):
                    self.fail('version', f'the package line does not say {line[:-1]}')
        for name in self.info.get('modules', {}):
            shell = os.path.join(self.site, name, 'index.html')
            if os.path.isfile(shell) and f'Documentation for {version}' not in read(shell):
                self.fail('version', f'{name}: the header bar does not state {version}')
        self.count('version checks')

    # -------------------------------------------------------------------
    def drawings(self):
        path = os.path.join(self.site, 'gallery', 'manifest.json')
        if not os.path.isfile(path):
            self.fail('drawings', 'gallery/manifest.json is missing')
            return
        manifest = json.loads(read(path))
        for drawing in manifest['drawings']:
            for problem in drawing_problems(self.site, drawing):
                self.fail('drawings', f'{drawing["id"]}: {problem}')
            self.count('drawings')
        listed = {d['svg'] for d in manifest['drawings']}
        for found in glob.glob(os.path.join(self.site, 'gallery', '**', '*.svg'), recursive=True):
            if os.path.relpath(found, self.site) not in listed:
                self.fail('drawings', f'{os.path.relpath(found, self.site)} is not in the manifest')
        if not listed:
            self.fail('drawings', 'the manifest is empty')
        self.data([d for d in manifest['drawings'] if d.get('selector')])

    def engines(self):
        path = os.path.join(self.site, 'engines', 'manifest.json')
        if not os.path.isfile(path):
            self.fail('engines', 'engines/manifest.json is missing')
            return
        for engine in json.loads(read(path))['engines']:
            name, examples = engine['id'], engine['examples']
            size = jpeg_size(os.path.join(self.site, engine['overview']))
            if size != (engine['width'], engine['height']):
                self.fail('engines', f'{name}: the overview image is {size}, not {engine["width"]} × {engine["height"]}')
            page = os.path.join(self.site, 'engines', name, 'index.html')
            shown = [i['src'].rsplit('/', 1)[-1] for i in parse(page).images if '/examples/' in i['src'] and i.get('alt')] \
                if os.path.isfile(page) else []
            wanted = [e['thumbnail'].rsplit('/', 1)[-1] for e in examples]
            if not examples or shown != wanted or len(set(wanted)) != len(wanted):
                self.fail('engines', f'{name}: the page shows {len(shown)} of {len(wanted)} examples or another order')
            for example in examples:
                thumbnail = os.path.join(self.site, example['thumbnail'])
                if not os.path.isfile(thumbnail) or not is_webp(thumbnail):
                    self.fail('engines', f'{example["thumbnail"]} is missing or not a WebP image')
                self.count('gallery examples')
            self.count('engines')

    def data(self, charts):
        if not charts:
            self.fail('data', 'no chart of the shared dataset')
            return
        examples = os.path.join(self.site, 'examples')
        rows = json.loads(read(os.path.join(examples, 'data.json')))
        context = json.loads(read(os.path.join(examples, 'context.json')))
        for chart in charts:
            svg = read(os.path.join(self.site, chart['svg']))
            specification = json.loads(read(os.path.join(self.site, chart['specification'])))
            stacked = '/stacked' in chart['selector']
            for problem in chart_problems(svg, specification, rows, context, stacked):
                self.fail('data', f'{chart["id"]}: {problem}')
            self.count('charts compared with the data')

    # -------------------------------------------------------------------
    def leaks(self):
        needles = [p for p in (self.args.source and os.path.abspath(self.args.source),
                               os.environ.get('RUNNER_TEMP'), os.environ.get('GITHUB_WORKSPACE')) if p]
        needles += ['/Users/runner/', '/home/runner/', 'file://']
        for path in glob.glob(os.path.join(self.site, '**', '*'), recursive=True):
            if not path.endswith(('.html', '.json', '.css', '.js', '.svg')):
                continue
            # DocC's shells and render JSON are checked one archive at a time.
            text = read(path)
            for needle in needles:
                if needle in text:
                    self.fail('leaks', f'{os.path.relpath(path, self.site)} contains {needle}')
                    break
            self.count('files scanned')

    # -------------------------------------------------------------------
    def external_links(self):
        own = f'https://github.com/{self.info.get("repository")}/blob/{self.info.get("commit")}/'
        for url in sorted(self.external):
            if self.args.source and url.startswith(own):
                file = urllib.parse.unquote(url[len(own):])
                if not os.path.exists(os.path.join(self.args.source, file)):
                    self.fail('external', f'{url}: no such path in the documented commit')
                self.count('links into the documented commit')
                continue
            status = None
            for attempt in range(3):
                try:
                    request = urllib.request.Request(url, method='GET', headers={'User-Agent': 'docs-site-check'})
                    with urllib.request.urlopen(request, timeout=20) as response:
                        status = response.status
                    break
                except urllib.error.HTTPError as error:
                    status = error.code
                    if error.code not in (429, 500, 502, 503, 504):
                        break
                except (urllib.error.URLError, TimeoutError) as error:
                    status = str(error)
                time.sleep(2 * (attempt + 1))
            if status != 200:
                self.fail('external', f'{url}: {status}')
            self.count('external links')

    def run(self):
        self.external = set()
        self.structure()
        self.links()
        self.docc()
        self.version()
        self.drawings()
        self.engines()
        self.leaks()
        if self.args.external:
            self.external_links()
        return not self.problems


# ---------------------------------------------------------------------------
# Pictures

def jpeg_size(path):
    """(width, height) of a JPEG file, or None."""
    if not os.path.isfile(path):
        return None
    with open(path, 'rb') as f:
        data = f.read()
    position = 2
    while data[:2] == b'\xff\xd8' and position + 9 <= len(data) and data[position] == 0xff:
        marker, length = data[position + 1], int.from_bytes(data[position + 2:position + 4], 'big')
        if 0xc0 <= marker <= 0xcf and marker not in (0xc4, 0xc8, 0xcc):
            return int.from_bytes(data[position + 7:position + 9], 'big'), int.from_bytes(data[position + 5:position + 7], 'big')
        position += 2 + length
    return None


def is_webp(path):
    with open(path, 'rb') as f:
        head = f.read(12)
    return head[:4] == b'RIFF' and head[8:] == b'WEBP'


# ---------------------------------------------------------------------------
# Drawings

ACTIVE = {'script', 'iframe', 'object', 'embed', 'audio', 'video', 'form', 'input', 'link', 'meta', 'base'}


def svg_problems(text):
    """Why an SVG must not be published: broken, active or dependent on other files."""
    if '<!DOCTYPE' in text or '<!ENTITY' in text:
        return ['declares a document type or entities']
    try:
        root = xml.etree.ElementTree.fromstring(text)
    except xml.etree.ElementTree.ParseError as error:
        return [f'is not well-formed XML: {error}']
    problems = []
    if root.tag != '{http://www.w3.org/2000/svg}svg':
        problems.append(f'is a {root.tag}, not an SVG')
    for element in root.iter():
        if not isinstance(element.tag, str):
            continue
        name = element.tag.rsplit('}', 1)[-1].lower()
        if name in ACTIVE:
            problems.append(f'contains <{name}>')
        if name == 'style':
            problems += css_problems(element.text or '')
        for key, value in element.attrib.items():
            key = key.rsplit('}', 1)[-1].lower()
            if key.startswith('on'):
                problems.append(f'has the event handler {key}')
            elif key in ('href', 'src') and not re.match(r'#|data:image/(png|jpeg|gif|webp);', value.strip()):
                problems.append(f'refers to {value[:60]}')
            else:
                problems += css_problems(value)
    return problems


def css_problems(css):
    found = ['imports a style sheet'] if '@import' in css else []
    for url in re.findall(r'url\(\s*["\']?([^)"\']+)', css):
        if not url.startswith(('#', 'data:')):
            found.append(f'loads {url[:60]}')
    return found


def drawing_problems(site, drawing):
    for kind in ('svg', 'pdf'):
        if not os.path.isfile(os.path.join(site, drawing[kind])):
            return [f'{drawing[kind]} is missing']
    problems = svg_problems(read(os.path.join(site, drawing['svg'])))
    with open(os.path.join(site, drawing['pdf']), 'rb') as f:
        if not f.read(5) == b'%PDF-':
            problems.append('the PDF is not a PDF')
    if not (drawing['width'] > 0 and drawing['height'] > 0):
        problems.append('has no size')
    if drawing['pdfPages'] != 1:
        problems.append(f'the PDF has {drawing["pdfPages"]} pages')
    if drawing['pdfInk'] < 0.001:
        problems.append('the PDF page is blank')
    for side, pdf in (('width', 'pdfWidth'), ('height', 'pdfHeight')):
        if abs(drawing[side] - drawing[pdf]) > max(2, drawing[side] * 0.01):
            problems.append(f'{side} is {drawing[side]:g} in the SVG and {drawing[pdf]:g} in the PDF')
    return problems


# ---------------------------------------------------------------------------
# Data

def numbers(value):
    """Every number of a JSON value."""
    if isinstance(value, bool):
        return []
    if isinstance(value, (int, float)):
        return [value]
    items = value.values() if isinstance(value, dict) else value if isinstance(value, list) else []
    return [x for item in items for x in numbers(item)]


def bars(svg):
    """(x, top, width, height, fill) of every bar, whatever engine drew it.

    Vega and ECharts write a bar as a closed path of horizontal and vertical
    lines, Plot as a rect inside a group that is moved to its facet. With round
    corners ECharts and Plot write a path whose corners are arcs."""
    found = []
    root = xml.etree.ElementTree.fromstring(svg)

    def visit(element, fill, role, dx, dy):
        name = element.tag.rsplit('}', 1)[-1] if isinstance(element.tag, str) else ''
        fill = element.get('fill') or fill
        role = f'{role} {element.get("class", "")} {element.get("aria-label", "")}'
        for move in re.finditer(r'translate\(\s*(-?[\d.]+)(?:[\s,]+(-?[\d.]+))?\s*\)', element.get('transform', '')):
            dx, dy = dx + float(move.group(1)), dy + float(move.group(2) or 0)
        if name == 'rect' and ' bar' in f' {role}':
            x, y, width, height = (float(element.get(k, 0)) for k in ('x', 'y', 'width', 'height'))
            found.append((x + dx, y + dy, width, height, fill))
        elif name == 'path':
            box = path_box(element.get('d', ''))
            if box:
                found.append((box[0] + dx, box[1] + dy, box[2], box[3], fill))
        for child in element:
            visit(child, fill, role, dx, dy)
    visit(root, None, '', 0, 0)
    colors = {}
    for bar in found:
        colors.setdefault(bar[4], []).append(bar)
    return colors


def path_box(d):
    """The box of a path that draws one closed upright rectangle, or None. Its corners may be quarter circles."""
    tokens = re.findall(r'[A-Za-z]|-?(?:\d+\.?\d*|\.\d+)(?:e-?\d+)?', d)
    x = y = 0.0
    points, index, rounded = [], 0, False
    if not tokens or tokens[0] != 'M' or tokens[-1].upper() != 'Z':
        return None
    command = ''
    while index < len(tokens):
        if tokens[index].isalpha():
            command = tokens[index]
            index += 1
            if command in 'zZ':
                break
        count = {'M': 2, 'L': 2, 'H': 1, 'V': 1, 'A': 7}.get(command.upper())
        if not count or index + count > len(tokens):
            return None
        try:
            values = [float(t) for t in tokens[index:index + count]]
        except ValueError:
            return None
        index += count
        relative = command.islower()
        if command.upper() in 'ML':
            x, y = (x + values[0], y + values[1]) if relative else values
        elif command.upper() == 'A':
            end = (x + values[5], y + values[6]) if relative else tuple(values[5:])
            # A corner goes as far across as down, by its radius.
            if values[0] != values[1] or any(abs(abs(a - b) - values[0]) > 0.01 for a, b in zip(end, (x, y))):
                return None
            rounded = True
            x, y = end
        elif command.upper() == 'H':
            x = x + values[0] if relative else values[0]
        else:
            y = y + values[0] if relative else values[0]
        points.append((x, y))
        command = {'M': 'L', 'm': 'l'}.get(command, command)
    xs, ys = {round(p[0], 2) for p in points}, {round(p[1], 2) for p in points}
    if rounded:
        # Round corners add points, but every point stays on the edge of the box.
        if len(xs) < 2 or len(points) < 8 or any(round(px, 2) not in (min(xs), max(xs)) and round(py, 2) not in (min(ys), max(ys)) for px, py in points):
            return None
    elif len(xs) != 2 or len(ys) not in (1, 2) or len(points) < 4:
        return None
    return min(xs), min(ys), round(max(xs) - min(xs), 2), round(max(ys) - min(ys), 2)


def stack_gap(drawn):
    """The distance between the bars of a stack, or 0. A style may take a few points off each bar for it."""
    boxes = [b for color in drawn.values() for b in color if b[2] > 12 and b[3] > 0.5]
    gaps = [below[1] - above[1] - above[3] for above in boxes for below in boxes
            if abs(above[0] - below[0]) < 0.1 and abs(above[2] - below[2]) < 0.1]
    return min((gap for gap in gaps if 0 < gap <= 4), default=0)


def chart_problems(svg, specification, rows, context, stacked):
    problems = []
    categories, segments = context['categoryOrder'], context['segmentOrder']
    values = {(r['category'], r['segment']): r['value'] for r in rows}
    held = numbers(specification)
    for value in values.values():
        if value not in held:
            problems.append(f'the specification lacks the value {value}')
    text = ' '.join(xml.etree.ElementTree.fromstring(svg).itertext())
    for label in [*categories, *segments, context['unit']]:
        if label not in text:
            problems.append(f'the label {label} is missing')
    drawn = bars(svg)
    gap = stack_gap(drawn) if stacked else 0
    # The bars of a segment share a colour with the legend's swatch, which is
    # smaller. A zero draws a bar without height, which some engines leave out; find the
    # segments by their proportions rather than by a fixed count.
    matched = {}
    scale = None
    for color, boxes in drawn.items():
        boxes = [b for b in boxes if b[2] > 12 and b[3] > 0.5]
        for segment in segments:
            expected = [(c, values[c, segment]) for c in categories if values[c, segment] > 0]
            tall = sorted(sorted(boxes, key=lambda b: -b[3])[:len(expected)])
            if len(tall) != len(expected) or segment in matched:
                continue
            ratios = [(b[3] + gap) / v for b, (_, v) in zip(tall, expected)]
            if max(ratios) - min(ratios) > 0.03 * max(ratios) or (scale and abs(ratios[0] - scale) > 0.03 * scale):
                continue
            scale = scale or ratios[0]
            matched[segment] = {c: b for b, (c, _) in zip(tall, expected)}
            break
    if set(matched) != set(segments):
        missing = [s for s in segments if s not in matched]
        return problems + [f'no bars with the heights of {", ".join(missing)} in the declared order']
    for category in categories:
        first, second = (matched[s].get(category) for s in segments[:2])
        if not (first and second):
            continue
        same = abs(first[0] - second[0]) < 1
        if stacked and not (same and min(abs(first[1] + first[3] + gap - second[1]), abs(second[1] + second[3] + gap - first[1])) < 1.5):
            problems.append(f'the bars of {category} are not stacked')
        if not stacked and (same or second[0] < first[0] or abs(first[1] + first[3] - second[1] - second[3]) > 1.5):
            problems.append(f'the bars of {category} do not stand side by side in the declared order')
    return problems


def reference_urls(ref):
    if isinstance(ref.get('url'), str):
        yield ref['url']
    for variant in ref.get('variants') or []:
        if isinstance(variant.get('url'), str):
            yield variant['url']
    poster = ref.get('poster')
    if isinstance(poster, str) and poster.startswith('/'):
        yield poster


def main(argv):
    parser = argparse.ArgumentParser(description='Checks a built documentation site.')
    parser.add_argument('site')
    parser.add_argument('--source', help='the documented checkout, whose path no page may name')
    parser.add_argument('--expect-modules', help='comma-separated modules the site must document')
    parser.add_argument('--expect-version')
    parser.add_argument('--expect-sha')
    parser.add_argument('--external', action='store_true', help='also request every https link of the pages')
    parser.add_argument('--report', help='write the summary as Markdown to this file')
    args = parser.parse_args(argv)
    checker = Checker(args)
    ok = checker.run()
    info = checker.info
    lines = [f'Site {info.get("version")} ({info.get("mode")}) at {str(info.get("commit"))[:7]}, prefix {checker.prefix}',
             '', '| Check | Count |', '| --- | --- |']
    lines += [f'| {k} | {v:,} |' for k, v in checker.counts.items()]
    lines += ['', f'Modules: {", ".join(info.get("modules", {}))}']
    if checker.problems:
        lines += ['', f'{len(checker.problems)} problems:'] + [f'- {p}' for p in checker.problems]
    else:
        lines += ['', 'No problems.']
    report = '\n'.join(lines)
    print(report)
    if args.report:
        with open(args.report, 'a', encoding='utf-8') as f:
            f.write(report + '\n')
    return 0 if ok else 1


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
