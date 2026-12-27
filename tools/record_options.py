#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Record the members and listed values of every contract that the recipes of this package were written for.

    swift package resolve
    python3 tools/record_options.py .build/checkouts/Swift-Diagram-Catalog

The projector refuses what a newer catalogue adds until this record names it, because no recipe draws it yet
(Docs/Options.md). Record a new version only after `OptionCoverageTests` pass with it.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "Sources/DiagramProjection/Resources/known-options.json"


def members(schema, path: str, found: dict[str, list[str]]) -> None:
    """The same walk as `OptionIndex.members` in Swift."""
    if not isinstance(schema, dict):
        return
    if values := [value for value in schema.get("enum", []) if isinstance(value, str)]:
        found[path] = sorted(set(found.get(path, []) + values))
    for name, member in schema.get("properties", {}).items():
        found.setdefault(f"{path}/{name}", [])
        members(member, f"{path}/{name}", found)
    members(schema.get("items"), f"{path}/*", found)
    for item in schema.get("prefixItems", []):
        members(item, f"{path}/*", found)
    for key in ("oneOf", "anyOf", "allOf"):
        for branch in schema.get(key, []):
            members(branch, path, found)


def main() -> None:
    catalogue = Path(sys.argv[1])
    record = {}
    for file in sorted((catalogue / "Sources/DiagramProfiles/Catalog/contracts").rglob("*.json")):
        contract = json.loads(file.read_text(encoding="utf-8"))
        found: dict[str, list[str]] = {}
        for part in ("data", "context", "parameter"):
            members(contract.get(f"{part}Schema"), "parameters" if part == "parameter" else part, found)
        record["/".join(file.relative_to(catalogue / "Sources/DiagramProfiles/Catalog/contracts").with_suffix("").parts)] = found
    version = (catalogue / "VERSION").read_text(encoding="utf-8").strip()
    lines = [f"{json.dumps(key)}: {json.dumps(found, sort_keys=True, ensure_ascii=False, separators=(',', ':'))}" for key, found in record.items()]
    OUT.write_text(f'{{"catalogue": {json.dumps(version)}, "types": {{\n' + ",\n".join(lines) + "\n}}\n", encoding="utf-8")
    print(f"{len(record)} types of Swift-Diagram-Catalog {version}")


if __name__ == "__main__":
    main()
