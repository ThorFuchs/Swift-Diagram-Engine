#!/usr/bin/env python3
"""Compiles every Swift example of the README and the DocC articles.

Collects each ```swift block of README.md and of the DocC catalogs in
Sources/<Module>/<Module>.docc and builds them all in an outside package that
depends on this checkout by path. An outside package sees only public
declarations, so a green build means every example compiles against the public
API as written. Fragments in documentation comments are not collected.

Each block becomes one file. Its `import` lines stay at the top; the rest
becomes the body of an async throwing @MainActor function. A block imports
everything it uses, except Foundation.

A block that imports SwiftUI or DiagramViews, or that follows the line
`<!-- doc-examples: apple -->`, is compiled on Apple platforms only.
`<!-- doc-examples: skip -->` keeps a block out. Neither GitHub nor DocC shows
these lines.

Adapted from Scripts/CI/doc-examples.py of Swift Math Engine (Apache-2.0).

Usage:
  python3 Scripts/CI/doc-examples.py [--scratch-path DIR]   extract and build
  python3 Scripts/CI/doc-examples.py --list                 list, build nothing
"""
import argparse
import glob
import os
import re
import subprocess
import sys
import tempfile

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
PRODUCTS = ['Diagrams', 'DiagramCatalog', 'DiagramProjection', 'DiagramPreparation', 'DiagramEngines', 'DiagramRuntime', 'DiagramViews']
APPLE_ONLY = {'SwiftUI', 'DiagramViews'}
FENCE = re.compile(r'^(\s*)```(\S*)\s*$')
SKIP = '<!-- doc-examples: skip -->'
APPLE = '<!-- doc-examples: apple -->'


def blocks(text):
    """Yields (first line number, Apple only, code) for each ```swift block."""
    start, code, indent, previous, fenced, apple = None, [], '', '', False, False
    for number, line in enumerate(text.splitlines(), 1):
        match = FENCE.match(line)
        if fenced:
            if match and match.group(2) == '':
                if start is not None:
                    yield start, apple, '\n'.join(code)
                start, fenced = None, False
            elif start is not None:
                code.append(line[len(indent):] if line.startswith(indent) else line.lstrip())
        elif match:
            fenced = True
            if match.group(2) == 'swift' and previous != SKIP:
                start, code, indent, apple = number + 1, [], match.group(1), previous == APPLE
        if line.strip():
            previous = line.strip()
    if fenced:
        raise ValueError(f'line {start}: the code block is not closed')


def examples():
    """(location, Apple only, code) for every example."""
    pages = [os.path.join(ROOT, 'README.md')]
    pages += sorted(glob.glob(os.path.join(ROOT, 'Sources', '*', '*.docc', '**', '*.md'), recursive=True))
    return [(f'{os.path.relpath(page, ROOT)}:{line}', apple, code)
            for page in pages for line, apple, code in blocks(open(page, encoding='utf-8').read())]


def source_file(location, apple, code):
    imports, body = [], []
    for line in code.splitlines():
        if re.match(r'^(@\w+ )?import \w+', line) and not body:
            imports.append(line.strip())
        elif line.strip() or body:
            body.append(line)
    apple = apple or any(re.search(r'import (\w+)', line).group(1) in APPLE_ONLY for line in imports)
    text = [f'// {location}']
    if apple:
        text.append('#if canImport(SwiftUI)')
    text += ['import Foundation', *imports, '', '@MainActor private func example() async throws {',
             *('    ' + line if line else '' for line in body), '}']
    if apple:
        text.append('#endif')
    return '\n'.join(text) + '\n'


def main(argv):
    parser = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    parser.add_argument('--list', action='store_true')
    parser.add_argument('--scratch-path', help='a build directory to share with other client packages')
    args = parser.parse_args(argv)
    found = examples()
    if args.list:
        print('\n'.join(location for location, _, _ in found))
        print(f'{len(found)} examples')
        return 0
    if not found:
        print('error: no examples found', file=sys.stderr)
        return 1
    work = tempfile.mkdtemp(prefix='doc-examples-', dir=os.environ.get('RUNNER_TEMP'))
    sources = os.path.join(work, 'Sources', 'DocExamples')
    os.makedirs(sources)
    products = ', '.join(f'.product(name: "{name}", package: "Swift-Diagram-Engine")' for name in PRODUCTS)
    with open(os.path.join(work, 'Package.swift'), 'w', encoding='utf-8') as handle:
        handle.write(f'''// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "DocExamples",
    platforms: [.macOS(.v15), .iOS(.v18), .visionOS(.v2)],
    dependencies: [.package(name: "Swift-Diagram-Engine", path: "{ROOT}")],
    targets: [.target(name: "DocExamples", dependencies: [{products}])],
    swiftLanguageModes: [.v6]
)
''')
    for number, (location, apple, code) in enumerate(found, 1):
        with open(os.path.join(sources, f'Example{number:03}.swift'), 'w', encoding='utf-8') as handle:
            handle.write(source_file(location, apple, code))
    print(f'{len(found)} examples in {work}')
    command = ['swift', 'build', '--package-path', work]
    if args.scratch_path:
        command += ['--scratch-path', args.scratch_path]
    build = subprocess.run(command, capture_output=True, text=True)
    output = re.sub(r'\x1b\[[0-9;]*m', '', build.stdout + build.stderr)
    if build.returncode != 0:
        # Name the documentation page beside each error in a generated file.
        for line in dict.fromkeys(output.splitlines()):
            match = re.match(r'.*/Example(\d{3})\.swift:(\d+):\d+: error: (.*)', line)
            if match:
                print(f'{found[int(match.group(1)) - 1][0]}: error: {match.group(3)}')
        print(output[-6000:])
        print('error: documentation examples do not compile', file=sys.stderr)
        return 1
    print('Documentation examples: OK')
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
