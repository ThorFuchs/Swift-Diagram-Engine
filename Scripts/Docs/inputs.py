#!/usr/bin/env python3
"""Runs every example of the documentation site against one source checkout.

    python3 Scripts/Docs/inputs.py --out DIR [--source DIR] [--scratch-path DIR]

DIR must not exist or be empty. The renderers need macOS. The result is what
Scripts/Docs/site.py shows, and nothing on the site is drawn in any other way:

    inputs.json     the documented commit, the platform and the toolchain
    examples/       the files a reader downloads to repeat an example
    quickstart/     what the two programs of Examples/QuickStart wrote and printed
    gallery/        the drawings of Docs/Site/gallery.json, with manifest.json
    dataset/        one dataset on every engine, view and theme: drawings from
                    Examples/DatasetClient, specifications from the command line
    commands/       each command of Docs/Site/site.json, run beside the examples,
                    with its status, messages and files (commands.json)
    overviews/      one image per engine with every example of the gallery app,
                    drawn by Apps/DiagramGallery (macOS 27)
    pdf-checks.json every PDF opened with PDFKit: pages, size, ink, text

The client packages come from this checkout and are built against --source, by
default this checkout. They share one build directory, --scratch-path, which
another client package of the same source may use afterwards.
"""
import argparse
import json
import os
import platform
import shlex
import shutil
import subprocess
import sys
import tempfile

TOOLING = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
CLIENTS = ['Examples/QuickStart', 'Examples/SiteGallery', 'Examples/DatasetClient']
BUILT_FROM = ['Package.swift', 'Sources', 'Examples', 'Apps', 'Docs/Site', 'Docs/Identity']


class InputError(Exception):
    pass


def read_json(path):
    with open(path, encoding='utf-8') as f:
        return json.load(f)


def write(path, text):
    with open(path, 'w', encoding='utf-8') as f:
        f.write(text)


def run(command, cwd=None, status=0):
    result = subprocess.run(command, cwd=cwd, capture_output=True, text=True, encoding='utf-8')
    if status is not None and result.returncode != status:
        # A compiler prints its whole command line after an error, so the end alone may not show it.
        errors = [line for line in (result.stdout + result.stderr).splitlines() if ': error: ' in line]
        raise InputError(f'{" ".join(command)}\nexit status {result.returncode}, expected {status}\n'
                         f'{"".join(line[:500] + chr(10) for line in dict.fromkeys(errors[:40]))}'
                         f'{result.stdout[-6000:]}{result.stderr[-6000:]}')
    return result


