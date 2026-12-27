#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""What was tested of each diagram type, on which engine, in which format and on which platform.

    python3 tools/profile_coverage.py run --out coverage --jobs 4      # observe this platform, then export
    python3 tools/profile_coverage.py run --out coverage --shard 2/8   # one bounded part of a run
    python3 tools/profile_coverage.py export --out coverage            # join the parts of every platform
    python3 tools/profile_coverage.py check coverage/coverage.json --require linux
    python3 tools/profile_coverage.py pack coverage/observations-*.jsonl --out observations.jsonl.xz
    python3 tools/profile_coverage.py extract coverage/coverage.json --type TYPE,TYPE --out part.json
    python3 tools/profile_coverage.py compare before/coverage.json after/coverage.json --out delta

`run` builds Examples/CoverageProbe against this checkout, or against another one with `--engine`. `export` joins
what the generated resources promise with what the probe saw. Nothing after the build needs a network. The
format is schema/profile-coverage-2.schema.json, and Docs/ProfileCoverage.md says what the words mean.
"""
from __future__ import annotations

import argparse
import collections
import datetime as dt
import hashlib
import json
import lzma
import os
import platform as host
import shutil
import subprocess
import sys
from pathlib import Path

from record_options import members

ROOT = Path(__file__).resolve().parents[1]
SCHEMA = ROOT / "schema/profile-coverage-2.schema.json"
FIXTURES = ROOT / "tools/coverage/fixtures.json"
PROBE = ROOT / "Examples/CoverageProbe"
VERSION = 2
FORMATS = ("pdf", "png", "svg")
PLATFORMS = ("iOS", "linux", "macOS", "visionOS")
STEPS = ("contract", "preparation", "selection", "projection", "backend", "output")
DONE = ("passed", "notNeeded")
ADDITIVE = "/projection/additive"
# The cases that a group needs to say something, by the kind of its input.
ROLES = {"qualifications.additive": {"original", "positive", "negative"}, None: {"without", "with", "changed"}}
RESULTS = ("proven", "failed", "unknown", "refused", "unsupported", "blocked", "notRun")


class CoverageError(Exception):
    """The evidence contradicts itself or belongs to another build."""


def read(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def unique(values, what: str) -> None:
    twice = sorted(str(v) for v, count in collections.Counter(values).items() if count > 1)
    if twice:
        raise CoverageError(f"{what} more than once: {', '.join(twice[:10])}")


# MARK: What the sources promise

class Inventory:
    """The catalogue's types, and what one checkout of the engine declares for each of them."""

    def __init__(self, engine: Path, catalogue: Path, resources: dict | None = None):
        folder = catalogue / "Sources/DiagramProfiles/Catalog"
        engine_folder = engine / "Sources/DiagramCatalog/Resources"
        resources = resources or {}

        def resource(name: str):
            return resources.get(name) or read(engine_folder / f"{name}.json")

        self.names: dict[str, str] = {}
        keys = []
        for model in read(folder / "taxonomy.json")["models"]:
            for family in model["families"]:
                for profile in family["profiles"]:
                    keys.append(f"{model['id']}/{family['id']}/{profile['id']}")
                    self.names[keys[-1]] = profile["name"]
        unique(keys, "types in the catalogue")
        self.types = sorted(keys)
        known = set(keys)

        self.contracts = {}
        for path in sorted((folder / "contracts").rglob("*.json")):
            self.contracts[path.relative_to(folder / "contracts").with_suffix("").as_posix()] = path
        for what, found in (("contract", set(self.contracts)), ("preparation", set(read(folder / "preparations.json")["preparations"]))):
            if found != known:
                raise CoverageError(f"types with and without a {what} differ: {sorted(found ^ known)[:10]}")
        self.preparations = read(folder / "preparations.json")["preparations"]
        self.computations = {p.relative_to(folder / "computations").with_suffix("").as_posix() for p in (folder / "computations").rglob("*.json")}
        self.former = collections.defaultdict(list)
        for old, forward in read(folder / "forwards.json")["forwards"].items():
            if old in known:
                raise CoverageError(f"{old} is a type and a former key")
            self.former[forward["to"]].append(old)

        taxonomy = resource("taxonomy")
        self.candidates, placed = {}, []
        for model in taxonomy["models"]:
            for family in model["families"]:
                for profile in family["profiles"]:
                    placed.append(f"{model['id']}/{family['id']}/{profile['id']}")
                    self.candidates[placed[-1]] = profile["candidateEngines"]
        unique(placed, "types in the engine's taxonomy")
        # The engine also keeps drawing techniques and what lies outside its scope. They are no types of the catalogue.
        self.outside = sorted(set(placed) - known)
        self.names_of_engines = {e["id"]: e["name"] for e in resource("engines")["engines"]}

        realizations = resource("realizations")["realizations"]
        unique([(r["type"], r["engine"]) for r in realizations], "routes")
        lost = sorted({r["type"] for r in realizations} - set(placed))
        if lost:
            raise CoverageError(f"routes of unknown types: {lost[:10]}")
        unknown = sorted({r["engine"] for r in realizations} - set(self.names_of_engines))
        if unknown:
            raise CoverageError(f"routes of unknown engines: {unknown}")
        self.routes = collections.defaultdict(list)
        for r in realizations:
            if r["type"] in known:
                self.routes[r["type"]].append({"engine": r["engine"], "declaration": r["route"], "examples": r["examples"]})
        projection = engine / "Sources/DiagramProjection/Resources"
        self.left_out = read(projection / "left-out-options.json")
        self.known_options = read(projection / "known-options.json")
        for selector, routes in self.routes.items():
            routes.sort(key=lambda r: r["engine"])
            for route in routes:
                route["undrawnOptions"] = self.undrawn(selector, route["engine"]) if route["declaration"] == "recipe" else []
        self.version = (engine / "VERSION").read_text(encoding="utf-8").strip()
        self.catalogue_version = (catalogue / "VERSION").read_text(encoding="utf-8").strip()

        self.fixtures = collections.defaultdict(list)
        file = read(FIXTURES)
        listed = file["fixtures"]
        unique([(f["type"], f["id"]) for f in listed], "fixtures")
        for fixture in listed:
            if fixture["type"] not in known or fixture["id"] in ("example", "computation"):
                raise CoverageError(f"fixture {fixture['id']} of {fixture['type']}: unknown type or reserved name")
            self.fixtures[fixture["type"]].append(fixture["id"])
        self.details = {(f["type"], f["id"]): f for f in listed}
        self.controls = self.groups(file.get("controls", []))

    def groups(self, listed: list[dict]) -> list[dict]:
        """The groups of test cases that differ in one fact or member, each complete and with its reasons."""
        unique([c["id"] for c in listed], "control groups")
        unique([(c["type"], case["fixture"]) for c in listed for case in c["cases"]], "cases in control groups")
        unjustified = [f"{key[1]} of {key[0]}" for key, f in self.details.items() if f.get("set", {}).get(ADDITIVE) is True and not f.get("basis")]
        if unjustified:
            raise CoverageError(f"values are declared additive without a basis: {', '.join(unjustified[:5])}")
        found = []
        for control in sorted(listed, key=lambda c: c["id"]):
            stale = [c["fixture"] for c in control["cases"] if c["fixture"] != "example" and (control["type"], c["fixture"]) not in self.details]
            if stale:
                raise CoverageError(f"{control['id']} names cases that don't exist: {', '.join(stale)}")
            missing = ROLES.get(control["input"], ROLES[None]) - {c["role"] for c in control["cases"]}
            if missing:
                raise CoverageError(f"{control['id']} has no case for {', '.join(sorted(missing))}")
            found.append({**{key: control[key] for key in ("id", "type", "input", "judgement")},
                          "cases": [{**case, **self.statement(control["type"], case["fixture"]),
                                     "ownData": "/source/rows" in self.details.get((control["type"], case["fixture"]), {}).get("set", {})} for case in control["cases"]]})
        return found

    def statement(self, selector: str, fixture: str) -> dict:
        """What a case says about adding its values up, and why."""
        case = self.details.get((selector, fixture), {})
        return {"additive": case.get("set", {}).get(ADDITIVE), "basis": case.get("basis")}

    def undrawn(self, selector: str, engine: str) -> list[dict]:
        """What the projector refuses or names for this route: `OptionIndex.missing` in Swift."""
        found = [{"option": e["option"], "effect": e["effect"], "reason": e["reason"]} for e in self.left_out
                 if e["engine"] == engine and (selector.startswith(e["type"][:-1]) if e["type"].endswith("/*") else e["type"] == selector)]
        recorded = self.known_options["types"].get(selector)
        if recorded is None:
            return sorted(found, key=lambda e: e["option"])
        contract = read(self.contracts[selector])
        current: dict[str, list[str]] = {}
        for part in ("data", "context", "parameter"):
            members(contract.get(f"{part}Schema"), "parameters" if part == "parameter" else part, current)
        reason = f"The recipes were written for Swift-Diagram-Catalog {self.known_options['catalogue']}, which doesn't have it."
        for path, values in current.items():
            if path in recorded:
                new = [f"{path}={value}" for value in values if value not in recorded[path]] if recorded[path] else []
            else:
                parent = path.split("/")[:-1]
                while parent and parent[-1] == "*":
                    parent.pop()
                # Below another unknown member, that one says it already.
                new = [path] if not path.endswith("/*") and (len(parent) == 1 or "/".join(parent) in recorded) else []
            found += [{"option": option, "effect": "refused", "reason": reason} for option in new]
        return sorted(found, key=lambda e: e["option"])

    def cases(self) -> list[tuple[str, str, str]]:
        """The same list as `ProfileProbe.cases()`."""
        found = []
        for selector in self.types:
            for route in self.routes.get(selector, []):
                names = ["example"]
                if route["declaration"] == "recipe":
                    names += (["computation"] if selector in self.computations else []) + self.fixtures.get(selector, [])
                found += [(selector, route["engine"], name) for name in names]
        return found


