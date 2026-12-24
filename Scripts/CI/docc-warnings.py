#!/usr/bin/env python3
"""Fails for a DocC warning that this package can correct.

  Scripts/CI/docc-warnings.py DIAGNOSTICS.json

A module's documentation also holds the declarations it re-exports, with the
comments of their package. A warning in a dependency's checkout is printed and
doesn't fail; every other one does, also one without a source.
"""
import json
import sys


def is_dependency(diagnostic):
    return '/.build/checkouts/' in (diagnostic.get('source') or '')


def main(path):
    with open(path, encoding='utf-8') as f:
        found = [d for d in json.load(f)['diagnostics'] if d['severity'] in ('error', 'warning')]
    own = [d for d in found if not is_dependency(d)]
    for diagnostic in found:
        line = diagnostic.get('range', {}).get('start', {}).get('line', '')
        kind = 'dependency' if is_dependency(diagnostic) else 'error'
        print(f"{kind}: {diagnostic.get('source') or 'no source'}:{line}: {diagnostic['summary']}", file=sys.stderr)
    return 1 if own else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1]))