class Inputs:
    def __init__(self, source, out, scratch=None):
        self.source = os.path.abspath(source)
        self.out = os.path.abspath(out)
        if os.path.exists(self.out) and os.listdir(self.out):
            raise InputError(f'{self.out} is not empty')
        self.config = read_json(os.path.join(TOOLING, 'Docs/Site/site.json'))
        self.gallery = read_json(os.path.join(TOOLING, self.config['gallery']))
        self.work = tempfile.mkdtemp(prefix='site-clients-', dir=os.environ.get('RUNNER_TEMP'))
        self.scratch = os.path.abspath(scratch or os.path.join(self.work, 'build'))

    def folder(self, name):
        path = os.path.join(self.out, name)
        os.makedirs(path, exist_ok=True)
        return path

    def pin(self, package):
        """Every package builds with the dependency versions of the source checkout."""
        shutil.copyfile(os.path.join(self.source, 'Package.resolved'), os.path.join(package, 'Package.resolved'))

    def build(self):
        print('== The command line and the client packages', flush=True)
        build = ['swift', 'build', '--package-path', self.source, '--product', 'diagram-engine']
        run(build)
        self.cli = os.path.join(run(build + ['--show-bin-path']).stdout.strip(), 'diagram-engine')
        for client in CLIENTS:
            package = os.path.join(self.work, os.path.basename(client))
            shutil.copytree(os.path.join(TOOLING, client), package,
                            ignore=shutil.ignore_patterns('.build', 'Package.resolved', '*.pdf', '*.svg'))
            manifest = os.path.join(package, 'Package.swift')
            with open(manifest, encoding='utf-8') as f:
                text = f.read()
            if text.count('path: "../.."') != 1:
                raise InputError(f'{client} must depend on the package by path: "../.."')
            write(manifest, text.replace('path: "../.."', f'path: {json.dumps(self.source)}'))
            self.pin(package)
            build = ['swift', 'build', '--package-path', package, '--scratch-path', self.scratch]
            run(build)
            self.bin = run(build + ['--show-bin-path']).stdout.strip()
            print(f'   {client}', flush=True)

    def examples(self):
        folder, dataset = self.folder('examples'), self.config['dataset']
        for name in dataset['files']:
            shutil.copy2(os.path.join(self.source, dataset['directory'], name), folder)
        shutil.copy2(os.path.join(TOOLING, dataset['parameters']), folder)
        for entry in self.gallery['drawings']:
            root = TOOLING if entry.get('from') == 'tooling' else self.source
            if 'command' in entry:
                shutil.copy2(os.path.join(root, entry['file']), os.path.join(folder, entry['command']))

    def quickstart(self):
        print('== Quick start', flush=True)
        folder = self.folder('quickstart')
        for name in ('data.json', 'context.json'):
            shutil.copy2(os.path.join(self.out, 'examples', name), folder)
        for program in self.config['quickStart']['programs']:
            write(os.path.join(folder, f'{program}.txt'), run([os.path.join(self.bin, program)], cwd=folder).stdout)

    def drawings(self):
        print('== Gallery', flush=True)
        print(run([os.path.join(self.bin, 'SiteGallery'), 'draw',
                   '--selection', os.path.join(TOOLING, self.config['gallery']),
                   '--source', self.source, '--tooling', TOOLING, '--out', self.folder('gallery')]).stdout, end='')

    def overviews(self):
        print('== Overview images', flush=True)
        app = os.path.join(self.source, 'Apps/DiagramGallery')
        self.pin(app)
        print(run(['swift', 'run', '--package-path', app,
                   '--scratch-path', os.path.join(self.work, 'gallery'), 'diagram-gallery-overview',
                   '--out', self.folder('overviews')]).stdout, end='')

    def dataset(self):
        print('== One dataset, every engine, view and theme', flush=True)
        folder, examples = self.folder('dataset'), os.path.join(self.out, 'examples')
        client = [os.path.join(self.bin, 'DatasetClient')]
        options = ['context.json', '--additive', 'yes', '--parameters', 'parameters.json']
        write(os.path.join(folder, 'client.txt'),
              run(client + ['data.json', *options, '--output', folder], cwd=examples).stdout)
        write(os.path.join(folder, 'client-duplicate.txt'),
              run(client + ['duplicate.json', *options], cwd=examples, status=1).stdout)
        spec = self.config['dataset']
        for view in spec['views']:
            for engine in spec['engines']:
                for theme in self.gallery['themes']:
                    name = f'{view["specimen"]}.{engine["id"]}.{theme}'
                    run([self.cli, 'project', view['selector'], '--engine', engine['id'], '--data', 'data.json',
                         '--context', 'context.json', '--parameters', 'parameters.json', '--additive', 'yes',
                         '--theme', theme, '--source-only', '--output', os.path.join(folder, f'{name}.json')],
                        cwd=examples)

    def commands(self):
        print('== Commands', flush=True)
        folder, results = self.folder('commands'), []
        shutil.copytree(os.path.join(self.out, 'examples'), folder, dirs_exist_ok=True)
        for command in self.config['commands']:
            words = shlex.split(command['run'])
            if words[0] != 'diagram-engine':
                raise InputError(f'{command["id"]}: not a diagram-engine command')
            result = run([self.cli, *words[1:]], cwd=folder, status=command.get('status', 0))
            for name in command.get('writes', []):
                if not os.path.exists(os.path.join(folder, name)):
                    raise InputError(f'{command["id"]} did not write {name}')
            for name in command.get('leaves', []):
                if os.path.exists(os.path.join(folder, name)):
                    raise InputError(f'{command["id"]} failed but wrote {name}')
            results.append({'id': command['id'], 'run': command['run'], 'status': result.returncode,
                            'stdout': result.stdout, 'stderr': result.stderr, 'writes': command.get('writes', [])})
            print(f'   {command["id"]}: exit status {result.returncode}', flush=True)
        write(os.path.join(folder, 'commands.json'), json.dumps(results, indent=2, ensure_ascii=False) + '\n')

    def verify(self):
        print(run([os.path.join(self.bin, 'SiteGallery'), 'verify', self.out]).stdout, end='')

    def info(self):
        commit = run(['git', '-C', self.source, 'rev-parse', 'HEAD']).stdout.strip()
        # Only what the build reads: two documents under Docs/ differ in case alone, so
        # a Mac checkout always reports one of them as changed.
        changed = run(['git', '-C', self.source, 'status', '--porcelain', '--untracked-files=no', '--',
                       *BUILT_FROM]).stdout.splitlines()
        if changed:
            print('changed in the source: ' + ', '.join(line[3:] for line in changed), flush=True)
        resolved = os.path.join(self.source, 'Package.resolved')
        write(os.path.join(self.out, 'inputs.json'), json.dumps({
            'commit': commit, 'modified': bool(changed),
            'platform': f'macOS {platform.mac_ver()[0]} {platform.machine()}',
            'swift': run(['swift', '--version']).stdout.splitlines()[0],
            'dependencies': {pin['identity']: pin['state'].get('version') or pin['state']['revision']
                             for pin in read_json(resolved)['pins']},
        }, indent=2) + '\n')

    def make(self):
        self.build()
        self.examples()
        self.quickstart()
        self.drawings()
        self.dataset()
        self.commands()
        self.overviews()
        self.verify()
        self.info()


def main(argv):
    parser = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    parser.add_argument('--out', required=True)
    parser.add_argument('--source', default=TOOLING)
    parser.add_argument('--scratch-path')
    args = parser.parse_args(argv)
    if platform.system() != 'Darwin':
        print('error: the renderers need macOS. On Linux, pass the docs-site-inputs artifact of a workflow run '
              'to site.sh --inputs (Docs/DOCS-SITE.md).', file=sys.stderr)
        return 1
    try:
        Inputs(args.source, args.out, args.scratch_path).make()
    except InputError as error:
        print(f'error: {error}', file=sys.stderr)
        return 1
    print(f'site inputs in {args.out}')
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