# MARK: What a run saw

def written(path: Path) -> list[tuple[str, list[dict]]]:
    """The parts in one file. `pack` puts several in one, and each starts with its build."""
    text = (lzma.decompress(path.read_bytes()) if path.suffix == ".xz" else path.read_bytes()).decode("utf-8").splitlines()
    parts: list[list[dict]] = []
    for number, line in enumerate(text, 1):
        try:
            record = json.loads(line)
        except json.JSONDecodeError:
            # A run that was stopped leaves half a line at the end, and nowhere else.
            if number != len(text):
                raise CoverageError(f"{path.name}: line {number} is no JSON") from None
            continue
        if record.get("record") == "build" or not parts:
            parts.append([])
        parts[-1].append(record)
    return [(path.name + (f", part {number}" if len(parts) > 1 else ""), part) for number, part in enumerate(parts or [[]], 1)]


def load_observations(paths: list[Path]) -> dict[str, dict]:
    """The runs by platform, each with its build, its header and its observations by case."""
    runs: dict[str, dict] = {}
    for name, lines in (part for path in sorted(paths) for part in written(path)):
        if len(lines) < 2 or lines[0].get("record") != "build" or lines[1].get("record") != "run":
            raise CoverageError(f"{name}: no build and run at the start")
        build, header, rest = lines[0], lines[1], lines[2:]
        if header["format"] != 2:
            raise CoverageError(f"{name}: format {header['format']}")
        run = runs.setdefault(header["platform"], {"build": build, "header": header, "cases": {}, "parts": []})
        if run["build"] != build:
            raise CoverageError(f"{name}: another build than the other parts for {header['platform']}")
        same = ("architecture", "catalogueTypes", "backends")
        if any(run["header"][key] != header[key] for key in same):
            raise CoverageError(f"{name}: another catalogue or other backends than the other parts for {header['platform']}")
        seen = [line for line in rest if line.get("record") == "observation"]
        end = next((line for line in rest if line.get("record") == "end"), None)
        if end and end["observations"] != len(seen):
            raise CoverageError(f"{name}: {len(seen)} of {end['observations']} observations")
        for one in seen:
            key = (one["type"], one["engine"], one["fixture"])
            if key in run["cases"]:
                raise CoverageError(f"{name}: {' '.join(key)} was observed before")
            run["cases"][key] = one
        run["parts"].append({"file": name, "shard": header["shard"], "shards": header["shards"], "observations": len(seen),
                             "complete": end is not None, "seconds": end["seconds"] if end else None})
    return runs


def pack(paths: list[Path]) -> bytes:
    """The parts of a run in one small file to keep. The digests of the artwork go, because they hardly compress. Those of the
    control groups stay: the export compares their drawings."""
    kept = {(c["type"], case["fixture"]) for c in read(FIXTURES).get("controls", []) for case in c["cases"]}
    lines = []
    for _, part in (part for path in sorted(paths) for part in written(path)):
        for record in part:
            for output in record.get("outputs", []):
                # Two PDFs of one drawing differ, so theirs compare nothing.
                if output["format"] == "pdf" or (record["type"], record["fixture"]) not in kept:
                    output.pop("digest", None)
            lines.append(json.dumps(record, ensure_ascii=False, sort_keys=True, separators=(",", ":")) + "\n")
    return lzma.compress("".join(lines).encode(), preset=9 | lzma.PRESET_EXTREME)


# MARK: Export

def step_row(selector, engine, declaration, fixture, platform, fmt, control=None, statement=None) -> dict:
    return {"type": selector, "requestedEngine": engine, "usedEngine": None, "format": fmt, "platform": platform, "fixture": fixture,
            "control": control, "qualifications": statement or {"additive": None, "basis": None},
            "declaration": declaration, "steps": dict.fromkeys(STEPS, "notRun"), "result": "notRun", "stoppedAt": None, "code": None,
            "message": None, "suitability": None, "backendVersion": None, "violations": [], "unresolvedInputs": [], "defaults": [], "omittedOptions": [],
            "drawing": None, "evidence": None}


def expected_row(row: dict, backend: dict | None) -> dict:
    """A combination that nobody ran. What can't work by declaration is said to be unsupported, and nothing passes."""
    def stop(step: str, code: str) -> dict:
        row["steps"][step] = row["result"] = "unsupported"
        row.update(stoppedAt=step, code=code)
        return row
    if row["declaration"] != "recipe":
        return stop("selection", "noRecipe")
    if backend and row["platform"] not in backend["platforms"]:
        return stop("backend", "unsupportedPlatform")
    if backend and row["format"] not in backend["formats"]:
        return stop("output", "formatNotOffered")
    row["stoppedAt"] = "contract"
    return row


