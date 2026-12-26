#!/usr/bin/env python3
"""Share only the native part of the site build. Invoked from the CI workspace."""
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys

SOURCE = Path('source')
TOOLING = Path('tooling')
BUNDLE = Path('native')
# Exact git objects, including the Swift snippets compiled from the README.
SOURCE_INPUTS = ['Package.swift', 'Package.resolved', 'VERSION', 'README.md', 'Sources',
                 'Scripts/CI/doc-examples.py', 'Apps', 'Tests', 'Examples', 'Docs/Site/examples']
TOOL_INPUTS = ['Scripts/Docs/inputs.py', 'Scripts/Docs/native.py', 'Examples',
               'Docs/Site/site.json', 'Docs/Site/gallery.json', 'Docs/Site/examples']
MODULES = ['Diagrams', 'DiagramRuntime', 'DiagramEngines', 'DiagramCatalog',
           'DiagramPreparation', 'DiagramProjection', 'DiagramViews']


def pins(path):
    return {p['identity']: p['state']['revision'] for p in json.loads(path.read_text())['pins']}


def key(source, tooling, resolved):
    # The Linux probe resolves the same package graph. Exclude machine-local
    # paths, the manifest's originHash, templates, CSS and other page assets.
    digest = hashlib.sha256()
    for repo, paths in ((source, SOURCE_INPUTS), (tooling, TOOL_INPUTS)):
        digest.update(subprocess.check_output(['git', 'ls-tree', '-r', '-z', 'HEAD', '--', *paths], cwd=repo))
    digest.update(json.dumps(pins(resolved), sort_keys=True).encode())
    return 'diagram-native-v1-xcode27.2-' + digest.hexdigest()


def export_graphs():
    # Keep only public product graphs. Relocate them on Linux for DocC's
    # --checkout-path so declaration links use the documented checkout.
    output = subprocess.check_output(['swift', 'package', 'dump-symbol-graph',
                                      '--minimum-access-level', 'public',
                                      '--emit-extension-block-symbols'], cwd=SOURCE, text=True)
    graphs = Path(next(line.removeprefix('Files written to ') for line in output.splitlines()
                       if line.startswith('Files written to ')))
    dest = BUNDLE / 'graphs'
    dest.mkdir()
    for name in MODULES:
        for path in [graphs / f'{name}.symbols.json', *graphs.glob(f'{name}@*.symbols.json')]:
            shutil.copyfile(path, dest / path.name)
    (BUNDLE / 'checkout-uri').write_text(SOURCE.resolve().as_uri())
    shutil.copyfile(SOURCE / 'Package.resolved', BUNDLE / 'Package.resolved')


def prepare(source, bundle, expected, mode, sha):
    info = json.loads((bundle / 'inputs/inputs.json').read_text())
    if (bundle / 'key').read_text().strip() != expected or info['modified']:
        raise ValueError('native inputs do not match the requested build')
    if mode == 'release' and info['commit'] != sha:
        raise ValueError('native inputs are from another release commit')
    if key(source, TOOLING, bundle / 'Package.resolved') != expected:
        raise ValueError('the native and Linux builds resolved different inputs')
    shutil.copyfile(bundle / 'Package.resolved', source / 'Package.resolved')
    old = (bundle / 'checkout-uri').read_text() + '/'
    new = source.resolve().as_uri() + '/'
    dest = source / '.docc-graphs'
    dest.mkdir()
    for path in (bundle / 'graphs').glob('*.symbols.json'):
        graph = json.loads(path.read_text())
        for symbol in graph['symbols']:
            location = symbol.get('location')
            if location and location['uri'].startswith(old):
                location['uri'] = new + location['uri'][len(old):]
        (dest / path.name).write_text(json.dumps(graph, ensure_ascii=False))


if __name__ == '__main__':
    if sys.argv[1] == 'key':
        print(key(SOURCE, TOOLING, TOOLING / 'Examples/SiteGallery/Package.resolved'))
    elif sys.argv[1] == 'export':
        export_graphs()
    elif sys.argv[1] == 'prepare':
        prepare(SOURCE, BUNDLE, *sys.argv[2:])
    else:
        sys.exit('usage: native.py key | export | prepare KEY MODE SHA')
