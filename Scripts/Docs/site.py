#!/usr/bin/env python3
"""Assembles the documentation site from DocC archives and the site inputs.

The site is one static directory, served below /<pathPrefix>/ (GitHub Pages of
a project repository):

    index.html, gallery/index.html   the pages, from Docs/Site
    <Module>/                        one DocC archive per product, built with
                                     --hosting-base-path <pathPrefix>/<Module>
    gallery/drawings/                the drawings of Docs/Site/gallery.json
    gallery/data/                    one dataset on every engine, view and theme:
                                     drawings and projected specifications
    gallery/manifest.json            what was drawn, from what, by which engine
    types/                           one page per model: every diagram type with
                                     its data, roles, options and engines
    engines/                         one page per engine: every example of the
                                     gallery app, cut from the engine's overview
                                     image, and manifest.json
    quickstart/, examples/           what the programs wrote, and their input
    assets/                          identity and icon
    build-info.json                  version, tag, commits and every route

Every drawing, command output and capability comes from the inputs that
Scripts/Docs/inputs.py made with the documented source. A drawing that is missing
there is an error, never a gap on the page. The page templates, styles and
identity come from the tooling checkout.

Docs/Site/site.json configures the content; Docs/DOCS-SITE.md explains it.
Adapted from Scripts/Docs/site.py of Swift Math Engine (Apache-2.0).
"""
import argparse
import concurrent.futures
import datetime
import glob
import html
import json
import os
import re
import shutil
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import diagram_types  # noqa: E402 - beside this script
import sheets  # noqa: E402 - beside this script

PLATFORMS = [('macOS', 'macOS'), ('iOS', 'iOS'), ('visionOS', 'visionOS'), ('linux', 'Linux')]
REACH = {'documentStyle': 'Full', 'source': 'Written into source', 'appearance': 'Light or dark', 'none': 'None'}


class SiteError(Exception):
    pass


def read(path):
    try:
        with open(path, encoding='utf-8') as f:
            return f.read()
    except FileNotFoundError:
        raise SiteError(f'{path} is missing') from None


def read_json(path):
    return json.loads(read(path))


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf-8') as f:
        f.write(text)


def esc(text):
    return html.escape(str(text), quote=True)


def number(value):
    return f'{value:g}'


def match_version(root, spec):
    found = re.search(spec['pattern'], read(os.path.join(root, spec['file'])))
    if not found:
        raise SiteError(f'{spec["file"]}: no match for {spec["pattern"]}')
    return found.group(1)


def inline_text(fragments):
    """Plain text of a DocC inline content list (abstracts)."""
    out = []
    for item in fragments or []:
        kind = item.get('type')
        if kind == 'text':
            out.append(item.get('text', ''))
        elif kind == 'codeVoice':
            out.append(item.get('code', ''))
        elif 'inlineContent' in item:
            out.append(inline_text(item['inlineContent']))
        elif kind == 'reference':
            out.append(item.get('overridingTitle') or item.get('identifier', '').rsplit('/', 1)[-1])
    return ''.join(out)


# ---------------------------------------------------------------------------
# Template: <!-- if:NAME --> … <!-- endif:NAME -->, <!-- if-not:NAME --> …
# <!-- endif-not:NAME -->, and {{placeholder}}. Blocks of different names may
# nest; an unknown placeholder or an unbalanced block is an error.

BLOCK = re.compile(r'[ \t]*<!-- (if|if-not):([^ ]+) -->\n?(.*?)[ \t]*<!-- end\1:\2 -->\n?', re.S)
PLACEHOLDER = re.compile(r'\{\{([^{}]+)\}\}')


def render_template(text, flags, resolve):
    while True:
        new = BLOCK.sub(lambda m: m.group(3) if (m.group(2) in flags) == (m.group(1) == 'if') else '', text)
        if new == text:
            break
        text = new
    left = re.search(r'<!-- (end)?(if|if-not)[:-][^>]*-->', text)
    if left:
        raise SiteError(f'unbalanced template block: {left.group(0)}')

    def substitute(m):
        value = resolve(m.group(1).strip())
        if value is None:
            raise SiteError(f'unknown placeholder {{{{{m.group(1)}}}}}')
        return value
    return PLACEHOLDER.sub(substitute, text)


def deep_merge(base, over):
    merged = dict(base)
    for key, value in over.items():
        merged[key] = deep_merge(merged[key], value) if isinstance(value, dict) and isinstance(merged.get(key), dict) else value
    return merged


def format_date(stamp):
    day = datetime.datetime.fromisoformat(stamp.replace('Z', '+00:00'))
    return f'{day.day} {day.strftime("%B %Y")}'


def svg_size(text):
    root = re.search(r'<svg\b[^>]*>', text)
    found = root and [re.search(rf'\s{name}="([\d.]+)(?:px|pt)?"', root.group(0)) for name in ('width', 'height')]
    if not found or not all(found):
        raise SiteError('an SVG states no size')
    return float(found[0].group(1)), float(found[1].group(1))


# ---------------------------------------------------------------------------
# One dataset

def pivot(rows, context):
    """{(category, segment): value} in the declared orders; every pair once."""
    values = {}
    for row in rows:
        key = row['category'], row['segment']
        if key in values:
            raise SiteError(f'the gallery dataset lists {key} twice')
        values[key] = row['value']
    expected = {(c, s) for c in context['categoryOrder'] for s in context['segmentOrder']}
    if set(values) != expected:
        raise SiteError('the gallery dataset does not have one value for every category and segment')
    return values


def data_table(rows, context):
    values, segments = pivot(rows, context), context['segmentOrder']
    head = ''.join(f'<th scope="col" class="number">{esc(s)}</th>' for s in segments)
    body = ''.join(
        f'<tr><th scope="row">{esc(c)}</th>'
        + ''.join(f'<td class="number">{number(values[c, s])}</td>' for s in segments)
        + f'<td class="number">{number(sum(values[c, s] for s in segments))}</td></tr>'
        for c in context['categoryOrder'])
    return (f'<table><caption>Units sold ({esc(context["unit"])})</caption><thead><tr><th scope="col">City</th>{head}'
            f'<th scope="col" class="number">Total</th></tr></thead><tbody>{body}</tbody></table>')


