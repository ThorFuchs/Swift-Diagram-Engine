#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Check the profile coverage tool, its schema and its example. The full export needs a checkout of the catalogue:
.github/workflows/profile-coverage.yml makes and checks it."""
import sys
import unittest

import jsonschema

import profile_coverage as tool
import test_profile_coverage

jsonschema.Draft202012Validator.check_schema(tool.read(tool.SCHEMA))
found = tool.problems(tool.read(tool.ROOT / "schema/examples/profile-coverage-1.json"))
placed = {f"{m['id']}/{f['id']}/{p['id']}" for m in tool.read(tool.ROOT / "Sources/DiagramCatalog/Resources/taxonomy.json")["models"]
          for f in m["families"] for p in f["profiles"]}
found += [f"fixture {f['id']}: {f['type']} is not in the taxonomy" for f in tool.read(tool.FIXTURES)["fixtures"] if f["type"] not in placed]
for problem in found:
    print(problem, file=sys.stderr)
result = unittest.TextTestRunner().run(unittest.defaultTestLoader.loadTestsFromModule(test_profile_coverage))
print("ok" if not found and result.wasSuccessful() else "failed")
sys.exit(0 if not found and result.wasSuccessful() else 1)
