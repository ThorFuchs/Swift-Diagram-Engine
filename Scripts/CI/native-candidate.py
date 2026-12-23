#!/usr/bin/env python3
"""Builds this package with the unreleased native packages, in a copy.

  Scripts/CI/native-candidate.py DESTINATION
  cd DESTINATION && swift test -Xswiftc -DNATIVE_GRAPHICS

Swift-Chart-Graphics and Swift-Graph-Graphics have no release, and Package.swift
takes released versions only. The copy gets a manifest with the revisions below;
the shipping manifest stays as it is. Delete this script once all three packages
have a release: then the lines it adds go into Package.swift with versions, and
the condition NATIVE_GRAPHICS goes away.
"""
import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
REVISIONS = {
    # The revision Swift-Chart-Graphics itself pins (ChartTheme.styleRevision).
    "Swift-Styles": "97ef93e4a77dd6d27c8fa0210e838748645e915f",
    "Swift-Chart-Graphics": "1bec56a73aa4189aa8a4f136f62339d039586a0a",
    "Swift-Graph-Graphics": "267b62eb186d60baf4b5cbf9657bf3b153d505d4",
}
# On Linux Swift-Chart-Graphics has no products that draw.
PRODUCTS = '''
var nativeProducts: [Target.Dependency] = [
    .product(name: "ChartGraphicsCore", package: "Swift-Chart-Graphics", condition: .when(platforms: [.macOS, .iOS, .linux])),
    .product(name: "ChartGraphicsStyles", package: "Swift-Chart-Graphics", condition: .when(platforms: [.macOS, .iOS, .linux])),
    .product(name: "GraphGraphicsCore", package: "Swift-Graph-Graphics", condition: .when(platforms: [.macOS, .iOS, .linux])),
    .product(name: "GraphGraphicsPDF", package: "Swift-Graph-Graphics", condition: .when(platforms: [.macOS, .iOS])),
]
#if os(macOS)
nativeProducts += [
    .product(name: "ChartGraphicsSwiftUI", package: "Swift-Chart-Graphics", condition: .when(platforms: [.macOS, .iOS])),
    .product(name: "ChartGraphicsExport", package: "Swift-Chart-Graphics", condition: .when(platforms: [.macOS, .iOS])),
]
#endif
'''


def replace(text: str, pattern: str, new: str) -> str:
    text, count = re.subn(pattern, lambda _: new, text, count=1, flags=re.S)
    if count != 1:
        sys.exit(f"Package.swift has changed: {pattern} not found")
    return text


def manifest(text: str) -> str:
    def package(name: str, extra: str = "") -> str:
        return f'.package(url: "https://github.com/ThorFuchs/{name}.git", revision: "{REVISIONS[name]}"{extra}),'

    text = replace(text, r'\.package\(url: "https://github\.com/ThorFuchs/Swift-Styles\.git".*?\]\),',
                   package("Swift-Styles", ', traits: ["FontResolution"]') + "\n        "
                   + package("Swift-Chart-Graphics") + "\n        " + package("Swift-Graph-Graphics"))
    text = replace(text, r"\nlet package = Package\(", PRODUCTS + "\nlet package = Package(")
    # DiagramEngines and the tests that call its adapters.
    text = replace(text, r'name: "DiagramEngines",\s+dependencies: \[(?=\s+"Diagrams")',
                   'name: "DiagramEngines",\n            dependencies: nativeProducts + [')
    return replace(text, r'name: "DiagramEngineTests",\s+dependencies: \[',
                   'name: "DiagramEngineTests",\n            dependencies: nativeProducts + [')


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    copy = Path(sys.argv[1]).resolve()
    if copy.exists():
        sys.exit(f"{copy} exists")
    if ROOT in copy.parents:
        sys.exit("the copy has to be outside this checkout")
    shutil.copytree(ROOT, copy, ignore=shutil.ignore_patterns(".git", ".build", "Package.resolved"))
    path = copy / "Package.swift"
    path.write_text(manifest(path.read_text(encoding="utf-8")), encoding="utf-8")
    print(copy)


if __name__ == "__main__":
    main()