def duplicate_table(rows):
    seen, lines, wrong = {}, [], set()
    for index, row in enumerate(rows):
        key = row['category'], row['segment']
        if key in seen:
            wrong |= {seen[key], index}
        seen.setdefault(key, index)
    if not wrong:
        raise SiteError('duplicate.json has no duplicate row')
    for index, row in enumerate(rows):
        mark = ' class="wrong-row"' if index in wrong else ''
        note = '<strong>twice</strong>' if index in wrong else ''
        lines.append(f'<tr{mark}><th scope="row"><code>data[{index}]</code></th><td>{esc(row["category"])}</td>'
                     f'<td>{esc(row["segment"])}</td><td class="number">{number(row["value"])}</td><td>{note}</td></tr>')
    return ('<table><caption>duplicate.json</caption><thead><tr><th scope="col">Row</th><th scope="col">City</th>'
            '<th scope="col">Segment</th><th scope="col" class="number">Value</th><th scope="col">Problem</th></tr></thead>'
            f'<tbody>{"".join(lines)}</tbody></table>')


# ---------------------------------------------------------------------------
# Capabilities

def platform_state(backend, platform, evidence):
    """(state, label, note) of one renderer on one platform.

    `evidence` maps a platform to the SiteGallery manifest made on it."""
    if platform not in backend['platforms']:
        return 'none', 'Not linked', None
    manifest = evidence.get(platform)
    if not manifest:
        return 'linked', 'Linked', None
    drawings = [d for d in manifest['drawings'] if d['language'] == backend['language']]
    if any(d['status'] == 'drawn' for d in drawings):
        return 'drawn', 'Drawn', None
    messages = [d['message'] for d in drawings if d.get('message')]
    if any(d['status'] == 'failed' for d in drawings):
        return 'failed', 'Linked, does not draw', messages[0]
    return 'linked', 'Linked', None


def capability_rows(backends, evidence, pages=None):
    """`pages` maps a language to the link to its engine page."""
    rows, notes = [], []
    for backend in backends:
        cells = []
        for platform, name in PLATFORMS:
            state, label, message = platform_state(backend, platform, evidence)
            cells.append(f'<td><span class="state {state}">{label}</span></td>')
            if message:
                notes.append(f'{backend["displayName"]} on {name}: {message}')
        reasons = ''
        if backend['limitations']:
            items = ''.join(f'<li>{esc(x)}</li>' for x in backend['limitations'])
            reasons = f'<details><summary>{len(backend["limitations"])}</summary><ul>{items}</ul></details>'
        rows.append(
            f'<tr><th scope="row">{esc(backend["displayName"])}<small><code>{esc(backend["language"])}</code> · '
            f'<a href="https://github.com/ThorFuchs/{esc(backend["package"])}">{esc(backend["package"])}</a></small>'
            f'<small>{esc(backend.get("engineVersion") or "")}</small>{(pages or {}).get(backend["language"], "")}</th>' + ''.join(cells)
            + f'<td>{esc(" + ".join(x.upper() for x in backend["outputs"]))}</td>'
              f'<td>{"Yes" if backend["dark"] else "No"}</td><td>{REACH[backend["themeReach"]]}</td><td>{reasons}</td></tr>')
    return rows, notes


# ---------------------------------------------------------------------------