def observed_row(row: dict, seen: dict) -> dict:
    output = next((o for o in seen["outputs"] if o["format"] == row["format"]), None)
    if output is None:
        raise CoverageError(f"{row['type']} on {row['requestedEngine']}: no {row['format']} in the observation")
    steps = {name: seen[name] for name in STEPS[:-1]} | {"output": output["step"]}
    row["steps"] = {name: step["state"] for name, step in steps.items()}
    row["usedEngine"] = seen.get("usedEngine")
    row["suitability"] = seen.get("suitability")
    row["backendVersion"] = seen.get("backendVersion")
    if row["fixture"] == "computation" and seen.get("additive") is not None:
        # The case says nothing itself. What was computed how decides it.
        row["qualifications"] = {"additive": seen["additive"], "basis": "The preparation derived it from its operations."}
    elif seen["contract"]["state"] in ("passed", "refused") and seen.get("additive") != row["qualifications"]["additive"]:
        raise CoverageError(f"{row['type']} on {row['requestedEngine']}, {row['fixture']}: ran with additive {seen.get('additive')}, the case says {row['qualifications']['additive']}")
    row["violations"] = seen["violations"]
    row["unresolvedInputs"], row["defaults"], row["omittedOptions"] = seen["unresolvedInputs"], sorted(seen["defaults"]), seen["omittedOptions"]
    stopped = next((name for name in STEPS if row["steps"][name] not in DONE), None)
    if stopped:
        row.update(result=row["steps"][stopped], stoppedAt=stopped, code=steps[stopped].get("code"), message=steps[stopped].get("message"))
    else:
        row["result"] = "proven"
    drawing = {key: output[key] for key in ("width", "height", "pages", "elements", "text", "labelsExpected", "labelsFound", "wordsExpected", "wordsFound", "layers")
               if output.get(key) is not None}
    row["drawing"] = drawing or None
    row["evidence"] = {"fixtureDigest": seen.get("fixtureDigest"), "sourceDigest": seen.get("sourceDigest"), "run": row["platform"]}
    # A drawing of another engine never counts for the one that was asked for.
    if row["result"] == "proven" and (row["usedEngine"] != row["requestedEngine"] or row["declaration"] != "recipe"):
        raise CoverageError(f"{row['type']} on {row['requestedEngine']}: proven by {row['usedEngine']} ({row['declaration']})")
    return row


def changed(runs: dict[str, dict], one: tuple, other: tuple, platform: str) -> dict:
    """Whether two cases of a group have another source and another drawing. None where one of them has none."""
    cases = runs[platform]["cases"]
    first, second = cases.get(one), cases.get(other)
    def differ(a, b):
        return None if a is None or b is None else a != b
    def drawing(case, fmt):
        return next((o.get("digest") for o in (case or {}).get("outputs", []) if o["format"] == fmt and o["step"]["state"] in ("passed", "unknown")), None)
    return {"source": differ((first or {}).get("sourceDigest"), (second or {}).get("sourceDigest")),
            **{fmt: differ(drawing(first, fmt), drawing(second, fmt)) for fmt in ("png", "svg")}}


def control_results(inventory: Inventory, runs: dict[str, dict], rows: list[dict]) -> list[dict]:
    """Each group with what came of its cases on each engine and platform that ran."""
    table = collections.defaultdict(list)
    for row in rows:
        if row["control"] and row["evidence"]:
            table[(row["type"], row["requestedEngine"], row["platform"], row["fixture"])].append(row)
    found = []
    for control in inventory.controls:
        engines = [r["engine"] for r in inventory.routes.get(control["type"], []) if r["declaration"] == "recipe"]
        routes = []
        for engine in engines:
            for platform in sorted(runs):
                outcomes = []
                for case in control["cases"]:
                    own = table.get((control["type"], engine, platform, case["fixture"]))
                    if not own:
                        continue
                    outcomes.append({"fixture": case["fixture"], "role": case["role"], "suitability": own[0]["suitability"],
                                     "results": {row["format"]: row["result"] for row in own}, "stoppedAt": own[0]["stoppedAt"], "code": own[0]["code"],
                                     "missingFacts": sorted({n["path"] for n in own[0]["unresolvedInputs"]}),
                                     "brokenRules": sorted({n["path"] for n in own[0]["violations"]}),
                                     "omittedFields": [{"path": o["path"], "effect": o["effect"]} for o in own[0]["omittedOptions"]]})
                changes = [{"from": "example", "to": case["fixture"], **changed(runs, (control["type"], engine, "example"), (control["type"], engine, case["fixture"]), platform)}
                           for case in control["cases"] if case["fixture"] != "example"]
                routes.append({"engine": engine, "platform": platform, "outcomes": outcomes, "changes": changes})
        found.append({**control, "routes": routes})
    return found


