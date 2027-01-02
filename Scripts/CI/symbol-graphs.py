#!/usr/bin/env python3
"""Extract the public symbol graphs of a checkout and print their directory.

Usage: Scripts/CI/symbol-graphs.py [checkout]

`swift package dump-symbol-graph` fails for a package that offers one program under two
names ("Multiple commands produce ...symbolgraphs"): it writes a graph for each product,
both to the same place. The second name, `diagram-engine`, is left out of the manifest
during the extraction. Manifest and Package.resolved are put back afterwards.
"""
from pathlib import Path
import re
import subprocess
import sys

SECOND_NAME = re.compile(r'^ *\.executable\(name: "diagram-engine", targets: \["DiagramEngineCLI"\]\),\n', re.MULTILINE)


def single_name(manifest):
    """The manifest without the second name, if it has the first one."""
    return SECOND_NAME.sub('', manifest) if '.executable(name: "dgc"' in manifest else manifest


def main(source):
    files = {path: path.read_bytes() for path in (source / 'Package.swift', source / 'Package.resolved') if path.exists()}
    manifest = source / 'Package.swift'
    manifest.write_text(single_name(manifest.read_text()))
    try:
        # Extension blocks: DiagramEngines and DiagramProjection extend types of other modules.
        result = subprocess.run(['swift', 'package', 'dump-symbol-graph', '--minimum-access-level', 'public',
                                 '--emit-extension-block-symbols'], cwd=source, text=True,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    finally:
        for path, data in files.items():
            path.write_bytes(data)
    directories = re.findall(r'^Files written to (.+)$', result.stdout, re.MULTILINE)
    if result.returncode or not directories or not Path(directories[-1]).is_dir():
        sys.exit(result.stdout + '\nerror: no symbol graphs')
    print(directories[-1])


if __name__ == '__main__':
    main(Path(sys.argv[1] if len(sys.argv) > 1 else '.').resolve())
