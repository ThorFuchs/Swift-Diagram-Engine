#!/usr/bin/env python3
"""Tests of the documentation site's release decisions, pages and checks.

    python3 Scripts/Docs/test_docs_site.py

Adapted from Scripts/Docs/test_docs_site.py of Swift Math Engine (Apache-2.0).
"""
import contextlib
import importlib.util
import io
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

HERE = os.path.dirname(os.path.abspath(__file__))


def load(name, file):
    spec = importlib.util.spec_from_file_location(name, os.path.join(HERE, file))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


resolve = load('resolve_release', 'resolve-release.py')
native = load('native_inputs', 'native.py')
site = load('site', 'site.py')
check = load('check_site', 'check-site.py')
graphs = load('symbol_graphs', '../CI/symbol-graphs.py')
sheets, diagram_types = site.sheets, site.diagram_types


def release(tag, draft=False, prerelease=False, assets=()):
    return {'tag_name': tag, 'draft': draft, 'prerelease': prerelease,
            'html_url': f'https://github.com/o/r/releases/tag/{tag}', 'published_at': '2026-12-18T14:28:30Z',
            'assets': [{'name': a, 'browser_download_url': f'https://example.invalid/{a}'} for a in assets]}


RELEASES = [release('1.1.0-rc.1', prerelease=True), release('1.0.1', assets=['Gallery.dmg']), release('1.0.0'),
            release('1.0.0-rc.3', prerelease=True), release('2.0.0', draft=True)]
SHAS = {'1.0.1': 'a' * 40, '1.0.0': 'b' * 40, '1.1.0': 'c' * 40}


def published(tag, **flags):
    return {'action': 'published', 'release': release(tag, **flags)}