def export(inventory: Inventory, runs: dict[str, dict], engine_revision: dict, catalogue_revision: str | None) -> tuple[dict, dict]:
    """The export and, apart from it, what differs from run to run."""
    cases = inventory.cases()
    unique(cases, "cases")
    expected = set(cases)
    backends: dict[str, dict] = {}
    for platform, run in sorted(runs.items()):
        if platform not in PLATFORMS:
            raise CoverageError(f"unknown platform {platform}")
        build = run["build"]
        if build["engine"] != engine_revision:
            raise CoverageError(f"the run on {platform} is of {build['engine']}, the sources are {engine_revision}")
        if catalogue_revision and build["catalogue"]["revision"] != catalogue_revision:
            raise CoverageError(f"the run on {platform} read the catalogue at {build['catalogue']['revision']}, not {catalogue_revision}")
        if build["fixtures"] != digest(FIXTURES.read_bytes()):
            raise CoverageError(f"the run on {platform} had other fixtures")
        if len(probes := {other["build"]["probe"] for other in runs.values()}) > 1:
            raise CoverageError(f"the runs are of {len(probes)} different probes")
        unique(run["header"]["catalogueTypes"], f"types in the run on {platform}")
        if run["header"]["catalogueTypes"] != inventory.types:
            raise CoverageError(f"the run on {platform} has other types: {sorted(set(run['header']['catalogueTypes']) ^ set(inventory.types))[:10]}")
        strange = sorted(set(run["cases"]) - expected)
        if strange:
            raise CoverageError(f"the run on {platform} has cases that nothing declares: {strange[:5]}")
        for backend in run["header"]["backends"]:
            declared = {key: backend[key] for key in ("language", "package", "platforms", "formats")}
            if backends.setdefault(backend["engine"], declared) != declared:
                raise CoverageError(f"{backend['engine']} declares something else on {platform}")

    declarations = {(selector, route["engine"]): route["declaration"] for selector, routes in inventory.routes.items() for route in routes}
    groups = {(c["type"], case["fixture"]): {"id": c["id"], "role": case["role"]} for c in inventory.controls for case in c["cases"]}
    rows, artwork = [], []
    for case in sorted(cases):
        selector, engine, fixture = case
        for platform in PLATFORMS:
            seen = runs.get(platform, {}).get("cases", {}).get(case)
            for fmt in FORMATS:
                row = step_row(selector, engine, declarations[case[:2]], fixture, platform, fmt, groups.get((selector, fixture)), inventory.statement(selector, fixture))
                rows.append(observed_row(row, seen) if seen else expected_row(row, backends.get(engine)))
                output = next((o for o in seen["outputs"] if o["format"] == fmt), {}) if seen else {}
                if output.get("digest"):
                    artwork.append({"type": selector, "engine": engine, "fixture": fixture, "platform": platform, "format": fmt,
                                    "digest": output["digest"], **({"ink": output["ink"]} if output.get("ink") is not None else {})})
    by_type = collections.defaultdict(list)
    for row in rows:
        by_type[row["type"]].append(row)

    profiles = []
    for selector in inventory.types:
        contract, preparation = read(inventory.contracts[selector]), inventory.preparations[selector]
        routes = [{**route, "language": backends.get(route["engine"], {}).get("language")} for route in inventory.routes.get(selector, [])]
        own = by_type.get(selector, [])
        kinds = {route["declaration"] for route in routes}
        profiles.append({
            "type": selector, "name": inventory.names[selector], "formerKeys": sorted(inventory.former.get(selector, [])),
            "route": "recipe" if "recipe" in kinds else "exampleOnly" if kinds else "none",
            "isKnownToEngine": selector in inventory.candidates,
            "contract": {"digest": digest(inventory.contracts[selector].read_bytes()), "accepts": sorted(contract.get("accepts") or [])},
            "preparation": {"kind": preparation["kind"], "by": preparation.get("by"), "operations": preparation.get("operations", []),
                            "hasComputation": selector in inventory.computations},
            "candidateEngines": sorted(inventory.candidates.get(selector, [])), "routes": routes, "rows": len(own),
            "results": {name: count for name in RESULTS if (count := sum(row["result"] == name for row in own))},
            "proven": sorted({f"{row['requestedEngine']}/{row['format']}/{row['platform']}" for row in own if row["result"] == "proven" and row["fixture"] == "example"}),
        })

    result = {
        "version": VERSION,
        "catalogue": {"package": "Swift-Diagram-Catalog", "version": inventory.catalogue_version, "revision": catalogue_revision},
        "engine": {"package": "Swift-Diagram-Engine", "version": inventory.version, **engine_revision},
        "fixtures": digest(FIXTURES.read_bytes()),
        "probe": next((run["build"]["probe"] for run in runs.values()), None),
        "runs": [{"platform": platform, "architecture": run["header"]["architecture"], "system": run["build"]["system"], "toolchain": run["build"]["toolchain"],
                  "packages": run["build"]["packages"], "backends": {b["engine"]: b["version"] for b in run["header"]["backends"] if b.get("version")},
                  "cases": len(run["cases"]), "expectedCases": len(cases)} for platform, run in sorted(runs.items())],
        "engines": [{"id": name, "name": inventory.names_of_engines.get(name, name), **backend} for name, backend in sorted(backends.items())],
        "outsideCatalogue": inventory.outside,
        "summary": summary(profiles, rows, sorted(runs)),
        "controls": control_results(inventory, runs, rows),
        "profiles": profiles, "rows": rows,
    }
    volatile = {"generated": dt.datetime.now(dt.timezone.utc).isoformat(timespec="seconds"),
                "parts": [part for _, run in sorted(runs.items()) for part in run["parts"]], "artwork": artwork}
    return result, volatile


def summary(profiles: list[dict], rows: list[dict], platforms: list[str]) -> dict:
    def counted(chosen: list[dict]) -> dict:
        return {name: count for name in RESULTS if (count := sum(row["result"] == name for row in chosen))}
    return {
        "types": len(profiles),
        "withRecipe": sum(p["route"] == "recipe" for p in profiles),
        "exampleOnly": sum(p["route"] == "exampleOnly" for p in profiles),
        "withoutRoute": sum(p["route"] == "none" for p in profiles),
        "recipes": sum(r["declaration"] == "recipe" for p in profiles for r in p["routes"]),
        "rows": len(rows),
        "platforms": {platform: {
            "results": counted([r for r in rows if r["platform"] == platform]),
            # Of each route's example, whatever the format: how far the shared steps came.
            "projectedTypes": len({r["type"] for r in rows if r["platform"] == platform and r["fixture"] == "example" and r["steps"]["projection"] == "passed"}),
            "drawnTypes": {fmt: len({r["type"] for r in rows if r["platform"] == platform and r["format"] == fmt and r["fixture"] == "example" and r["result"] == "proven"})
                           for fmt in FORMATS},
        } for platform in platforms},
    }


