"""The diagram types of the documentation site: what each needs and who draws it.

Everything comes from the resources of DiagramCatalog in the documented commit
and from the names and contracts of Swift-Diagram-Catalog, the same files the package
reads, so a page can't say more than the API does.
"""
import json
import os

import contracts

RESOURCES = 'Sources/DiagramCatalog/Resources'
ROUTES = {'recipe': 'from a document', 'native': 'from its own typed input', 'example': 'from hand-written source',
          'unreleased': 'in a package without a release'}


def read(source):
    """The models with their families and types, or None for a commit whose
    catalogue doesn't say yet who draws a type."""
    def load(name):
        with open(os.path.join(source, RESOURCES, name), encoding='utf-8') as f:
            return json.load(f)
    if not os.path.isfile(os.path.join(source, RESOURCES, 'realizations.json')):
        return None
    names = {e['id']: e['name'] for e in load('engines.json')['engines']}
    specimens = {s['selector']: s for s in contracts.join(load('specimens.json')['specimens'], source)}
    realized = load('realizations.json')
    engines, examples = {}, {}
    for entry in realized['realizations']:
        engines.setdefault(entry['type'], []).append({**entry, 'name': names[entry['engine']]})
    for entry in realized['examples']:
        if entry.get('type'):
            examples.setdefault(entry['type'], []).append(entry['path'])
    models = []
    for model in contracts.name(load('taxonomy.json')['models'], source):
        if model['classification'] != 'semantic-model':
            continue
        families = []
        for family in model['families']:
            types = []
            for profile in family['profiles']:
                key = f'{model["id"]}/{family["id"]}/{profile["id"]}'
                types.append({'id': key, 'anchor': f'{family["id"]}--{profile["id"]}', 'name': profile['name'],
                              'purpose': profile['purpose'], 'specimen': specimens.get(key),
                              'engines': engines.get(key, []), 'examples': examples.get(key, [])})
            families.append({'id': family['id'], 'name': family['name'], 'purpose': family['purpose'], 'types': types})
        models.append({'id': model['id'], 'name': model['name'], 'purpose': model['purpose'], 'families': families})
    return models


def types_of(model):
    return [t for f in model['families'] for t in f['types']]


def is_drawn(kind):
    """Whether a released engine draws the type in any way."""
    return any(e['route'] != 'unreleased' for e in kind['engines'])


def from_document(kind):
    return any(e['route'] == 'recipe' for e in kind['engines'])


def parameters(specimen, names):
    """The schema of each parameter by its name in a document; `names` maps
    those to the contract's own."""
    schema = specimen['parameters']['schema']
    known = {}
    for part in [schema, *schema.get('anyOf', [])]:
        known.update(part.get('properties', {}))
    return [(name, known.get(parameter, {})) for name, parameter in names]


def options(specimen):
    return parameters(specimen, [(n, n) for n in sorted(specimen['parameters']['options'])])


def presentation(specimen):
    return parameters(specimen, sorted(specimen['parameters']['presentation'].items()))


def values(schema):
    """What a parameter accepts, in a few words."""
    if 'enum' in schema:
        return ', '.join(str(v) for v in schema['enum'])
    kind = {'integer': 'whole number', 'number': 'number', 'boolean': 'true or false', 'array': 'list',
            'object': 'object', 'string': 'text'}.get(schema.get('type'), '')
    low, high = schema.get('minimum'), schema.get('maximum')
    if low is not None and high is not None:
        return f'{kind}, {low} to {high}'
    return kind


def standard(schema):
    return json.dumps(schema['default'], ensure_ascii=False) if 'default' in schema else ''
