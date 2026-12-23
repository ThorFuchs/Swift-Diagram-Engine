#!/usr/bin/env python3
"""Copies each engine repository's example catalogue into the gallery.

The engine repositories own their examples: `Examples/Catalog/` with a
`catalog.json` that lists every diagram type with a simple, an advanced and
a showcase example, then any number of variations without a tier (other forms
of the type). This script copies that folder to
`Sources/DiagramGallery/Resources/Examples/<engine>/` and records the
repository, ref and commit in `SOURCE.json` beside it, so the app never
fetches anything at run time and every copy is traceable.

    python3 Scripts/sync-examples.py                 # every engine, refs from example-sources.json
    python3 Scripts/sync-examples.py mermaid plantuml   # only these engines
    python3 Scripts/sync-examples.py --local mermaid=../Swift-Mermaid   # from a local checkout
    python3 Scripts/sync-examples.py --check         # fail if a copy differs from the ref's current catalogue

New examples also need a row in `catalog/examples/example-types.tsv` at the
repository's root, which names the diagram type they show.

Refs are branches or tags, set in `Scripts/example-sources.json`. A copy from
a local checkout records the branch that is checked out there.
"""
import argparse
import filecmp
import json
import pathlib
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCES = json.loads((ROOT / "Scripts/example-sources.json").read_text(encoding="utf-8"))
DESTINATION = ROOT / "Sources/DiagramGallery/Resources/Examples"
SKIP = {"README.md", ".DS_Store"}


def git(*args, cwd=None):
    return subprocess.run(["git", *args], cwd=cwd, check=True, capture_output=True, text=True).stdout.strip()


def fetch(engine, source, workspace):
    """A shallow checkout of the source at its ref, and its commit."""
    checkout = workspace / engine
    git("clone", "--quiet", "--depth", "1", "--branch", source["ref"], source["repository"], str(checkout))
    return checkout, git("rev-parse", "HEAD", cwd=checkout)


def catalogue_files(folder):
    return sorted(p.relative_to(folder) for p in folder.rglob("*") if p.is_file() and p.name not in SKIP)


def validate(engine, catalog):
    manifest = json.loads((catalog / "catalog.json").read_text(encoding="utf-8"))
    problems, listed = [], {"catalog.json"}
    for kind in manifest.get("types", []):
        tiers = [entry.get("tier") for entry in kind.get("examples", [])]
        if tiers[:3] != ["simple", "advanced", "showcase"] or any(tiers[3:]):
            problems.append(f"{engine}/{kind.get('id')}: tiers are {tiers}")
        for entry in kind.get("examples", []):
            listed.add(entry["file"])
            if not (catalog / entry["file"]).is_file():
                problems.append(f"{engine}/{entry['file']}: missing")
    unlisted = {str(p) for p in catalogue_files(catalog)} - listed
    problems += [f"{engine}/{name}: not listed in catalog.json" for name in sorted(unlisted)]
    return problems


def copy(engine, catalog, record):
    target = DESTINATION / engine
    if target.exists():
        shutil.rmtree(target)
    target.mkdir(parents=True)
    for relative in catalogue_files(catalog):
        (target / relative).parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(catalog / relative, target / relative)
    (target / "SOURCE.json").write_text(json.dumps(record, indent=2) + "\n", encoding="utf-8")


def same(engine, catalog):
    target = DESTINATION / engine
    ours = [p for p in catalogue_files(target) if str(p) != "SOURCE.json"]
    if ours != catalogue_files(catalog):
        return False
    return all(filecmp.cmp(catalog / p, target / p, shallow=False) for p in ours)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("engines", nargs="*", help="engine ids (default: all)")
    parser.add_argument("--local", action="append", default=[], metavar="ENGINE=PATH",
                        help="copy from a local checkout instead of cloning")
    parser.add_argument("--check", action="store_true", help="compare instead of copying")
    args = parser.parse_args()
    local = dict(item.split("=", 1) for item in args.local)
    engines = args.engines or list(SOURCES)
    unknown = [e for e in engines if e not in SOURCES]
    if unknown:
        sys.exit(f"unknown engines: {', '.join(unknown)}")
    failures = []
    with tempfile.TemporaryDirectory() as temporary:
        workspace = pathlib.Path(temporary)
        for engine in engines:
            source = SOURCES[engine]
            if engine in local:
                checkout = pathlib.Path(local[engine]).resolve()
                commit = git("rev-parse", "HEAD", cwd=checkout)
                ref = git("rev-parse", "--abbrev-ref", "HEAD", cwd=checkout)
                source = {**source, "ref": source["ref"] if ref == "HEAD" else ref}
            else:
                try:
                    checkout, commit = fetch(engine, source, workspace)
                except subprocess.CalledProcessError as error:
                    failures.append(f"{engine}: cannot fetch {source['ref']} ({error.stderr.strip()})")
                    continue
            catalog = checkout / "Examples/Catalog"
            if not (catalog / "catalog.json").is_file():
                failures.append(f"{engine}: {source['ref']} has no Examples/Catalog/catalog.json")
                continue
            problems = validate(engine, catalog)
            if problems:
                failures += problems
                continue
            if args.check:
                if not same(engine, catalog):
                    failures.append(f"{engine}: the gallery's copy differs from {source['ref']} ({commit[:7]})")
                else:
                    print(f"{engine}: up to date with {commit[:7]}")
                continue
            copy(engine, catalog, {"repository": source["repository"], "ref": source["ref"], "commit": commit})
            count = sum(len(k["examples"]) for k in json.loads((catalog / "catalog.json").read_text())["types"])
            print(f"{engine}: {count} examples from {source['ref']} ({commit[:7]})")
    if failures:
        print("\n".join(failures), file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
