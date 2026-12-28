#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Write the icon names that Swift-Composition-Graphics draws.

The projector reports any other name, because the renderer shows a neutral sign for it.
Run this after moving to a version of Swift-Composition-Graphics with other icons:

    swift package resolve
    python3 tools/build_icon_names.py [--check] [path to Swift-Composition-Graphics]
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TARGET = ROOT / "Sources/DiagramProjection/Resources/composition-icons.json"
SOURCE = "Sources/CompositionLayout/GeneratedIcons.swift"


def block(text: str, name: str) -> str:
    """The lines of one literal, from its declaration to the closing bracket."""
    found = re.search(rf"static let {name}: [^\n]*= \[\n(.*?)\n    \]", text, re.S)
    if not found:
        raise SystemExit(f"{SOURCE} has no literal named {name}")
    return found.group(1)


def main() -> int:
    arguments = [a for a in sys.argv[1:] if a != "--check"]
    package = Path(arguments[0]) if arguments else ROOT / ".build/checkouts/Swift-Composition-Graphics"
    text = (package / SOURCE).read_text(encoding="utf-8")
    names = set(re.findall(r'^        "([^"]+)":', block(text, "names"), re.M))
    names |= set(re.findall(r'^        "([^"]+)":', block(text, "shapes"), re.M))
    prefixes = set(re.findall(r'^        \("([^"]+)",', block(text, "prefixes"), re.M))
    if not names or not prefixes:
        raise SystemExit(f"{SOURCE} lists no names or no prefixes")
    result = json.dumps({"names": sorted(names), "prefixes": sorted(prefixes)}, indent=2) + "\n"
    if "--check" in sys.argv:
        if not TARGET.exists() or TARGET.read_text(encoding="utf-8") != result:
            print(f"{TARGET.relative_to(ROOT)} is out of date; run tools/build_icon_names.py")
            return 1
    else:
        TARGET.write_text(result, encoding="utf-8")
    print(f"{len(names)} names, {len(prefixes)} prefixes")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