class Site:
    def __init__(self, args):
        self.args = args
        self.tooling = os.path.abspath(args.tooling)
        self.source = os.path.abspath(args.source)
        self.inputs = os.path.abspath(args.inputs)
        self.out = os.path.abspath(args.out)
        self.config = read_json(os.path.join(self.tooling, args.config))
        self.selection = read_json(os.path.join(self.tooling, self.config['gallery']))
        self.prefix = '/' + self.config['pathPrefix'].strip('/') + '/'
        self.repo_url = f'https://github.com/{self.config["repository"]}'
        self.version = match_version(self.source, self.config['version'])
        self.flags = {args.mode}
        self.routes = {}
        self.root = ''
        self.page = ''
        self.written = []
        self.used = set()

    # -- Inputs ---------------------------------------------------------------
    def load_inputs(self):
        self.info = read_json(os.path.join(self.inputs, 'inputs.json'))
        if self.info['commit'] != self.args.sha or self.info['modified']:
            message = f'the inputs belong to {self.info["commit"][:7]}{" with changes" if self.info["modified"] else ""}, the source is {self.args.sha[:7]}'
            if self.args.mode == 'release':
                raise SiteError(message)
            print(f'warning: {message}', file=sys.stderr)
        self.manifest = read_json(os.path.join(self.inputs, 'gallery', 'manifest.json'))
        self.evidence = {self.manifest['platform']: self.manifest}
        if self.args.linux_manifest:
            linux = read_json(self.args.linux_manifest)
            if linux['platform'] != 'linux':
                raise SiteError(f'{self.args.linux_manifest} was made on {linux["platform"]}')
            self.evidence['linux'] = linux
        self.themes = {t['name']: t for t in self.manifest['themes']}
        self.commands = {c['id']: c for c in read_json(os.path.join(self.inputs, 'commands', 'commands.json'))}
        self.pdfs = {c['file']: c for c in read_json(os.path.join(self.inputs, 'pdf-checks.json'))}
        self.drawn = {d['id']: d for d in self.manifest['drawings']}
        self.files = []

    def place(self, source, target):
        """Copies one input to the site; both paths are relative."""
        path = os.path.join(self.inputs, source)
        if not os.path.isfile(path) or os.path.getsize(path) == 0:
            raise SiteError(f'{source} is missing from the inputs')
        full = os.path.join(self.out, target)
        os.makedirs(os.path.dirname(full), exist_ok=True)
        shutil.copy2(path, full)
        return path

    def place_drawing(self, source, target, **record):
        """Copies source.svg and source.pdf and records them in the manifest."""
        svg = read(self.place(f'{source}.svg', f'{target}.svg'))
        self.place(f'{source}.pdf', f'{target}.pdf')
        pdf = self.pdfs.get(f'{source}.pdf')
        if not pdf:
            raise SiteError(f'{source}.pdf was not opened by the PDF check')
        width, height = svg_size(svg)
        self.files.append({**record, 'svg': f'{target}.svg', 'pdf': f'{target}.pdf', 'width': width, 'height': height,
                           'pdfPages': pdf['pages'], 'pdfWidth': pdf['width'], 'pdfHeight': pdf['height'], 'pdfInk': pdf['ink']})
        return width, height

    def drawings(self):
        self.entries = {}
        for entry in self.selection['drawings']:
            drawn = self.drawn.get(entry['id'])
            if not drawn or drawn['status'] != 'drawn':
                raise SiteError(f'{entry["id"]} was not drawn: {(drawn or {}).get("message", "not in the manifest")}')
            size = self.place_drawing(f'gallery/{entry["id"]}', f'gallery/drawings/{entry["id"]}', id=entry['id'],
                                      language=entry['language'], engine=drawn['engineVersion'], theme=entry.get('theme'),
                                      appearance=drawn['appearance'], input=entry['file'])
            root = self.tooling if entry.get('from') == 'tooling' else self.source
            self.entries[entry['id']] = {**entry, 'size': size, 'engine': drawn['engineVersion'],
                                         'source': read(os.path.join(root, entry['file']))}

    def dataset(self):
        spec = self.config['dataset']
        examples = os.path.join(self.inputs, 'examples')
        for name in sorted(os.listdir(examples)):
            self.place(f'examples/{name}', f'examples/{name}')
        rows, context = read_json(os.path.join(examples, 'data.json')), read_json(os.path.join(examples, 'context.json'))
        self.charts = {}
        versions = {b['language']: b.get('engineVersion') for b in self.manifest['backends']}
        for view in spec['views']:
            for engine in spec['engines']:
                for theme in self.themes:
                    name = f'{view["specimen"]}.{engine["id"]}.{theme}'
                    size = self.place_drawing(f'dataset/{name}', f'gallery/data/{name}', id=name, language=engine['language'],
                                              engine=versions[engine['language']], theme=theme, selector=view['selector'],
                                              input='examples/data.json', specification=f'gallery/data/{name}.json')
                    self.place(f'dataset/{name}.json', f'gallery/data/{name}.json')
                    self.charts[name] = {'view': view, 'engine': engine, 'theme': theme, 'size': size,
                                         'version': versions[engine['language']]}
        self.values['data_table'] = data_table(rows, context)
        self.values['duplicate_table'] = duplicate_table(read_json(os.path.join(examples, 'duplicate.json')))
        self.summary = ', '.join(f'{c} {s} {number(v)}' for (c, s), v in sorted(
            pivot(rows, context).items(),
            key=lambda i: (context['categoryOrder'].index(i[0][0]), context['segmentOrder'].index(i[0][1]))))

    def quickstart(self):
        self.quick = {}
        for program, names in self.config['quickStart']['programs'].items():
            for name in names:
                self.quick[name] = self.place_drawing(f'quickstart/{name}', f'quickstart/{name}', id=f'quickstart-{name}',
                                                      input=f'{self.config["quickStart"]["package"]}/Sources/{program}/main.swift')
        self.values['quickstart_path'] = self.config['quickStart']['package']

    # -- Engines --------------------------------------------------------------
    def overviews(self):
        """Every example of the gallery app, from the overview image of its engine."""
        backends = {b['language']: b for b in self.manifest['backends']}
        self.engines = [dict(e) for e in self.config['engines']]
        listed, found = sorted(e['id'] for e in self.engines), sheets.engines_in(self.source)
        if listed != found:
            raise SiteError(f'site.json lists the engines {", ".join(listed)}, the source has examples for {", ".join(found) or "none"}')

        def cut(engine):
            name = engine['id']
            sheet = self.place(f'overviews/{name}.jpg', f'engines/{name}/overview.jpg')
            engine['chapters'] = sheets.read_chapters(self.source, name)
            engine['count'] = sum(len(c['examples']) for c in engine['chapters'])
            engine['thumbnail'] = sheets.cut(sheet, engine['count'], os.path.join(self.out, 'engines', name, 'examples'))
            engine['sheet_size'] = sheets.Layout.width, sheets.Layout(engine['count']).height
            engine['backend'] = backends[engine['language']]
        try:
            with concurrent.futures.ThreadPoolExecutor() as pool:
                list(pool.map(cut, self.engines))
        except sheets.SheetError as error:
            raise SiteError(str(error)) from None
        for engine in self.engines:
            index = 0
            for position, chapter in enumerate(engine['chapters'], 1):
                chapter['anchor'] = f'c{position}-' + re.sub(r'[^a-z0-9]+', '-', chapter['title'].lower()).strip('-')
                for example in chapter['examples']:
                    index += 1
                    example['thumbnail'] = f'engines/{engine["id"]}/examples/{index:03}.webp'
        self.values['engine_count'] = number_word(len(self.engines))
        self.values['example_count'] = f'{sum(e["count"] for e in self.engines):,}'

    def engine_cards(self, detailed):
        parts = []
        for engine in self.engines:
            base, (width, height) = f'{self.root}engines/{engine["id"]}/', sheets.CARD_SIZE
            text = f'<span class="abstract">{esc(engine["text"])}</span>' if detailed else ''
            parts.append(
                f'      <li><a href="{base}"><img src="{base}examples/card.webp" width="{width}" height="{height}" alt="" loading="lazy">'
                f'<span class="label"><strong>{esc(engine["title"])}</strong>{text}'
                f'<span class="meta">{engine["count"]} examples in {len(engine["chapters"])} groups</span></span></a></li>')
        return '\n'.join(parts)

    def engine_page(self, engine):
        base = f'{self.values["source_blob"]}/{sheets.EXAMPLES}/{engine["id"]}'
        width, height = engine['thumbnail']
        jump, parts = [], []
        for chapter in engine['chapters']:
            tiles = []
            for example in chapter['examples']:
                tier = f'<span class="meta">{esc(example["tier"].capitalize())}</span>' if example.get('tier') else ''
                tiles.append(
                    f'        <li><a href="{base}/{esc(example["file"])}"><img src="{self.root}{example["thumbnail"]}" width="{width}" '
                    f'height="{height}" alt="{esc(example["summary"])}" loading="lazy"><span>{esc(example["title"])}{tier}</span></a></li>')
            summary = f'\n      <p class="note">{esc(chapter["summary"])}</p>' if chapter['summary'] else ''
            jump.append(f'<li><a href="#{chapter["anchor"]}">{esc(chapter["title"])}</a></li>')
            parts.append(f'    <section class="chapter" id="{chapter["anchor"]}" aria-labelledby="{chapter["anchor"]}-title">\n'
                         f'      <h3 id="{chapter["anchor"]}-title">{esc(chapter["title"])}</h3>{summary}\n      <ul class="tiles">\n'
                         + '\n'.join(tiles) + '\n      </ul>\n    </section>')
        backend, place = engine['backend'], self.engines.index(engine)
        around = [f'<a href="../{e["id"]}/">{label} {esc(e["title"])}</a>' for e, label in
                  ((self.engines[place - 1], 'Previous:'), (self.engines[(place + 1) % len(self.engines)], 'Next:'))]
        return {
            'engine_title': esc(engine['title']), 'engine_text': esc(engine['text']), 'engine_id': engine['id'],
            'engine_examples': str(engine['count']), 'engine_groups': str(len(engine['chapters'])),
            'engine_package': esc(backend['package']), 'engine_language': esc(backend['language']),
            'engine_version': esc(backend.get('engineVersion') or ''),
            'engine_sheet_width': str(engine['sheet_size'][0]), 'engine_sheet_height': str(engine['sheet_size'][1]),
            'engine_jump': ''.join(jump), 'engine_chapters': '\n'.join(parts), 'engine_neighbours': ' · '.join(around),
        }

    def engine_pages(self):
        template = read(os.path.join(self.tooling, self.config['enginePage']))
        self.root = '../../'
        for engine in self.engines:
            self.page, values = f'engines/{engine["id"]}/', self.engine_page(engine)
            page = render_template(template, self.flags, lambda key: values[key] if key in values else self.value(key))
            self.write_page(f'engines/{engine["id"]}/index.html', page)

    # -- Diagram types --------------------------------------------------------
    def read_types(self):
        """An older documented commit has no such pages; the flag hides their links."""
        self.models = diagram_types.read(self.source)
        if self.models is None:
            return
        self.flags.add('types')
        types = [t for m in self.models for t in diagram_types.types_of(m)]
        self.example_images = {f'{e["id"]}/{x["file"]}': (e, x) for e in self.engines for c in e['chapters'] for x in c['examples']}
        self.values.update({
            'type_count': str(len(types)), 'model_count': number_word(len(self.models)),
            'type_family_count': str(sum(len(m['families']) for m in self.models)),
            'type_drawn': str(sum(map(diagram_types.is_drawn, types))),
            'type_document': str(sum(map(diagram_types.from_document, types))),
            'type_contracts': str(sum(1 for t in types if t['specimen'])),
        })

    def model_cards(self):
        parts = []
        for model in self.models:
            types = diagram_types.types_of(model)
            parts.append(f'      <li><a href="{model["id"]}/"><strong>{esc(model["name"])}</strong>'
                         f'<span class="abstract">{esc(model["purpose"])}</span>'
                         f'<span class="meta">{len(types)} types, {sum(map(diagram_types.is_drawn, types))} drawn today</span></a></li>')
        return '\n'.join(parts)

    def type_section(self, kind):
        lines = [f'    <section class="chapter type" id="{kind["anchor"]}" aria-labelledby="{kind["anchor"]}-title">',
                 f'      <h4 id="{kind["anchor"]}-title">{esc(kind["name"])}</h4>',
                 f'      <p>{esc(kind["purpose"])} <code>{esc(kind["id"])}</code></p>']
        if kind['engines']:
            drawn = []
            for route, text in diagram_types.ROUTES.items():
                names = [e['name'] for e in kind['engines'] if e['route'] == route]
                if names:
                    drawn.append(f'{esc(", ".join(names))} <span class="meta">{text}</span>')
            lines.append(f'      <p>Drawn by {"; ".join(drawn)}.</p>')
        else:
            lines.append('      <p>No engine draws it yet.</p>')
        # One picture per engine: the first of each, which is its simplest.
        tiles, seen = [], set()
        for path in kind['examples']:
            engine, example = self.example_images[path]
            if engine['id'] in seen:
                continue
            seen.add(engine['id'])
            width, height = engine['thumbnail']
            href = f'{self.values["source_blob"]}/{sheets.EXAMPLES}/{path}'
            tiles.append(f'        <li><a href="{href}"><img src="{self.root}{example["thumbnail"]}" width="{width}" height="{height}" '
                         f'alt="{esc(example["summary"])}" loading="lazy"><span>{esc(engine["title"])}</span></a></li>')
        if tiles:
            lines += ['      <ul class="tiles">', *tiles, '      </ul>']
        lines.append(self.contract(kind['specimen']) if kind['specimen'] else
                     '      <p class="note">The catalogue has no data contract for it yet.</p>')
        return '\n'.join([*lines, '    </section>'])

    def contract(self, specimen):
        def table(caption, heads, rows):
            if not rows:
                return ''
            head = ''.join(f'<th scope="col">{h}</th>' for h in heads)
            body = ''.join(f'<tr><th scope="row"><code>{esc(r[0])}</code></th>' + ''.join(f'<td>{esc(c)}</td>' for c in r[1:]) + '</tr>' for r in rows)
            return (f'        <div class="scroll" tabindex="0" role="region" aria-label="{caption} of {esc(specimen["name"])}">'
                    f'<table><caption>{caption}</caption><thead><tr>{head}</tr></thead><tbody>{body}</tbody></table></div>\n')
        roles = [(r['name'], r['kind'], r.get('scale') or '', 'yes' if r['required'] else 'no',
                  ' and '.join(x for x in ('unit', 'order') if r.get(x)))
                 for r in specimen['input']['roles']]

        def settings(items):
            return [(name, diagram_types.values(schema), diagram_types.standard(schema)) for name, schema in items]
        return ('      <details class="contract"><summary>Data, options and presentation</summary>\n'
                + table('Roles for the data', ('Role', 'Kind', 'Scale', 'Required', 'Reads the column’s'), roles)
                + table('Options', ('Option', 'Values', 'Standard'), settings(diagram_types.options(specimen)))
                + table('Presentation', ('Setting', 'Values', 'Standard'), settings(diagram_types.presentation(specimen)))
                + f'        <p>An example to start from: <code>diagram-engine document {esc(specimen["selector"])}</code></p>\n      </details>')

    def type_pages(self):
        if self.models is None:
            return
        def write_page(template, target, values):
            self.root, self.page = '../' * target.count('/'), target
            page = render_template(read(os.path.join(self.tooling, template)), self.flags,
                                   lambda key: values[key] if key in values else self.value(key))
            self.write_page(target, page)
        write_page('Docs/Site/types.html', 'types/index.html', {'model_cards': self.model_cards()})
        for place, model in enumerate(self.models):
            self.root = '../../'
            types = diagram_types.types_of(model)
            families = [f'    <h3>{esc(f["name"])}</h3>\n    <p class="note">{esc(f["purpose"])}</p>\n'
                        + '\n'.join(map(self.type_section, f['types'])) for f in model['families']]
            around = [f'<a href="../{m["id"]}/">{label} {esc(m["name"])}</a>' for m, label in
                      ((self.models[place - 1], 'Previous:'), (self.models[(place + 1) % len(self.models)], 'Next:'))]
            write_page('Docs/Site/model.html', f'types/{model["id"]}/index.html', {
                'model_name': esc(model['name']), 'model_text': esc(model['purpose']), 'model_id': model['id'],
                'model_types': str(len(types)), 'model_drawn': str(sum(map(diagram_types.is_drawn, types))),
                'model_document': str(sum(map(diagram_types.from_document, types))),
                'model_jump': ''.join(f'<li><a href="#{t["anchor"]}">{esc(t["name"])}</a></li>' for t in types),
                'model_families': '\n'.join(families), 'model_neighbours': ' · '.join(around),
            })

    # -- DocC archives --------------------------------------------------------
    def docc(self):
        built = read(os.path.join(self.args.archives, 'modules.txt')).split()
        if not built:
            raise SiteError('no DocC archive was built')
        known = [m['name'] for m in self.config['modules']]
        unknown = [m for m in built if m not in known]
        if unknown:
            raise SiteError(f'archives without an entry in site.json: {", ".join(unknown)}')
        self.modules = [dict(m) for m in self.config['modules'] if m['name'] in built]
        theme = read_json(os.path.join(self.tooling, self.config['docc']['theme']))
        header = read(os.path.join(self.tooling, self.config['docc']['header']))
        for module in self.modules:
            name, root = module['name'], module.get('root', module['name']).lower()
            target = os.path.join(self.out, name)
            shutil.copytree(os.path.join(self.args.archives, f'{name}.doccarchive'), target)
            if f'var baseUrl = "{self.prefix}{name}/"' not in read(os.path.join(target, 'index.html')):
                raise SiteError(f'{name}: archive is not built for {self.prefix}{name}/ (docs.sh needs DOCS_HOSTING_BASE)')
            # The site's colours and quick navigation, over the catalog's own theme.
            theme_path = os.path.join(target, 'theme-settings.json')
            own = read_json(theme_path) if os.path.exists(theme_path) else {}
            write(theme_path, json.dumps(deep_merge(own, theme), indent=2) + '\n')
            # A bar above DocC's navigation that leads back to the landing page.
            template = f'<template id="custom-header">{render_template(header, self.flags, self.value)}</template>'
            for path in glob.glob(os.path.join(target, '**', '*.html'), recursive=True):
                page = read(path)
                if 'id="custom-header"' not in page:
                    write(path, re.sub(r'(<body[^>]*>)', lambda m: m.group(1) + template, page, count=1))
            self.link_dependencies(target)
            page = read_json(os.path.join(target, 'data', 'documentation', f'{root}.json'))
            module['route'] = self.route(name, f'documentation/{root}')
            module['abstract'] = inline_text(page.get('abstract'))
            self.routes[name] = module['route']
            self.flags.add(f'module:{name}')
            folder = os.path.join(target, 'data', 'documentation', name.lower())
            for catalog in glob.glob(os.path.join(self.source, 'Sources', name, f'{name}.docc', '*.md')):
                file = os.path.basename(catalog)[:-3]
                if os.path.exists(os.path.join(folder, f'{file.lower()}.json')):
                    self.routes[f'{name}/{file}'] = self.route(name, f'documentation/{name.lower()}/{file.lower()}')

    def route(self, module, path):
        route = f'{module}/{path}/'
        if not os.path.exists(os.path.join(self.out, route, 'index.html')):
            raise SiteError(f'{route} has no static index.html')
        return route

    def link_dependencies(self, archive):
        """Source links into a package checkout lead to that package's repository."""
        pins = {}
        for pin in read_json(os.path.join(self.source, 'Package.resolved'))['pins']:
            location = re.sub(r'\.git$', '', pin['location'])
            pins[location.rsplit('/', 1)[-1]] = f'{location}/blob/{pin["state"]["revision"]}/'
        pattern = re.compile(re.escape(f'{self.repo_url}/blob/{self.args.sha}/.build/checkouts/') + r'([^/"]+)/')
        for path in glob.glob(os.path.join(archive, 'data', '**', '*.json'), recursive=True):
            text = read(path)
            plain = text.replace('\\/', '/')
            if '.build/checkouts/' in plain:
                write(path, pattern.sub(lambda m: pins[m.group(1)], plain))

    # -- Files from the tooling -----------------------------------------------
    def copy_tooling(self):
        for asset in self.config['assets']:
            shutil.copy2(os.path.join(self.tooling, asset), self.out)
        for entry in self.config['toolingFiles']:
            target = os.path.join(self.out, entry['to'])
            os.makedirs(os.path.dirname(target), exist_ok=True)
            shutil.copy2(os.path.join(self.tooling, entry['from']), target)

    # -- Markup ---------------------------------------------------------------
    def image(self, path, size, alt, lazy=True):
        loading = ' loading="lazy"' if lazy else ''
        return (f'<a class="drawing" href="{self.root}{path}" style="--w:{round(size[0])}px"><img src="{self.root}{path}" '
                f'width="{round(size[0])}" height="{round(size[1])}" alt="{esc(alt)}"{loading}></a>')

    def drawing(self, name):
        entry = self.entries.get(name)
        if not entry:
            raise SiteError(f'no drawing named {name} in gallery.json')
        self.used.add(name)
        return self.image(f'gallery/drawings/{name}.svg', entry['size'], entry['alt'])

    def figure_class(self, name):
        """A long, flat drawing gets the full width, or its labels would be too small."""
        width, height = self.entries[name]['size']
        return 'figure wide' if width > 700 and width > 3 * height else 'figure'

    def downloads(self, path, more=''):
        return (f'<span class="downloads"><a href="{self.root}{path}.svg">SVG</a>'
                f'<a href="{self.root}{path}.pdf">PDF</a>{more}</span>')

    def canvas(self, inner, background='#fff', label='Drawing'):
        return (f'<div class="canvas scroll" style="background:{esc(background)}" role="region" tabindex="0" '
                f'aria-label="{esc(label)}">{inner}</div>')

    def chart(self, name):
        chart = self.charts.get(name)
        if not chart:
            raise SiteError(f'no chart named {name}')
        alt = f'{chart["view"]["title"]} drawn by {chart["engine"]["title"]}: {self.summary}.'
        return self.image(f'gallery/data/{name}.svg', chart['size'], alt)

    def architecture(self):
        def one(shape, scheme):
            name = f'architecture-{shape}-{scheme}'
            self.used.add(name)
            return f'gallery/drawings/{name}.svg', self.entries[name]
        light, entry = one('wide', 'light')
        width, height = entry['size']
        tall = self.entries['architecture-tall-light']['size']
        return ('<picture>'
                f'<source media="(max-width: 760px) and (prefers-color-scheme: dark)" srcset="{one("tall", "dark")[0]}" width="{round(tall[0])}" height="{round(tall[1])}">'
                f'<source media="(max-width: 760px)" srcset="{one("tall", "light")[0]}" width="{round(tall[0])}" height="{round(tall[1])}">'
                f'<source media="(prefers-color-scheme: dark)" srcset="{one("wide", "dark")[0]}">'
                f'<img src="{light}" width="{round(width)}" height="{round(height)}" alt="{esc(entry["alt"])}"></picture>')

    def source_examples(self):
        parts = []
        for command in self.config['commands']:
            entry = next((e for e in self.entries.values() if e.get('command') and e['command'] in command['run']
                          and e['role'] == 'source' and command['run'].endswith('.svg')), None)
            if not entry:
                continue
            code = f'source-{entry["id"]}'
            parts.append(f'''    <article class="example">
      <div>
        <h3>{esc(entry["title"])}</h3>
        <p class="note">{esc(entry["engine"])} · <a href="../examples/{esc(entry["command"])}" download>{esc(entry["command"])}</a></p>
        <div class="code"><button class="copy" type="button" data-copy="{code}">Copy</button><pre id="{code}"><code>{esc(entry["source"].strip())}</code></pre></div>
        <div class="code"><pre><code>{esc(command["run"])}</code></pre></div>
      </div>
      <figure class="{self.figure_class(entry["id"])}">
        {self.canvas(self.drawing(entry["id"]), label=entry["title"])}
        <figcaption>{self.downloads("gallery/drawings/" + entry["id"])}</figcaption>
      </figure>
    </article>''')
        if len(parts) != sum(e['role'] == 'source' for e in self.entries.values()):
            raise SiteError('a drawing with the role source has no render command in site.json')
        return '\n'.join(parts)

    def comparisons(self):
        parts = []
        for view in self.config['dataset']['views']:
            for theme, tokens in self.themes.items():
                figures = []
                for engine in self.config['dataset']['engines']:
                    name = f'{view["specimen"]}.{engine["id"]}.{theme}'
                    chart = self.charts[name]
                    specification = read(os.path.join(self.inputs, 'dataset', f'{name}.json')).strip()
                    more = f'<a href="{self.root}gallery/data/{name}.json">Specification</a>'
                    figures.append(f'''        <figure class="figure">
          {self.canvas(self.chart(name), tokens["background"], ", ".join([view["title"], engine["title"], theme]))}
          <figcaption><strong>{esc(engine["title"])}</strong><span class="meta">{esc(chart["version"])}</span>
            {self.downloads("gallery/data/" + name, more)}
            <details><summary>Projected specification</summary><div class="code"><pre tabindex="0" aria-label="Specification for {esc(engine["title"])}"><code>{esc(specification)}</code></pre></div></details>
          </figcaption>
        </figure>''')
                parts.append(f'    <div class="comparison" data-view="{view["specimen"]}" data-theme="{theme}">\n'
                             f'      <h3>{esc(view["title"])}, {theme}</h3>\n      <div class="engines">\n'
                             + '\n'.join(figures) + '\n      </div>\n    </div>')
        return '\n'.join(parts)

    def chooser(self):
        def segment(name, label, options):
            items = ''.join(f'<label><input type="radio" name="{name}" value="{esc(value)}"{" checked" if i == 0 else ""}>{esc(text)}</label>'
                            for i, (value, text) in enumerate(options))
            return f'      <div class="segments" role="radiogroup" aria-label="{label}">{items}</div>'
        return '\n'.join([
            segment('view', 'View', [(v['specimen'], v['title']) for v in self.config['dataset']['views']]),
            segment('theme', 'Theme', [(t, t.capitalize()) for t in self.themes])])

    def cards(self, role):
        parts = []
        for entry in self.entries.values():
            if entry['role'] != role:
                continue
            name, title, code = entry['id'], esc(entry['title']), entry['source'].strip()
            tokens = self.themes.get(entry.get('theme'))
            background = tokens['background'] if tokens else '#fff'
            if len(code) < 20000:
                source = (f'<details><summary>Source</summary><div class="code"><pre tabindex="0" aria-label="Source of {title}">'
                          f'<code>{esc(code)}</code></pre></div></details>')
            else:
                source = f'<a href="{self.repo_url}/blob/{self.args.sha}/{esc(entry["file"])}">Source</a>'
            figure = (f'<figure class="{self.figure_class(name)}" id="drawing-{name}">{self.canvas(self.drawing(name), background, entry["title"])}'
                      f'<figcaption><strong>{title}</strong><span class="meta">{esc(entry["engine"])}</span>'
                      f'{self.downloads("gallery/drawings/" + name)}{source}</figcaption></figure>')
            parts.append(f'      <li>{figure}</li>' if role == 'gallery' else figure)
        return '\n'.join(parts)

    def teaser(self, names):
        parts = []
        for name in names:
            entry = self.entries[name]
            width, height = entry['size']
            parts.append(f'      <li><a href="gallery/#drawing-{name}"><span class="canvas"><img src="gallery/drawings/{name}.svg" '
                         f'width="{round(width)}" height="{round(height)}" alt="{esc(entry["alt"])}" loading="lazy"></span>'
                         f'<span>{esc(entry["title"])}</span></a></li>')
        return '\n'.join(parts)

    def capabilities(self):
        rows, notes = capability_rows(self.manifest['backends'], self.evidence, {
            e['language']: f'<small><a href="engines/{e["id"]}/">{e["count"]} examples</a></small>' for e in self.engines})
        head = ''.join(f'<th scope="col">{x}</th>' for x in
                       ['Engine', *(name for _, name in PLATFORMS), 'Output', 'Dark', 'Themes', 'Limits'])
        table = f'<table class="capabilities"><thead><tr>{head}</tr></thead><tbody>\n' + '\n'.join(rows) + '\n</tbody></table>'
        if 'linux' not in self.evidence:
            notes.append('This build was not tried on Linux.')
        self.values['capability_table'] = table
        self.values['capability_notes'] = ('<ul>' + ''.join(f'<li>{esc(n)}</li>' for n in notes) + '</ul>') if notes else ''

    # -- Values for the templates ---------------------------------------------
    def value(self, key):
        if key in self.values:
            return self.values[key]
        kind, _, name = key.partition(':')
        if kind in ('doc', 'article'):
            module = name.split('/')[0]
            if name not in self.routes and self.args.mode == 'release' and module in self.routes:
                # The page may be newer than the release: link what the release has.
                print(f'warning: {name} is not in this release, linking {module}', file=sys.stderr)
                return self.routes[module]
            if name not in self.routes:
                raise SiteError(f'{{{{{key}}}}}: {name} is not part of this build')
            return self.routes[name]
        if kind == 'command_lines':
            return esc('\n'.join(self.command(x)['run'] for x in name.split(',')))
        if kind == 'command_output':
            command = self.command(name)
            return esc((command['stderr'] if command['status'] else command['stdout']).strip())
        if kind == 'command_status':
            return str(self.command(name)['status'])
        if kind == 'program':
            package = self.config['quickStart']['package']
            return esc(read(os.path.join(self.tooling, package, 'Sources', name, 'main.swift')).rstrip())
        if kind == 'quickstart_figure':
            name, _, alt = name.partition('|')
            path = f'quickstart/{name}'
            image = self.image(f'{path}.svg', self.quick[name], alt, lazy=False)
            return (f'<figure class="figure">{self.canvas(image, label=alt)}'
                    f'<figcaption>{self.downloads(path)}</figcaption></figure>')
        if kind == 'background':
            return esc(self.themes[name]['background'])
        if kind == 'teaser':
            return self.teaser(name.split(','))
        makers = {'drawing': self.drawing, 'chart': self.chart}
        if kind in makers:
            return makers[kind](name)
        pages = {'architecture': self.architecture, 'source_examples': self.source_examples, 'comparisons': self.comparisons,
                 'chooser': self.chooser, 'gallery_examples': lambda: self.cards('gallery'),
                 'theme_examples': lambda: self.cards('theme'), 'site_header': self.site_header,
                 'engine_cards': lambda: self.engine_cards(True), 'engine_strip': lambda: self.engine_cards(False),
                 'site_footer': self.site_footer, 'preview_banner': self.preview_banner}
        return pages[key]() if key in pages else None

    def command(self, name):
        if name not in self.commands:
            raise SiteError(f'no command {name} in the inputs')
        return self.commands[name]

    def base_values(self):
        a = self.args
        line = f'from: "{self.version}"' if a.mode == 'release' else f'revision: "{a.sha}"'
        self.values = {
            'title': esc(self.config['title']), 'repository': esc(self.config['repository']), 'repo_url': self.repo_url,
            # A preview shows the revision it documents next to the version it carries.
            'version': esc(self.version if a.mode == 'release' else f'{self.version}+{a.sha[:7]}'),
            'package_version': esc(self.version), 'sha': a.sha, 'sha_short': a.sha[:7],
            'source_tree': f'{self.repo_url}/tree/{a.sha}', 'source_blob': f'{self.repo_url}/blob/{a.sha}',
            'tooling_blob': f'{self.repo_url}/blob/{a.tooling_sha}',
            'release_url': esc(a.release_url or f'{self.repo_url}/tree/{a.sha}'),
            'release_date': esc(format_date(a.release_date)) if a.release_date else '',
            'build_date': format_date(a.build_time), 'site_root': self.prefix,
            'preview_note': ' (preview of an unreleased revision)' if a.mode == 'preview' else '',
            'package_line': esc(f'.package(url: "{self.repo_url}.git", {line})'),
            'gallery_run': esc(f'git clone {self.repo_url}.git\ncd {self.config["repository"].split("/")[1]}/Apps/DiagramGallery\nswift run diagram-gallery'),
        }

    def input_values(self):
        runtime, recipes = self.manifest['runtime'], self.manifest['recipes']
        if (runtime['renders'], runtime['cacheHits'], runtime['sourceKept']) != (1, 1, True):
            raise SiteError(f'the runtime check failed: {runtime}')
        self.values.update({
            'language_count': number_word(len(self.manifest['backends'])),
            'runtime_renders': str(runtime['renders']), 'runtime_hits': str(runtime['cacheHits']),
            'runtime_missing': esc(runtime['missingRegistration']),
            'specimen_count': str(self.manifest['specimens']), 'recipe_specimens': str(len(recipes)),
            'recipe_count': str(sum(len(r['engines']) for r in recipes)),
            'comparison_count': str(len(self.charts)),
            'drawing_count': str(sum(e['role'] != 'page' for e in self.entries.values())),
            'module_cards': '\n'.join(
                f'      <li><a href="{m["route"]}"><strong>{esc(m.get("title", m["name"]))}</strong>'
                f'<span class="abstract">{esc(m["abstract"])}</span>'
                f'<span class="meta">{esc(m["platforms"])} · <code>{esc(m["entry"])}</code></span></a></li>'
                for m in self.modules),
        })

    # -- Shared page parts ----------------------------------------------------
    def current(self, folder):
        return ' aria-current="page"' if self.page.startswith(folder) else ''

    def site_header(self):
        r = self.root
        home = r or './'
        types = f'\n      <a href="{r}types/"{self.current("types/")}>Diagram types</a>' if self.models else ''
        return f'''<header class="top">
  <div class="wrap top-row">
    <a class="brand" href="{home}" aria-label="{self.values["title"]}, home">
      <img class="brand-mark" src="{r}assets/favicon.svg" width="32" height="32" alt="">
      <span class="brand-name">Swift Diagram <span>Engine</span></span>
    </a>
    <button class="nav-toggle" type="button" aria-expanded="false" aria-controls="site-nav">Menu</button>
    <nav id="site-nav" class="site-nav" aria-label="Site">
      <a href="{r}#get-started">Get started</a>
      <a href="{r}#capabilities">Capabilities</a>
      <a href="{r}#platforms">Platforms</a>
      <a href="{r}engines/"{self.current("engines/")}>Engines</a>{types}
      <a href="{r}gallery/"{self.current("gallery/")}>Gallery</a>
      <a href="{r}#reference">API reference</a>
      <a href="{self.repo_url}">GitHub</a>
    </nav>
  </div>
</header>'''

    def preview_banner(self):
        if self.args.mode != 'preview':
            return ''
        v = self.values
        return (f'<aside class="preview-banner" aria-label="Preview">\n  <div class="wrap"><strong>Preview.</strong> This site documents revision '
                f'<a href="{v["source_tree"]}"><code>{v["sha_short"]}</code></a>, which is not a published release.</div>\n</aside>')

    def site_footer(self):
        v = self.values
        return f'''<footer class="foot">
  <div class="wrap foot-grid">
    <p>Documentation for {v["title"]} <a href="{v["release_url"]}">{v["version"]}</a>, built from <a href="{v["source_tree"]}"><code>{v["sha_short"]}</code></a> on {v["build_date"]}. Released under the <a href="{v["source_blob"]}/LICENSE">Apache License 2.0</a>.</p>
    <p><a href="{self.repo_url}">Source</a> · <a href="{self.repo_url}/releases">Releases</a> · <a href="{v["source_blob"]}/CHANGELOG.md">Changelog</a> · <a href="{self.root}build-info.json">Build information</a></p>
  </div>
</footer>'''

    # -- Build ----------------------------------------------------------------
    def build(self):
        if os.path.isdir(self.out) and os.listdir(self.out):
            raise SiteError(f'{self.out} is not empty')
        os.makedirs(self.out, exist_ok=True)
        self.base_values()
        self.load_inputs()
        self.copy_tooling()
        self.docc()
        self.drawings()
        self.dataset()
        self.quickstart()
        self.overviews()
        self.read_types()
        self.input_values()
        self.capabilities()
        for target, template in self.config['pages'].items():
            self.root, self.page = '../' * target.count('/'), target
            page = render_template(read(os.path.join(self.tooling, template)), self.flags, self.value)
            self.write_page(target, page)
        self.engine_pages()
        self.type_pages()
        unused = [e for e in self.entries if e not in self.used]
        if unused:
            raise SiteError(f'gallery.json has drawings that no page shows: {", ".join(unused)}')
        self.root, self.page = self.prefix, ''
        write(os.path.join(self.out, '404.html'), not_found_page(self))
        self.records()

    def write_page(self, target, page):
        # Code that is wider than the page scrolls; the keyboard must reach it.
        write(os.path.join(self.out, target), re.sub(r'<pre(?![^>]*tabindex)', '<pre tabindex="0"', page))
        self.written.append(target)

    def records(self):
        a = self.args
        write(os.path.join(self.out, 'engines', 'manifest.json'), json.dumps({
            'commit': self.info['commit'], 'reproduce': 'swift run diagram-gallery-overview', 'engines': [{
                'id': e['id'], 'language': e['language'], 'engine': e['backend'].get('engineVersion'),
                'overview': f'engines/{e["id"]}/overview.jpg', 'width': e['sheet_size'][0], 'height': e['sheet_size'][1],
                'examples': [{'title': x['title'], 'file': f'{sheets.EXAMPLES}/{e["id"]}/{x["file"]}', 'thumbnail': x['thumbnail']}
                             for c in e['chapters'] for x in c['examples']]} for e in self.engines],
        }, indent=2, ensure_ascii=False) + '\n')
        write(os.path.join(self.out, 'gallery', 'manifest.json'), json.dumps({
            'commit': self.info['commit'], 'drawnOn': self.info['platform'], 'swift': self.info['swift'],
            'reproduce': 'python3 Scripts/Docs/inputs.py --out DIR', 'drawings': self.files,
            'dataSpecimens': self.manifest['recipes'],
        }, indent=2, ensure_ascii=False) + '\n')
        write(os.path.join(self.out, 'build-info.json'), json.dumps({
            'project': self.config['title'], 'repository': self.config['repository'], 'mode': a.mode,
            'version': self.version, 'tag': a.tag or None, 'commit': a.sha, 'releaseURL': a.release_url or None,
            'releaseDate': a.release_date or None, 'toolingCommit': a.tooling_sha, 'drawingsCommit': self.info['commit'],
            'built': a.build_time, 'pathPrefix': self.prefix, 'pages': self.written,
            'modules': {m['name']: m['route'] for m in self.modules},
            'articles': {k: v for k, v in sorted(self.routes.items()) if '/' in k},
            'platforms': {b['language']: {name: platform_state(b, p, self.evidence)[0] for p, name in PLATFORMS}
                          for b in self.manifest['backends']},
            'dependencies': self.info['dependencies'],
        }, indent=2) + '\n')


