#!/usr/bin/env python3
"""Checks the resolved package graph for one provider of `DesignTokens`.

  swift package show-dependencies --format json | python3 Scripts/CI/check-package-graph.py

Every package must resolve to one version, Swift-Style-Engine must be the token
provider, and Swift-DesignTokens must not come in through any engine. Prints
the packages and exits with 1 when a check fails.
"""
import json
import sys


def packages(root):
    """{identity: {versions}} and {identity: {identities that depend on it}} below the root package."""
    versions, users = {}, {}
    stack = [root]
    while stack:
        node = stack.pop()
        for child in node['dependencies']:
            versions.setdefault(child['identity'], set()).add(child['version'])
            users.setdefault(child['identity'], set()).add(node['name'])
            stack.append(child)
    return versions, users


def problems(versions, users):
    found = [f'{name} resolves to {sorted(v)}' for name, v in sorted(versions.items()) if len(v) > 1]
    if 'swift-designtokens' in versions:
        found.append(f'Swift-DesignTokens is in the graph through {sorted(users["swift-designtokens"])}')
    for name in ('swift-style-engine', 'swift-diagramkit'):
        if name not in versions:
            found.append(f'{name} is missing')
    return found


def main():
    versions, users = packages(json.load(sys.stdin))
    for name, found in sorted(versions.items()):
        print(f'{name} {", ".join(sorted(found))}  <- {", ".join(sorted(users[name]))}')
    print(f'{len(versions)} packages')
    failures = problems(versions, users)
    for failure in failures:
        print(f'error: {failure}', file=sys.stderr)
    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main())
