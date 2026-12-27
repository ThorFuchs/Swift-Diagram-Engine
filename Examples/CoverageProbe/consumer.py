#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""An example consumer of the profile coverage. It knows only the JSON format, and nothing of this package.

    python3 Examples/CoverageProbe/consumer.py schema/examples/profile-coverage-1.json --platform macOS --format svg

For each type it prints which engine is proven for that output, or why none is.
"""
import argparse
import collections
import json

parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
parser.add_argument("file")
parser.add_argument("--platform", required=True)
parser.add_argument("--format", required=True)
arguments = parser.parse_args()

with open(arguments.file, encoding="utf-8") as handle:
    coverage = json.load(handle)
if coverage["version"] != 1:
    raise SystemExit(f"version {coverage['version']} is unknown")

rows = collections.defaultdict(list)
for row in coverage["rows"]:
    if row["platform"] == arguments.platform and row["format"] == arguments.format and row["fixture"] == "example":
        rows[row["type"]].append(row)

for profile in coverage["profiles"]:
    found = rows[profile["type"]]
    proven = [row["requestedEngine"] for row in found if row["result"] == "proven"]
    if proven:
        print(f"{profile['type']}: {', '.join(proven)}")
    elif not found:
        print(f"{profile['type']}: no route")
    else:
        print(f"{profile['type']}: none; " + "; ".join(f"{r['requestedEngine']} {r['result']}" + (f" ({r['code']})" if r["code"] else "") for r in found))
