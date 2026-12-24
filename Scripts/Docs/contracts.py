"""The contracts of the diagram types, from Swift-Diagram-Catalog.

A documented commit doesn't hold them: its Package.swift says from which
version on it takes them. A checkout that SwiftPM resolved is used as it is;
without one, that version is cloned once into `.build/contracts`.
"""
import json
import os
import re
import subprocess

URL = 'https://github.com/ThorFuchs/Swift-Diagram-Catalog.git'
FOLDER = 'Sources/DiagramProfiles/Catalog/contracts'


def checkout(source):
    """The folder of the contracts for the package in `source`, or None for a
    commit that still has them in its own specimens."""
    with open(os.path.join(source, 'Package.swift'), encoding='utf-8') as f:
        required = re.search(re.escape(URL) + r'", from: "([0-9.]+)"', f.read())
    if not required:
        return None
    resolved = os.path.join(source, '.build/checkouts/Swift-Diagram-Catalog', FOLDER)
    if os.path.isdir(resolved):
        return resolved
    clone = os.path.join(source, '.build/contracts', required[1])
    if not os.path.isdir(os.path.join(clone, FOLDER)):
        subprocess.run(['git', 'clone', '-q', '--depth', '1', '--branch', required[1], URL, clone], check=True)
    return os.path.join(clone, FOLDER)


def join(specimens, source):
    """Adds the contract to each specimen, in the shape of `Specimen` in Swift."""
    folder = checkout(source)
    if folder is None:
        return specimens
    joined = []
    for specimen in specimens:
        with open(os.path.join(folder, specimen['selector'] + '.json'), encoding='utf-8') as f:
            contract = json.load(f)
        given = {
            'input': {k: contract[k] for k in ('dataSchema', 'contextSchema', 'constraints', 'derivationBoundary', 'roles') if k in contract},
            'parameters': {'schema': contract['parameterSchema'], 'options': contract['options'], 'presentation': contract['presentation']},
            'example': contract['example'],
        }
        joined.append({**specimen, 'status': contract['status'], 'semantics': contract['semantics'],
                       **{name: {**specimen.get(name, {}), **part} for name, part in given.items()}})
    return joined