class NativeInputs(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.source = Path(temp.name) / 'source'
        self.bundle = Path(temp.name) / 'native'
        (self.source / 'Docs/Site').mkdir(parents=True)
        (self.source / 'Sources').mkdir()
        (self.bundle / 'inputs').mkdir(parents=True)
        self.lock = self.bundle / 'Package.resolved'
        self.lock.write_text('{"pins":[{"identity":"lib","state":{"revision":"abc"}}]}')
        self.git('init', '-q')
        self.edit('Sources/Sample.swift', 'public struct Sample {}')

    def git(self, *args):
        subprocess.run(['git', '-c', 'user.name=Tester', '-c', 'user.email=test@example.com',
                        *args], cwd=self.source, check=True)

    def edit(self, path, text):
        (self.source / path).write_text(text)
        self.git('add', path)
        self.git('commit', '-qm', path)

    def key(self):
        return native.key(self.source, self.source, self.lock)

    def test_native_fingerprint(self):
        before = self.key()
        self.edit('Docs/Site/site.css', 'body { color: red }')
        self.assertEqual(self.key(), before)
        for path in ['Docs/Site/gallery.json', 'Sources/Sample.swift']:
            self.edit(path, 'changed')
            self.assertNotEqual(self.key(), before)
            before = self.key()
        self.lock.write_text('{"pins":[]}')
        self.assertNotEqual(self.key(), before)

    def test_identity_and_source_link(self):
        key = self.key()
        (self.bundle / 'key').write_text(key)
        info = self.bundle / 'inputs/inputs.json'
        info.write_text('{"modified":false,"commit":"original"}')
        with self.assertRaisesRegex(ValueError, 'another release'):
            native.prepare(self.source, self.bundle, key, 'release', 'different')
        with self.assertRaisesRegex(ValueError, 'do not match'):
            native.prepare(self.source, self.bundle, 'wrong-key', 'preview', 'original')
        (self.bundle / 'checkout-uri').write_text('file:///old')
        (self.bundle / 'graphs').mkdir()
        graph = self.bundle / 'graphs/DiagramViews.symbols.json'
        graph.write_text('{"symbols":[{"location":{"uri":"file:///old/Sources/Sample.swift"}}]}')
        with patch.object(native, 'TOOLING', self.source):
            native.prepare(self.source, self.bundle, key, 'release', 'original')
        result = json.loads((self.source / '.docc-graphs' / graph.name).read_text())
        self.assertEqual(result['symbols'][0]['location']['uri'],
                         (self.source / 'Sources/Sample.swift').as_uri())


class ReleaseDecisions(unittest.TestCase):
    def decide(self, name, event, ref='refs/tags/x', releases=RELEASES):
        return resolve.decide(name, event, ref, 'main', releases, SHAS.__getitem__)

    def test_newest_stable_release_is_published(self):
        plan = self.decide('release', published('1.0.1'))
        self.assertEqual((plan['deploy'], plan['mode'], plan['tag'], plan['sha']), (True, 'release', '1.0.1', 'a' * 40))
        self.assertEqual(plan['assets'][0]['name'], 'Gallery.dmg')

    def test_older_tag_is_not_published(self):
        with self.assertRaisesRegex(resolve.Rejected, 'not the newest stable release'):
            self.decide('release', published('1.0.0'))

    def test_prerelease_and_draft_are_not_published(self):
        with self.assertRaisesRegex(resolve.Rejected, 'prerelease'):
            self.decide('release', published('1.1.0-rc.1', prerelease=True))
        with self.assertRaisesRegex(resolve.Rejected, 'draft'):
            self.decide('release', published('2.0.0', draft=True))

    def test_prerelease_version_without_flag_is_not_published(self):
        with self.assertRaisesRegex(resolve.Rejected, 'not a stable version'):
            self.decide('release', published('1.1.0-rc.1'))

    def test_edited_release_is_not_published(self):
        with self.assertRaisesRegex(resolve.Rejected, 'not published'):
            self.decide('release', {'action': 'edited', 'release': release('1.0.1')})

    def test_rejections_of_releases_do_not_fail_the_run(self):
        try:
            self.decide('release', published('1.0.0'))
        except resolve.Rejected as rejected:
            self.assertFalse(rejected.fatal)

    def test_manual_rebuild_resolves_current_stable_release(self):
        plan = self.decide('workflow_dispatch', {}, ref='refs/heads/main')
        self.assertEqual((plan['deploy'], plan['tag'], plan['sha']), (True, '1.0.1', 'a' * 40))

    def test_manual_rebuild_from_other_ref_fails(self):
        for ref in ('refs/heads/feature', 'refs/tags/1.0.0'):
            with self.assertRaises(resolve.Rejected) as context:
                self.decide('workflow_dispatch', {}, ref=ref)
            self.assertTrue(context.exception.fatal)

    def test_manual_rebuild_without_stable_release_fails(self):
        with self.assertRaisesRegex(resolve.Rejected, 'no stable release'):
            self.decide('workflow_dispatch', {}, ref='refs/heads/main', releases=[release('1.0.0-rc.1', prerelease=True)])

    def test_pull_request_is_a_preview(self):
        event = {'pull_request': {'number': 7, 'head': {'sha': 'd' * 40}}}
        plan = self.decide('pull_request', event)
        self.assertEqual((plan['build'], plan['deploy'], plan['mode'], plan['sha']), (True, False, 'preview', 'd' * 40))

    def test_highest_version_wins_over_list_order(self):
        newer = [release('1.0.10'), release('1.0.9'), release('1.0.2')]
        self.assertEqual(resolve.latest_stable(newer)['tag_name'], '1.0.10')

    def test_recheck_refuses_stale_builds(self):
        resolve.recheck('1.0.1', 'a' * 40, RELEASES, SHAS.__getitem__)
        with self.assertRaisesRegex(resolve.Rejected, 'no longer the newest'):
            resolve.recheck('1.0.1', 'a' * 40, RELEASES + [release('1.1.0')], SHAS.__getitem__)
        with self.assertRaisesRegex(resolve.Rejected, 'moved'):
            resolve.recheck('1.0.1', 'e' * 40, RELEASES, SHAS.__getitem__)


class Template(unittest.TestCase):
    def render(self, text, flags=(), values=None):
        return site.render_template(text, set(flags), (values or {}).get)

    def test_blocks_and_placeholders(self):
        text = 'a<!-- if:x -->X{{v}}<!-- endif:x -->b<!-- if-not:x -->N<!-- endif-not:x -->c'
        self.assertEqual(self.render(text, {'x'}, {'v': '1'}), 'aX1bc')
        self.assertEqual(self.render(text, set(), {'v': '1'}), 'abNc')

    def test_nested_blocks(self):
        text = '<!-- if:a -->A<!-- if:b -->B<!-- endif:b --><!-- endif:a -->'
        self.assertEqual(self.render(text, {'a'}), 'A')
        self.assertEqual(self.render(text, {'a', 'b'}), 'AB')
        self.assertEqual(self.render(text, {'b'}), '')

    def test_unknown_placeholder_and_unbalanced_block_fail(self):
        with self.assertRaises(site.SiteError):
            self.render('{{nope}}')
        with self.assertRaises(site.SiteError):
            self.render('<!-- if:a -->open')

    def test_source_text_is_escaped(self):
        self.assertEqual(site.esc('A["<b>x</b>"] --> B'), 'A[&quot;&lt;b&gt;x&lt;/b&gt;&quot;] --&gt; B')


CONTEXT = {'unit': 'Stück', 'categoryOrder': ['B', 'A'], 'segmentOrder': ['p', 'q']}
ROWS = [{'category': c, 'segment': s, 'value': v} for c, s, v in
        [('A', 'p', 40), ('A', 'q', 80), ('B', 'p', 60), ('B', 'q', 100)]]


class Tables(unittest.TestCase):
    def test_table_follows_the_declared_order(self):
        table = site.data_table(ROWS, CONTEXT)
        self.assertIn('<th scope="row">B</th><td class="number">60</td><td class="number">100</td><td class="number">160</td>', table)
        self.assertLess(table.index('>B<'), table.index('>A<'))

    def test_table_refuses_duplicate_and_missing_rows(self):
        with self.assertRaises(site.SiteError):
            site.data_table(ROWS + ROWS[:1], CONTEXT)
        with self.assertRaises(site.SiteError):
            site.data_table(ROWS[1:], CONTEXT)

    def test_duplicate_table_marks_both_rows(self):
        self.assertEqual(site.duplicate_table(ROWS + ROWS[:1]).count('wrong-row'), 2)
        with self.assertRaises(site.SiteError):
            site.duplicate_table(ROWS)


class Capabilities(unittest.TestCase):
    backend = {'language': 'x', 'platforms': ['macOS', 'iOS', 'linux']}

    def state(self, platform, **drawings):
        evidence = {p: {'drawings': [{'language': 'x', 'status': s, 'message': 'why'}]} for p, s in drawings.items()}
        return site.platform_state(self.backend, platform, evidence)

    def test_only_a_drawing_counts_as_drawn(self):
        self.assertEqual(self.state('macOS', macOS='drawn')[0], 'drawn')
        self.assertEqual(self.state('iOS', macOS='drawn')[0], 'linked')
        self.assertEqual(self.state('visionOS', macOS='drawn')[0], 'none')

    def test_a_linked_renderer_that_fails_says_why(self):
        self.assertEqual(self.state('linux', linux='failed'), ('failed', 'Linked, does not draw', 'why'))


def bar_chart(stacked, rows=ROWS):
    """The shape that Observable Plot writes: rects with the baseline at 200."""
    values, parts = {(r['category'], r['segment']): r['value'] for r in rows}, []
    for i, category in enumerate(CONTEXT['categoryOrder']):
        top = 200
        for j, segment in enumerate(CONTEXT['segmentOrder']):
            height = values[category, segment]
            x = 100 * i + (0 if stacked else 30 * j)
            y = (top if stacked else 200) - height
            top = y
            parts.append(f'<rect x="{x}" y="{y}" width="30" height="{height}" fill="{"#111" if j else "#999"}"/>')
    labels = ''.join(f'<text>{t}</text>' for t in ['Stück', 'A', 'B', 'p', 'q'])
    return f'<svg xmlns="http://www.w3.org/2000/svg"><g aria-label="bar">{"".join(parts)}</g>{labels}</svg>'


class Drawings(unittest.TestCase):
    def problems(self, body):
        return check.svg_problems(f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">{body}</svg>')

    def test_plain_svg_passes(self):
        self.assertEqual(self.problems('<style>.a{fill:url(#g)}</style><use xlink:href="#a"/><image href="data:image/png;base64,AA"/>'), [])

    def test_active_and_external_content_fails(self):
        for body in ('<script>1</script>', '<g onclick="x()"/>', '<image href="https://example.invalid/a.png"/>',
                     '<style>@import "a.css";</style>', '<rect fill="url(https://example.invalid/#g)"/>',
                     '<a href="javascript:x()"/>', '<foreignObject><iframe xmlns="http://www.w3.org/1999/xhtml"/></foreignObject>'):
            self.assertTrue(self.problems(body), body)
        self.assertTrue(check.svg_problems('<!DOCTYPE svg><svg/>'))
        self.assertTrue(check.svg_problems('<svg'))

    def chart(self, svg, rows=ROWS, stacked=False):
        return check.chart_problems(svg, {'data': ROWS}, rows, CONTEXT, stacked)

    def test_bars_match_the_rows(self):
        self.assertEqual(self.chart(bar_chart(False)), [])
        self.assertEqual(self.chart(bar_chart(True), stacked=True), [])

    def test_wrong_view_is_noticed(self):
        self.assertIn('not stacked', self.chart(bar_chart(False), stacked=True)[0])
        self.assertIn('side by side', self.chart(bar_chart(True))[0])

    def test_wrong_value_and_label_are_noticed(self):
        rows = [dict(r) for r in ROWS]
        rows[0]['value'] = 55
        self.assertTrue(self.chart(bar_chart(False, rows)))
        self.assertIn('the label Stück is missing', self.chart(bar_chart(False).replace('Stück', '')))
        self.assertIn('the specification lacks the value 40', check.chart_problems(bar_chart(False), {}, ROWS, CONTEXT, False))

    def test_vega_and_echarts_bars_are_read(self):
        self.assertEqual(check.path_box('M0,196h50v98h-50Z'), (0, 196, 50, 98))
        self.assertEqual(check.path_box('M310.9 388.1l82.2 0l0 -174.1l-82.2 0Z')[3], 174.1)
        self.assertIsNone(check.path_box('M0,0L10,10L0,20Z'))

    def test_round_corners_are_read(self):
        # Plot, ECharts, and Plot for a zero, whose corners have no radius.
        self.assertEqual(check.path_box('M60,20A8,8 0 0 1 68,12H132A8,8 0 0 1 140,20V92A8,8 0 0 1 132,100H68A8,8 0 0 1 60,92Z'), (60, 12, 80, 88))
        self.assertEqual(check.path_box('M8 0L22 0A8 8 0 0 1 30 8L30 40A8 8 0 0 1 22 48L8 48A8 8 0 0 1 0 40L0 8A8 8 0 0 1 8 0Z'), (0, 0, 30, 48))
        self.assertEqual(check.path_box('M60,90A0,0 0 0 1 60,90H140A0,0 0 0 1 140,90V90A0,0 0 0 1 140,90H60A0,0 0 0 1 60,90Z'), (60, 90, 80, 0))
        self.assertIsNone(check.path_box('M0,10A10,10 0 0 1 10,0A10,10 0 0 1 20,10A10,10 0 0 1 10,20A10,10 0 0 1 0,10Z'))

    def test_a_gap_in_a_stack_is_not_a_wrong_value(self):
        # Each bar is 2.5 shorter than its value, so the bars of a stack stand 2.5 apart.
        def spaced(rows):
            return re.sub(r'height="(\d+)"', lambda m: f'height="{int(m.group(1)) - 2.5}"', bar_chart(True, rows))
        self.assertEqual(self.chart(spaced(ROWS), stacked=True), [])
        wrong = [dict(r) for r in ROWS]
        wrong[0]['value'] = 44
        self.assertIn('no bars with the heights', self.chart(spaced(wrong), stacked=True)[0])


class Sheets(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.dir = Path(temp.name)

    def sheet(self, count, empty=None):
        from PIL import Image
        layout = sheets.Layout(count)
        image = Image.new('RGB', (layout.width, layout.height), 'white')
        for index in range(count):
            if index != empty:
                image.paste((index * 10, 0, 200), layout.art(index))
        image.save(self.dir / 'sheet.jpg')
        return self.dir / 'sheet.jpg'

    def test_layout_repeats_the_app(self):
        # Sizes the gallery app wrote on macOS.
        for count, height in ((14, 3156), (35, 3246), (59, 5306), (68, 3028), (120, 5182), (161, 6618)):
            self.assertEqual(sheets.Layout(count).height, height)

    def test_layout_constants_match_the_app(self):
        code = (Path(HERE).parents[1] / sheets.GALLERY / 'Sources/DiagramGallery/Overview.swift').read_text()
        for line in ('static let width = 3600', 'margin: CGFloat = 48, gap: CGFloat = 20, padding: CGFloat = 14',
                     'header: CGFloat = 80, captionHeight: CGFloat = 36', 'case ...16: 4', 'case ...60: 6', 'default: 9'):
            self.assertIn(line, code)

    def test_every_field_becomes_its_own_picture(self):
        from PIL import Image
        size = sheets.cut(self.sheet(14), 14, self.dir / 'out')
        self.assertEqual(len(list((self.dir / 'out').glob('[0-9]*.webp'))), 14)
        for index in (0, 5, 13):
            with Image.open(self.dir / 'out' / f'{index + 1:03}.webp') as picture:
                self.assertEqual(picture.size, size)
                self.assertAlmostEqual(picture.convert('RGB').getpixel((9, 9))[0], index * 10, delta=8)

    def test_a_sheet_with_few_rows_gives_a_card_too(self):
        from PIL import Image
        sheets.cut(self.sheet(5), 5, self.dir / 'out')
        with Image.open(self.dir / 'out/card.webp') as card:
            self.assertEqual(card.size, sheets.CARD_SIZE)

    def test_sheet_for_another_catalogue_or_with_an_empty_field_fails(self):
        with self.assertRaisesRegex(sheets.SheetError, '17 examples need'):
            sheets.cut(self.sheet(14), 17, self.dir / 'a')
        with self.assertRaisesRegex(sheets.SheetError, 'field 4 is empty'):
            sheets.cut(self.sheet(14, empty=3), 14, self.dir / 'b')

    def test_examples_come_in_the_order_of_the_app(self):
        folder = self.dir / sheets.EXAMPLES / 'demo'
        folder.mkdir(parents=True)
        for name in 'abcd':
            (folder / name).write_text(name)
        entries = [{'file': 'a'}, {'file': 'b', 'tier': 'showcase'}, {'file': 'c', 'tier': 'simple'}, {'file': 'd'}]
        (folder / 'catalog.json').write_text(json.dumps({'types': [{'title': 'T', 'examples': entries}, {'title': 'E', 'examples': []}]}))
        chapters = sheets.read_chapters(self.dir, 'demo')
        self.assertEqual([[e['file'] for e in c['examples']] for c in chapters], [['c', 'b', 'a', 'd']])
        (folder / 'd').unlink()
        with self.assertRaisesRegex(sheets.SheetError, 'demo/d is missing'):
            sheets.read_chapters(self.dir, 'demo')


class DiagramTypes(unittest.TestCase):
    def test_older_commit_has_no_types(self):
        self.assertIsNone(diagram_types.read(tempfile.gettempdir()))

    def test_every_type_and_its_contract(self):
        models = diagram_types.read(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
        types = {t['id']: t for m in models for t in diagram_types.types_of(m)}
        self.assertEqual(len(types), sum(len(diagram_types.types_of(m)) for m in models))
        for model in models:
            anchors = [t['anchor'] for t in diagram_types.types_of(model)]
            self.assertEqual(len(set(anchors)), len(anchors), model['id'])
        column = types['keyed-measures/bar/grouped-column']
        self.assertTrue(diagram_types.is_drawn(column) and diagram_types.from_document(column))
        settings = {n: (diagram_types.values(s), diagram_types.standard(s)) for n, s in diagram_types.presentation(column['specimen'])}
        self.assertEqual(settings['legend'], ('true or false', 'true'))
        for kind in types.values():
            for name, schema in diagram_types.options(kind['specimen']) + diagram_types.presentation(kind['specimen']) if kind['specimen'] else []:
                self.assertTrue(diagram_types.values(schema), f'{kind["id"]}: {name} has no schema')


class Checks(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp()
        self.site = os.path.join(self.dir, 'site')
        route = 'M/documentation/m/'
        meta = ('<meta name="swift-diagram-docs:version" content="1.0.0"><meta name="swift-diagram-docs:commit" '
                f'content="{"a" * 40}">')
        self.drawing = {'id': 'one', 'svg': 'gallery/one.svg', 'pdf': 'gallery/one.pdf', 'width': 20, 'height': 10,
                        'pdfPages': 1, 'pdfWidth': 20, 'pdfHeight': 10, 'pdfInk': .1}
        chart = {**self.drawing, 'id': 'chart', 'svg': 'gallery/chart.svg', 'selector': 'm/bar/grouped-column',
                 'specification': 'gallery/chart.json'}
        self.files = {
            'index.html': f'{meta}<a href="#x">x</a><p id="x">from: &quot;1.0.0&quot;)</p>'
                          f'<a href="{route}">M</a><a href="gallery/#g">g</a><img src="pic.svg" alt="" width="1" height="1">',
            'gallery/index.html': f'{meta}<p id="g"><a href="../#x">x</a>',
            '404.html': '<a href="/P/">home</a>', 'pic.svg': '<svg/>',
            'gallery/one.svg': '<svg xmlns="http://www.w3.org/2000/svg"/>', 'gallery/one.pdf': '%PDF-1.4',
            'gallery/chart.svg': bar_chart(False), 'gallery/chart.json': json.dumps(ROWS),
            'examples/data.json': json.dumps(ROWS), 'examples/context.json': json.dumps(CONTEXT),
            'gallery/manifest.json': json.dumps({'drawings': [self.drawing, chart]}),
            'engines/manifest.json': json.dumps({'engines': [{
                'id': 'e', 'overview': 'engines/e/overview.jpg', 'width': 4, 'height': 3,
                'examples': [{'title': 'One', 'file': 'one', 'thumbnail': 'engines/e/examples/001.webp'}]}]}),
            'engines/e/index.html': f'<a href="https://github.com/o/r/blob/{"a" * 40}/one"><img src="../../engines/e/examples/001.webp" '
                                    'alt="One" width="1" height="1"></a>',
            'engines/e/examples/001.webp': 'RIFF0000WEBP',
            'engines/e/overview.jpg': b'\xff\xd8\xff\xc0\x00\x11\x08\x00\x03\x00\x04\x03',
            'M/index.html': '<script>var baseUrl = "/P/M/"</script><template id="custom-header">Documentation for 1.0.0</template>'
                            '<script src="/P/M/js/a.js"></script>',
            'M/js/a.js': '', 'M/theme-settings.json': '{}', 'M/index/index.json': '{}',
            f'{route}index.html': '<script>var baseUrl = "/P/M/"</script>Documentation for 1.0.0',
            'M/data/documentation/m.json': json.dumps({'references': {
                'doc://m/a': {'url': '/documentation/m/a'}, 'img': {'variants': [{'url': '/images/m/i.png'}]}}}),
            'M/data/documentation/m/a.json': '{}', 'M/images/m/i.png': '',
        }
        for name, text in self.files.items():
            self.put(name, text)
        self.info = {'mode': 'release', 'tag': '1.0.0', 'version': '1.0.0', 'commit': 'a' * 40, 'pathPrefix': '/P/',
                     'pages': ['index.html', 'gallery/index.html'], 'modules': {'M': route}, 'articles': {}, 'repository': 'o/r'}
        self.write_info()

    def tearDown(self):
        shutil.rmtree(self.dir)

    def put(self, name, text):
        path = os.path.join(self.site, name)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, 'wb') as f:
            f.write(text if isinstance(text, bytes) else text.encode())

    def write_info(self):
        self.put('build-info.json', json.dumps(self.info))

    def run_check(self, *extra):
        with contextlib.redirect_stdout(io.StringIO()) as output:
            status = check.main([self.site, *extra])
        self.output = output.getvalue()
        return status

    def assertFails(self, text, *extra):
        self.assertEqual(self.run_check(*extra), 1)
        self.assertIn(text, self.output)

    def test_clean_site_passes(self):
        self.assertEqual(self.run_check('--expect-version', '1.0.0', '--expect-modules', 'M'), 0, self.output)

    def test_missing_asset_fails(self):
        os.remove(os.path.join(self.site, 'pic.svg'))
        self.assertFails('pic.svg does not resolve')

    def test_missing_anchor_on_another_page_fails(self):
        self.put('gallery/index.html', self.files['gallery/index.html'].replace('id="g"', ''))
        self.assertFails('no element with id "g"')

    def test_link_escaping_prefix_fails(self):
        self.put('404.html', '<a href="/other/">x</a>')
        self.assertFails('escapes the prefix')

    def test_broken_docc_reference_fails(self):
        os.remove(os.path.join(self.site, 'M/images/m/i.png'))
        self.assertFails('does not resolve in M')

    def test_wrong_version_fails(self):
        self.assertFails('expected 1.0.1', '--expect-version', '1.0.1')
        self.info['tag'] = '1.0.1'
        self.write_info()
        self.assertFails('does not match version')

    def test_preview_without_banner_or_revision_fails(self):
        self.info['mode'] = 'preview'
        self.write_info()
        self.assertFails('lacks its preview banner')
        self.assertIn('the package line does not say revision', self.output)

    def test_missing_module_fails(self):
        self.assertFails('differ from the expected', '--expect-modules', 'M,N')

    def test_missing_download_and_unlisted_drawing_fail(self):
        os.remove(os.path.join(self.site, 'gallery/one.pdf'))
        self.put('gallery/two.svg', '<svg/>')
        self.assertFails('one.pdf is missing')
        self.assertIn('two.svg is not in the manifest', self.output)

    def test_bad_pdf_fails(self):
        for change, message in (({'pdfPages': 2}, '2 pages'), ({'pdfInk': 0}, 'blank'), ({'pdfWidth': 40}, 'width is 20')):
            self.put('gallery/manifest.json', json.dumps({'drawings': [{**self.drawing, **change}]}))
            self.assertFails(message)

    def test_engine_page_without_an_example_or_overview_fails(self):
        self.put('engines/e/index.html', '')
        self.assertFails('shows 0 of 1 examples')
        self.put('engines/e/overview.jpg', 'x')
        self.assertFails('the overview image is None')

    def test_link_to_a_source_the_commit_lacks_fails(self):
        source = os.path.join(self.dir, 'source')
        os.makedirs(source)
        self.assertFails('no such path in the documented commit', '--external', '--source', source)
        open(os.path.join(source, 'one'), 'w').close()
        self.assertEqual(self.run_check('--external', '--source', source), 0, self.output)
        # In a release the tooling is the documented commit, so its folders are linked too.
        os.remove(os.path.join(source, 'one'))
        os.mkdir(os.path.join(source, 'one'))
        self.assertEqual(self.run_check('--external', '--source', source), 0, self.output)

    def test_chart_that_drifts_from_the_data_fails(self):
        self.put('examples/data.json', json.dumps([{**ROWS[0], 'value': 41}, *ROWS[1:]]))
        self.assertFails('[data]')



class SymbolGraphTests(unittest.TestCase):
    def test_the_program_is_extracted_under_one_name(self):
        manifest = (Path(HERE) / '../../Package.swift').read_text()
        self.assertEqual(manifest.count('targets: ["DiagramEngineCLI"]'), 2)
        single = graphs.single_name(manifest)
        self.assertEqual(single.count('targets: ["DiagramEngineCLI"]'), 1)
        self.assertIn('.executable(name: "dgc"', single)
        # A release before dgc has the old name only.
        older = manifest.replace('.executable(name: "dgc", targets: ["DiagramEngineCLI"]),', '')
        self.assertEqual(graphs.single_name(older), older)


if __name__ == '__main__':
    unittest.main(verbosity=2)