def number_word(n):
    words = ['no', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten', 'eleven', 'twelve', 'thirteen',
             'fourteen', 'fifteen']
    return words[n] if n < len(words) else str(n)


def not_found_page(site):
    v = site.values
    return f'''<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Page not found · {v["title"]}</title>
<link rel="stylesheet" href="{site.prefix}site.css"><link rel="icon" href="{site.prefix}assets/favicon.svg" type="image/svg+xml">
<script src="{site.prefix}site.js" defer></script></head>
<body>{site.site_header()}<main id="main" class="band"><div class="wrap">
<h1>Page not found</h1>
<p class="lead">This address is not part of the documentation for {v["title"]} {v["version"]}. A page may have moved between versions.</p>
<p class="actions"><a class="button primary" href="{site.prefix}">Home</a> <a class="button" href="{site.prefix}#reference">API reference</a></p>
</div></main></body></html>
'''


def main(argv):
    parser = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    parser.add_argument('--tooling', required=True, help='checkout with Docs/Site and this script')
    parser.add_argument('--tooling-sha', required=True)
    parser.add_argument('--source', required=True, help='checkout that was documented')
    parser.add_argument('--sha', required=True, help='commit of the source checkout')
    parser.add_argument('--archives', required=True, help='output directory of Scripts/CI/docs.sh')
    parser.add_argument('--inputs', required=True, help='output directory of Scripts/Docs/inputs.py')
    parser.add_argument('--linux-manifest', default='', help='manifest.json of SiteGallery on Linux')
    parser.add_argument('--out', required=True)
    parser.add_argument('--mode', choices=['release', 'preview'], required=True)
    parser.add_argument('--tag', default='')
    parser.add_argument('--release-url', default='')
    parser.add_argument('--release-date', default='')
    parser.add_argument('--build-time', default=datetime.datetime.now(datetime.timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ'))
    parser.add_argument('--config', default='Docs/Site/site.json')
    args = parser.parse_args(argv)
    if args.mode == 'release' and not (args.tag and args.release_url and args.release_date):
        parser.error('--mode release needs --tag, --release-url and --release-date')
    try:
        site = Site(args)
        if args.mode == 'release' and site.version != args.tag.removeprefix('v'):
            raise SiteError(f'the source says version {site.version}, but the release is {args.tag}')
        site.build()
    except SiteError as error:
        print(f'error: {error}', file=sys.stderr)
        return 1
    print(f'site for {site.version} ({args.mode}, {args.sha[:7]}) in {args.out}: '
          f'{len(site.modules)} modules, {len(site.files)} drawings')
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