def dump(value: dict, lists: tuple[str, ...] = ("controls", "profiles", "rows")) -> str:
    """JSON with one profile or row on each line, so that a diff shows which one changed."""
    def line(item) -> str:
        return json.dumps(item, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
    parts = []
    for key, item in value.items():
        if key in lists and isinstance(item, list):
            parts.append(f'"{key}": [' + ("\n" + ",\n".join(line(one) for one in item) + "\n" if item else "") + "]")
        else:
            parts.append(f'"{key}": {json.dumps(item, ensure_ascii=False, sort_keys=True, indent=1)}')
    return "{\n" + ",\n".join(parts) + "\n}\n"


# MARK: Check

def problems(data: dict, require: list[str] = ()) -> list[str]:
    """Everything that makes an export unusable as evidence. An empty list means that it holds together."""
    import jsonschema
    found = [f"schema: {'/'.join(map(str, error.absolute_path))}: {error.message[:200]}"
             for error in sorted(jsonschema.Draft202012Validator(read(SCHEMA)).iter_errors(data), key=lambda e: list(map(str, e.absolute_path)))[:20]]
    if found:
        return found
    types = [p["type"] for p in data["profiles"]]
    found += [f"{key}: more than one profile" for key, count in collections.Counter(types).items() if count > 1]
    if types != sorted(types):
        found.append("profiles are not sorted")
    known, former = set(types), {old for p in data["profiles"] for old in p["formerKeys"]}
    found += [f"{key}: a former key counts as a type" for key in sorted(known & former)]
    if data["summary"]["types"] != len(known):
        found.append(f"summary has {data['summary']['types']} types, the index {len(known)}")
    declared = {(p["type"], r["engine"]): r for p in data["profiles"] for r in p["routes"]}
    keys = [tuple(row[k] for k in ("type", "requestedEngine", "fixture", "platform", "format")) for row in data["rows"]]
    found += [f"{' '.join(key)}: more than one row" for key, count in collections.Counter(keys).items() if count > 1]
    if keys != sorted(keys):
        found.append("rows are not sorted")
    present, counts, platforms = set(keys), collections.Counter(key[0] for key in keys), {run["platform"] for run in data["runs"]}
    for p in data["profiles"]:
        if counts[p["type"]] != p["rows"]:
            found.append(f"{p['type']}: {counts[p['type']]} rows, the index says {p['rows']}")
        for route in p["routes"]:
            missing = [f"{platform}/{fmt}" for platform in PLATFORMS for fmt in FORMATS if (p["type"], route["engine"], "example", platform, fmt) not in present]
            if missing:
                found.append(f"{p['type']} on {route['engine']}: no row for {', '.join(missing[:3])}")
    for row, key in zip(data["rows"], keys):
        name, steps = " ".join(key), row["steps"]
        route = declared.get(key[:2])
        if route is None:
            found.append(f"{name}: a row without a declared route")
            continue
        if row["declaration"] != route["declaration"]:
            found.append(f"{name}: declared as {route['declaration']}, not {row['declaration']}")
        stopped = next((step for step in STEPS if steps[step] not in DONE), None)
        if row["result"] == "proven":
            if stopped or row["usedEngine"] != row["requestedEngine"] or not row["evidence"] or row["platform"] not in platforms or not row["drawing"]:
                found.append(f"{name}: proven without a drawing of the requested engine")
        elif row["evidence"] and (row["result"] != steps.get(stopped) or row["stoppedAt"] != stopped):
            found.append(f"{name}: result {row['result']} doesn't follow from its steps")
        if row["result"] in ("refused", "unsupported", "blocked", "failed", "unknown") and not row["code"]:
            found.append(f"{name}: {row['result']} without a reason")
        if row["result"] == "failed":
            found.append(f"{name}: failed at {row['stoppedAt']}: {row['code']}: {row['message']}")
        if row["usedEngine"] not in (None, row["requestedEngine"]) and row["result"] != "failed":
            found.append(f"{name}: drawn by {row['usedEngine']}")
        if row["steps"]["projection"] == "passed" and any(option["effect"] == "refused" for option in row["omittedOptions"]):
            found.append(f"{name}: projected although an option is refused")
    found += control_problems(data, declared, platforms)
    for platform in require:
        run = next((run for run in data["runs"] if run["platform"] == platform), None)
        if run is None:
            found.append(f"no run on {platform}")
        elif run["cases"] != run["expectedCases"]:
            found.append(f"{platform}: {run['cases']} of {run['expectedCases']} cases observed")
    return found


def control_problems(data: dict, declared: dict, platforms: set[str]) -> list[str]:
    """Groups that miss a case, name one that is gone, or contradict what their facts say."""
    found, ids = [], [c["id"] for c in data["controls"]]
    if ids != sorted(set(ids)):
        found.append("control groups are not sorted, or one is there twice")
    listed = {(c["type"], case["fixture"]): (c, case) for c in data["controls"] for case in c["cases"]}
    seen = collections.defaultdict(set)
    for row in data["rows"]:
        name = " ".join(row[k] for k in ("type", "requestedEngine", "fixture", "platform", "format"))
        control, case = listed.get((row["type"], row["fixture"]), (None, None))
        if row["control"] != (control and {"id": control["id"], "role": case["role"]}):
            found.append(f"{name}: belongs to {row['control'] and row['control']['id']}, the groups say {control and control['id']}")
        additive = row["qualifications"]["additive"]
        if additive is True and not row["qualifications"]["basis"]:
            found.append(f"{name}: declared additive without a basis")
        if control is None:
            continue
        if row["qualifications"] != {key: case[key] for key in ("additive", "basis")}:
            found.append(f"{name}: other qualifications than its group")
        seen[(row["type"], row["fixture"])].add(row["requestedEngine"])
        if not row["evidence"] or control["input"] != "qualifications.additive" or row["declaration"] != "recipe":
            continue
        open_facts, broken = ([n["path"] for n in row[key]] for key in ("unresolvedInputs", "violations"))
        if additive is None and (control["input"] not in open_facts or row["suitability"] != "needsInformation"):
            found.append(f"{name}: nobody asks for {control['input']}")
        if additive is True and control["input"] in open_facts + broken:
            found.append(f"{name}: still asks for {control['input']}")
        if additive is False and (row["result"] == "proven" or control["input"] not in broken):
            found.append(f"{name}: goes on although the values are declared not to be additive")
    for (selector, fixture), (control, _) in listed.items():
        engines = {engine for (key, engine), route in declared.items() if key == selector and route["declaration"] == "recipe"}
        if missing := engines - seen[(selector, fixture)]:
            found.append(f"{control['id']}: no rows of {fixture} on {', '.join(sorted(missing))}")
        if {(r["engine"], r["platform"]) for r in control["routes"]} != {(e, p) for e in engines for p in platforms}:
            found.append(f"{control['id']}: its routes are not those of the profile")
    return sorted(set(found))


# MARK: Extract

def extract(data: dict, types: list[str]) -> dict:
    """The same export with only these types. It holds together by itself, so it can stand as an example."""
    if missing := sorted(set(types) - {p["type"] for p in data["profiles"]}):
        raise CoverageError(f"no profile {', '.join(missing)}")
    profiles = [p for p in data["profiles"] if p["type"] in types]
    rows = [r for r in data["rows"] if r["type"] in types]
    cases = {(r["type"], r["requestedEngine"], r["fixture"]) for r in rows}
    seen = {(r["type"], r["requestedEngine"], r["fixture"], r["platform"]) for r in rows if r["evidence"]}
    runs = [{**run, "cases": sum(key[3] == run["platform"] for key in seen), "expectedCases": len(cases)} for run in data["runs"]]
    controls = [c for c in data["controls"] if c["type"] in types]
    return {**data, "runs": runs, "controls": controls, "summary": summary(profiles, rows, [run["platform"] for run in runs]), "profiles": profiles, "rows": rows}


# MARK: Compare

def compare(base: dict, head: dict) -> dict:
    """What changed for types that had a recipe already, apart from types that got their first one."""
    before, after = ({p["type"]: p for p in data["profiles"]} for data in (base, head))
    def recipes(profile: dict | None) -> dict[str, dict]:
        return {r["engine"]: r for r in (profile or {"routes": []})["routes"] if r["declaration"] == "recipe"}
    first = [t for t in sorted(after) if recipes(after[t]) and not recipes(before.get(t))]
    existing = [t for t in sorted(before) if recipes(before[t]) and t in after]
    added, removed, options = [], [], []
    for selector in existing:
        old, new = recipes(before[selector]), recipes(after[selector])
        added += [{"type": selector, "engine": engine} for engine in sorted(new.keys() - old.keys())]
        removed += [{"type": selector, "engine": engine} for engine in sorted(old.keys() - new.keys())]
        for engine in sorted(old.keys() & new.keys()):
            was, now = ({o["option"]: o for o in r[engine]["undrawnOptions"]} for r in (old, new))
            for option in sorted(was.keys() | now.keys()):
                one, other = was.get(option), now.get(option)
                if one != other:
                    change = "drawn" if other is None else "undrawn" if one is None else "effect" if one["effect"] != other["effect"] else "reason"
                    options.append({"type": selector, "engine": engine, "option": option, "change": change,
                                    "before": one and one["effect"], "after": other and other["effect"]})
    removed += [{"type": t, "engine": engine} for t in sorted(before.keys() - after.keys()) for engine in sorted(recipes(before[t]))]

    def table(data: dict) -> dict[tuple, dict]:
        return {tuple(r[k] for k in ("type", "requestedEngine", "fixture", "platform", "format")): r for r in data["rows"]}
    old_rows, new_rows, platforms = table(base), table(head), {r["platform"] for r in base["runs"]} & {r["platform"] for r in head["runs"]}
    results, sources = [], set()
    for key in sorted(old_rows.keys() & new_rows.keys()):
        old, new = old_rows[key], new_rows[key]
        if key[3] not in platforms or not (old["evidence"] and new["evidence"]):
            continue
        one, other = ((r["result"], r["stoppedAt"], r["code"]) for r in (old, new))
        if one != other:
            results.append(dict(zip(("type", "engine", "fixture", "platform", "format"), key)) | {
                "before": dict(zip(("result", "stoppedAt", "code"), one)), "after": dict(zip(("result", "stoppedAt", "code"), other))})
        if old["evidence"]["sourceDigest"] and new["evidence"]["sourceDigest"] and old["evidence"]["sourceDigest"] != new["evidence"]["sourceDigest"]:
            sources.add(key[:3])
    controls = control_changes(old_rows, new_rows, base["engine"]["revision"], head["engine"]["revision"])
    def packages(data: dict) -> dict:
        return {r["platform"]: {p["identity"]: f"{p['version'] or 'revision'} {p['revision'][:8]}" for p in r["packages"]} for r in data["runs"]}
    old_packages, new_packages = packages(base), packages(head)
    lost = [r for r in results if r["before"]["result"] == "proven"]
    return {
        "version": VERSION,
        "base": {"engine": base["engine"], "catalogue": base["catalogue"]}, "head": {"engine": head["engine"], "catalogue": head["catalogue"]},
        "comparedPlatforms": sorted(platforms),
        "keys": {"base": len(before), "head": len(after), "added": sorted(after.keys() - before.keys()), "removed": sorted(before.keys() - after.keys()),
                 "contractChanged": [t for t in sorted(before.keys() & after.keys()) if before[t]["contract"] != after[t]["contract"]]},
        "firstRecipes": {"types": [{"type": t, "engines": sorted(recipes(after[t]))} for t in first],
                         "byModel": dict(sorted(collections.Counter(t.split("/")[0] for t in first).items())),
                         "byEngine": dict(sorted(collections.Counter(e for t in first for e in recipes(after[t])).items()))},
        "existingTypes": {"count": len(existing), "recipesAdded": added, "recipesRemoved": removed, "options": options,
                          "sources": [dict(zip(("type", "engine", "fixture"), key)) for key in sorted(sources)]},
        "results": results, "noLongerProven": lost, "controls": controls,
        "packages": {platform: {name: {"base": old_packages[platform].get(name), "head": new_packages[platform].get(name)}
                                for name in sorted(old_packages[platform].keys() | new_packages[platform].keys())
                                if old_packages[platform].get(name) != new_packages[platform].get(name)} for platform in sorted(platforms)},
    }


def control_changes(old_rows: dict, new_rows: dict, old_build: str | None, new_build: str | None) -> list[dict]:
    """Every case of a control group before and after, also where nothing changed."""
    def end(row: dict | None, build: str | None) -> dict | None:
        if row is None or not row["evidence"]:
            return None
        return {"build": build, "backendVersion": row["backendVersion"], "result": row["result"], "stoppedAt": row["stoppedAt"], "code": row["code"],
                "suitability": row["suitability"], "missingFacts": sorted({n["path"] for n in row["unresolvedInputs"]}),
                "brokenRules": sorted({n["path"] for n in row["violations"]}), "omittedFields": [{"path": o["path"], "effect": o["effect"], "message": o["message"]} for o in row["omittedOptions"]],
                "wordsFound": (row["drawing"] or {}).get("wordsFound"), "layers": (row["drawing"] or {}).get("layers"), "sourceDigest": row["evidence"]["sourceDigest"]}
    found = []
    for key in sorted(old_rows.keys() | new_rows.keys()):
        row = new_rows.get(key) or old_rows[key]
        before, after = end(old_rows.get(key), old_build), end(new_rows.get(key), new_build)
        if not row["control"] or not (before or after):
            continue
        what = ("result", "stoppedAt", "code", "suitability", "missingFacts", "brokenRules", "omittedFields", "wordsFound", "layers", "sourceDigest")
        found.append({"control": row["control"], **dict(zip(("type", "engine", "fixture", "platform", "format"), key)), "qualifications": row["qualifications"],
                      "changed": [name for name in what if before and after and before[name] != after[name]], "before": before, "after": after})
    return found


# MARK: For people

def revision(part: dict) -> str:
    return f"{part['version']} at `{(part['revision'] or 'unknown')[:12]}`" + (" with local changes" if part.get("modified") else "")


def page(data: dict) -> str:
    total = data["summary"]
    lines = ["# What was tested of each diagram type", "", "Generated by `tools/profile_coverage.py`; do not edit.", "",
             f"Engine {revision(data['engine'])}, catalogue {revision(data['catalogue'])}.", "",
             "| Types | With a recipe | Example only | Without a route | Recipes | Rows |", "| --- " * 6 + "|",
             f"| {total['types']} | {total['withRecipe']} | {total['exampleOnly']} | {total['withoutRoute']} | {total['recipes']} | {total['rows']} |", "",
             "| Platform | Toolchain | Cases | Types projected | Types drawn: PDF, PNG, SVG | " + " | ".join(RESULTS) + " |", "| --- " * (5 + len(RESULTS)) + "|"]
    for run in data["runs"]:
        part = total["platforms"][run["platform"]]
        drawn = ", ".join(str(part["drawnTypes"][fmt]) for fmt in FORMATS)
        lines.append(f"| {run['platform']} {run['architecture']} | {run['toolchain']} | {run['cases']} of {run['expectedCases']} | {part['projectedTypes']} | {drawn} | "
                     + " | ".join(str(part["results"].get(name, 0)) for name in RESULTS) + " |")
    without = [p["type"] for p in data["profiles"] if p["route"] != "recipe"]
    lines += ["", f"## Types without a recipe ({len(without)})", ""] + [f"- `{t}`" for t in without]
    lines += control_lines(data["controls"])
    ran = {r["platform"] for r in data["runs"]}
    for title, names in (("Failed or unknown", ("failed", "unknown")), ("Refused or blocked", ("refused", "blocked"))):
        found = collections.defaultdict(list)
        for row in data["rows"]:
            if row["platform"] in ran and row["result"] in names:
                found[(row["type"], row["requestedEngine"], row["fixture"], row["stoppedAt"], row["code"])].append(f"{row['platform']} {row['format']}")
        lines += ["", f"## {title} ({len(found)})", ""]
        if found:
            lines += ["| Type | Engine | Fixture | Step | Reason | Where |", "| --- " * 6 + "|"]
            lines += [f"| `{key[0]}` | {key[1]} | {key[2]} | {key[3]} | {key[4]} | {', '.join(where)} |" for key, where in sorted(found.items())]
    return "\n".join(lines) + "\n"


def results_of(results: dict) -> str:
    """The formats by result, such as "proven: pdf, png; unsupported: svg"."""
    grouped = collections.defaultdict(list)
    for fmt, result in sorted(results.items()):
        grouped[result].append(fmt)
    return "; ".join(f"{result}: {', '.join(formats)}" for result, formats in grouped.items())


def control_lines(controls: list[dict]) -> list[str]:
    lines = ["", f"## Control groups ({len(controls)})", ""]
    lines += ["The cases of a group differ in one fact or one member. *Changes* compares the drawing with the one of the example: PNG and SVG, or the source where nothing is drawn.", "",
              "| Group | Engine | Platform | Case | Result | Missing facts and broken rules | Omitted fields | Changes |", "| --- " * 8 + "|"] if controls else ["None."]
    for control in controls:
        for route in control["routes"]:
            changes = {c["to"]: c for c in route["changes"]}
            for one in route["outcomes"]:
                change = changes.get(one["fixture"], {})
                seen = [f"{name} {'other' if change[name] else 'same'}" for name in ("png", "svg") if change.get(name) is not None]
                if not seen and change.get("source") is not None:
                    seen = [f"source {'other' if change['source'] else 'same'}"]
                lines.append(f"| {control['id']} | {route['engine']} | {route['platform']} | {one['role']} (`{one['fixture']}`) | {results_of(one['results'])} | "
                             f"{', '.join(f'`{p}`' for p in one['missingFacts'] + one['brokenRules']) or '-'} | "
                             f"{', '.join(f'`{o['path']}` {o['effect']}' for o in one['omittedFields']) or '-'} | {', '.join(seen) or '-'} |")
    return lines


def delta_page(delta: dict) -> str:
    first, same = delta["firstRecipes"], delta["existingTypes"]
    lines = ["# What changed between two engines", "", "Generated by `tools/profile_coverage.py compare`; do not edit.", "",
             f"From engine {revision(delta['base']['engine'])} with catalogue {revision(delta['base']['catalogue'])}",
             f"to engine {revision(delta['head']['engine'])} with catalogue {revision(delta['head']['catalogue'])}.",
             f"Compared by observation on: {', '.join(delta['comparedPlatforms']) or 'no platform'}.", "",
             f"- Catalogue types: {delta['keys']['base']} and {delta['keys']['head']}; {len(delta['keys']['added'])} added, {len(delta['keys']['removed'])} removed, "
             f"{len(delta['keys']['contractChanged'])} with another contract.",
             f"- Types with their first recipe: {len(first['types'])} ({', '.join(f'{n} {name}' for name, n in first['byModel'].items()) or 'none'}).",
             f"- Types that had one before: {same['count']}; {len(same['recipesAdded'])} recipes added, {len(same['recipesRemoved'])} removed, "
             f"{len(same['options'])} options changed, {len(same['sources'])} cases with another source.",
             f"- No longer proven: {len(delta['noLongerProven'])} rows.", "", "## Types with their first recipe", ""]
    lines += [f"- `{t['type']}`: {', '.join(t['engines'])}" for t in first["types"]] or ["None."]
    lines += ["", "## Options of types that had a recipe before", ""]
    if same["options"]:
        words = {"drawn": "now drawn", "undrawn": "now named as not drawn", "effect": "another effect", "reason": "another reason, same effect"}
        lines += ["| Type | Engine | Option | Change | Before | After |", "| --- " * 6 + "|"]
        lines += [f"| `{o['type']}` | {o['engine']} | `{o['option']}` | {words[o['change']]} | {o['before'] or 'drawn'} | {o['after'] or 'drawn'} |" for o in same["options"]]
    else:
        lines.append("None.")
    changed = [s for s in same["sources"]]
    lines += ["", "## Cases with another source", ""] + ([f"- `{s['type']}` on {s['engine']}: {s['fixture']}" for s in changed] or ["None."])
    grouped = collections.defaultdict(list)
    for r in delta["results"]:
        def say(end: dict) -> str:
            return end["result"] + (f" at {end['stoppedAt']} ({end['code']})" if end["stoppedAt"] else "")
        grouped[(r["type"], r["engine"], r["fixture"], r["platform"], say(r["before"]), say(r["after"]))].append(r["format"])
    groups = collections.defaultdict(list)
    for c in delta["controls"]:
        if c["changed"] or not (c["before"] and c["after"]):
            def told(end: dict | None) -> str:
                if end is None:
                    return "not observed"
                fields = [f"missing `{p}`" for p in end["missingFacts"]] + [f"broken `{p}`" for p in end["brokenRules"]] + [f"omits `{o['path']}`" for o in end["omittedFields"]]
                return end["result"] + (f", {', '.join(fields)}" if fields else "")
            groups[(c["control"]["id"], c["engine"], f"{c['control']['role']} (`{c['fixture']}`)", c["platform"], told(c["before"]), told(c["after"]), ", ".join(c["changed"]))].append(c["format"])
    lines += ["", f"## Cases of control groups with a change ({len(groups)}; {len(delta['controls'])} rows compared)", ""]
    if groups:
        lines += ["| Group | Engine | Case | Platform | Formats | Before | After | What changed |", "| --- " * 8 + "|"]
        lines += [f"| {k[0]} | {k[1]} | {k[2]} | {k[3]} | {', '.join(formats)} | {k[4]} | {k[5]} | {k[6]} |" for k, formats in sorted(groups.items())]
    else:
        lines.append("None.")
    lines += ["", "## Cases with another result", ""]
    if grouped:
        lines += ["| Type | Engine | Fixture | Platform | Formats | Before | After |", "| --- " * 7 + "|"]
        lines += [f"| `{k[0]}` | {k[1]} | {k[2]} | {k[3]} | {', '.join(formats)} | {k[4]} | {k[5]} |" for k, formats in sorted(grouped.items())]
    else:
        lines.append("None.")
    return "\n".join(lines) + "\n"


# MARK: Run

def output_of(*command: str, cwd: Path | None = None) -> str:
    return subprocess.run(command, cwd=cwd, check=True, stdout=subprocess.PIPE, text=True).stdout.strip()


def revision_of(folder: Path) -> dict:
    """The commit, and whether what is built differs from it."""
    changes = output_of("git", "status", "--porcelain", "--", "Sources", "Package.swift", cwd=folder)
    return {"revision": output_of("git", "rev-parse", "HEAD", cwd=folder), "modified": bool(changes)}


def scratch_of(arguments) -> Path:
    return (Path(arguments.scratch) if arguments.scratch else PROBE / ".build").resolve()


def probe_digest() -> str:
    """One digest for the program that observes, whatever checkout it is built against."""
    files = [PROBE / "Package.swift", *sorted((PROBE / "Sources").rglob("*.swift"))]
    return digest("".join(f"{p.relative_to(PROBE).as_posix()} {digest(p.read_bytes())}\n" for p in files).encode())


def packages_of(resolved: Path) -> list[dict]:
    pins = read(resolved)["pins"]
    return sorted(({"identity": p["identity"], "version": p["state"].get("version"), "revision": p["state"]["revision"]} for p in pins), key=lambda p: p["identity"])


def command_run(arguments) -> int:
    engine, out, scratch = Path(arguments.engine).resolve(), Path(arguments.out), scratch_of(arguments)
    out.mkdir(parents=True, exist_ok=True)
    environment = {**os.environ, "COVERAGE_ENGINE": str(engine)}
    if arguments.resolved:
        shutil.copyfile(arguments.resolved, PROBE / "Package.resolved")
    swift = ["swift", "build", "--package-path", str(PROBE), "--scratch-path", str(scratch), "--product", "CoverageProbe"]
    subprocess.run(swift, env=environment, check=True, stdout=sys.stderr)
    binary = Path(subprocess.run([*swift, "--show-bin-path"], env=environment, check=True, stdout=subprocess.PIPE, text=True).stdout.strip()) / "CoverageProbe"
    catalogue = scratch / "checkouts/Swift-Diagram-Catalog"
    if not (catalogue / "VERSION").exists():
        raise CoverageError(f"no checkout of the catalogue in {catalogue}")
    system = f"macOS {host.mac_ver()[0]}" if sys.platform == "darwin" else (host.freedesktop_os_release().get("PRETTY_NAME", "Linux"))
    build = {"record": "build", "engine": revision_of(engine), "catalogue": {"version": (catalogue / "VERSION").read_text().strip(), **revision_of(catalogue)},
             "toolchain": output_of("swift", "--version").splitlines()[0], "system": system, "packages": packages_of(PROBE / "Package.resolved"),
             "fixtures": digest(FIXTURES.read_bytes()), "probe": probe_digest()}
    if arguments.resolved and build["packages"] != packages_of(Path(arguments.resolved)):
        raise CoverageError(f"the build didn't take the packages of {arguments.resolved}")
    if build["catalogue"]["modified"]:
        raise CoverageError("the checkout of the catalogue has local changes")

    first, _, count = arguments.shard.partition("/")
    if not (first.isdigit() and count.isdigit() and 1 <= int(first) <= int(count)):
        raise CoverageError("--shard takes K/N with K from 1 to N")
    # `--jobs` splits this part further: shard K of N is the shards K, K+N, K+2N … of N times jobs.
    parts = [(int(first) + int(count) * job, int(count) * arguments.jobs) for job in range(arguments.jobs)]
    running = []
    for shard, shards in parts:
        partial = out / f".part-{shard}-of-{shards}"
        command = [str(binary), "--fixtures", str(FIXTURES), "--output", str(partial), "--shard", f"{shard}/{shards}", "--render-timeout", str(arguments.render_timeout)]
        for name in ("type", "engine_id", "time_limit"):
            if (value := getattr(arguments, name)) is not None:
                command += ["--engine" if name == "engine_id" else "--" + name.replace("_", "-"), str(value)]
        if arguments.no_render:
            command.append("--no-render")
        running.append((shard, shards, partial, subprocess.Popen(command)))
    status = 0
    for shard, shards, partial, process in running:
        code = process.wait()
        lines = partial.read_text(encoding="utf-8") if partial.exists() else ""
        if not lines:
            raise CoverageError(f"part {shard} of {shards} wrote nothing (exit {code})")
        name = json.loads(lines.splitlines()[0])["platform"]
        (out / f"observations-{name}-{shard:03}-of-{shards:03}.jsonl").write_text(json.dumps(build, sort_keys=True) + "\n" + lines, encoding="utf-8")
        partial.unlink()
        if code:
            print(f"part {shard} of {shards} ended early with exit {code}; what it didn't reach counts as not run", file=sys.stderr)
            status = 3
    if arguments.shard == "1/1":
        arguments.observations, arguments.catalogue = None, None
        return command_export(arguments) or status
    return status


def write_export(out: Path, inventory: Inventory, observations: list[Path], engine: Path, catalogue: Path) -> dict:
    data, volatile = export(inventory, load_observations(observations), revision_of(engine), revision_of(catalogue)["revision"])
    out.mkdir(parents=True, exist_ok=True)
    (out / "coverage.json").write_text(dump(data), encoding="utf-8")
    (out / "coverage.md").write_text(page(data), encoding="utf-8")
    (out / "run.json").write_text(dump(volatile, ("parts", "artwork")), encoding="utf-8")
    print(f"{out / 'coverage.json'}: {data['summary']['types']} types, {len(data['rows'])} rows, sha256 {digest(dump(data).encode())}")
    return data


def command_export(arguments) -> int:
    engine, out = Path(arguments.engine).resolve(), Path(arguments.out)
    catalogue = Path(arguments.catalogue) if arguments.catalogue else scratch_of(arguments) / "checkouts/Swift-Diagram-Catalog"
    if not (catalogue / "VERSION").exists():
        raise CoverageError(f"no catalogue in {catalogue}: run first, or give --catalogue")
    observations = [Path(p) for p in arguments.observations] if arguments.observations else sorted(out.glob("observations-*.jsonl*"))
    write_export(out, Inventory(engine, catalogue), observations, engine, catalogue)
    return 0


def command_check(arguments) -> int:
    found = problems(read(Path(arguments.file)), arguments.require)
    for problem in found[:50]:
        print(problem, file=sys.stderr)
    print(f"{len(found)} problems" if found else "ok")
    return 1 if found else 0


def command_pack(arguments) -> int:
    paths = [Path(p) for p in arguments.observations]
    load_observations(paths)
    Path(arguments.out).write_bytes(pack(paths))
    return 0


def command_extract(arguments) -> int:
    Path(arguments.out).write_text(dump(extract(read(Path(arguments.file)), arguments.type.split(","))), encoding="utf-8")
    return 0


def command_compare(arguments) -> int:
    delta = compare(read(Path(arguments.base)), read(Path(arguments.head)))
    if arguments.out:
        out = Path(arguments.out)
        out.mkdir(parents=True, exist_ok=True)
        (out / "delta.json").write_text(json.dumps(delta, ensure_ascii=False, indent=1, sort_keys=True) + "\n", encoding="utf-8")
        (out / "delta.md").write_text(delta_page(delta), encoding="utf-8")
    else:
        print(delta_page(delta), end="")
    lost = delta["existingTypes"]["recipesRemoved"] or delta["keys"]["removed"] or delta["noLongerProven"]
    if arguments.fail_on_loss and lost:
        print("types, recipes or proven rows were lost", file=sys.stderr)
        return 1
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True)
    for name, action in (("run", command_run), ("export", command_export)):
        command = commands.add_parser(name)
        command.set_defaults(action=action)
        command.add_argument("--out", required=True, help="folder for observations and the export")
        command.add_argument("--engine", default=str(ROOT), help="checkout of Swift-Diagram-Engine to read (default: this one)")
        command.add_argument("--scratch", help="build folder; use one for each checkout")
    commands.choices["export"].add_argument("--catalogue", help="checkout of Swift-Diagram-Catalog (default: the one of the build)")
    commands.choices["export"].add_argument("--observations", nargs="*", help="files to join (default: those in --out)")
    run = commands.choices["run"]
    run.add_argument("--shard", default="1/1", help="K/N: only every Nth case, starting at K")
    run.add_argument("--resolved", help="Package.resolved to build with, to repeat an earlier run")
    run.add_argument("--jobs", type=int, default=1, help="processes at the same time")
    run.add_argument("--type", help="only these types, separated by commas")
    run.add_argument("--engine-id", help="only these engines, separated by commas")
    run.add_argument("--no-render", action="store_true", help="stop before the drawing")
    run.add_argument("--render-timeout", type=int, default=60, help="seconds for one drawing")
    run.add_argument("--time-limit", type=int, help="seconds for one process")
    check = commands.add_parser("check")
    check.set_defaults(action=command_check)
    check.add_argument("file")
    check.add_argument("--require", nargs="*", default=[], choices=PLATFORMS, help="platforms on which every case has to be observed")
    packing = commands.add_parser("pack")
    packing.set_defaults(action=command_pack)
    packing.add_argument("observations", nargs="+", help="files of one revision to put in one")
    packing.add_argument("--out", required=True, help="file to write, ending in .jsonl.xz")
    part = commands.add_parser("extract")
    part.set_defaults(action=command_extract)
    part.add_argument("file")
    part.add_argument("--type", required=True, help="types to keep, separated by commas")
    part.add_argument("--out", required=True, help="file to write")
    comparison = commands.add_parser("compare")
    comparison.set_defaults(action=command_compare)
    comparison.add_argument("base")
    comparison.add_argument("head")
    comparison.add_argument("--out")
    comparison.add_argument("--fail-on-loss", action="store_true")
    arguments = parser.parse_args()
    try:
        return arguments.action(arguments)
    except CoverageError as error:
        print(f"error: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
