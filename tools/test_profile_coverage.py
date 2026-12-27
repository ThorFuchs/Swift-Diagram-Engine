#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Tests of tools/profile_coverage.py with a small catalogue and engine of their own, so they need no checkout and no Swift.

    python3 -m unittest discover -s tools -p "test_profile_coverage.py"
"""
from __future__ import annotations

import copy
import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import profile_coverage as tool

BAR, LINE, SHOWN, NEW = "marks/bar/plain", "marks/line/plain", "marks/line/shown", "marks/line/without-route"
A, B = "a" * 40, "b" * 40


class Bench:
    """A catalogue of four types and an engine with recipes for two of them."""

    def __init__(self, folder: Path):
        self.catalogue, self.engine = folder / "catalogue", folder / "engine"
        types = [BAR, LINE, SHOWN, NEW]
        source = self.catalogue / "Sources/DiagramProfiles/Catalog"
        self.models = [{"id": "marks", "families": [
            {"id": "bar", "profiles": [{"id": "plain", "name": "Bar"}]},
            {"id": "line", "profiles": [{"id": i, "name": i} for i in ("plain", "shown", "without-route")]}]}]
        self.write(source / "taxonomy.json", {"models": self.models})
        self.write(source / "preparations.json", {"preparations": {t: {"kind": "none"} for t in types}})
        self.write(source / "forwards.json", {"forwards": {"marks/bar/old": {"to": BAR}}})
        for t in types:
            self.write(source / "contracts" / f"{t}.json", {"dataSchema": {"type": "array", "items": {"type": "object", "properties": {"value": {}, "note": {}}}}})
        self.write(source / "computations" / f"{LINE}.json", {})
        (self.catalogue / "VERSION").write_text("1.0.0\n")

        resources = self.engine / "Sources/DiagramCatalog/Resources"
        placed = copy.deepcopy(self.models)
        for family in placed[0]["families"]:
            for profile in family["profiles"]:
                profile["candidateEngines"] = ["one"]
        placed.append({"id": "techniques", "families": [{"id": "x", "profiles": [{"id": "y", "candidateEngines": []}]}]})
        self.write(resources / "taxonomy.json", {"models": placed})
        self.write(resources / "engines.json", {"engines": [{"id": "one", "name": "One"}, {"id": "two", "name": "Two"}]})
        self.routes = [{"type": BAR, "engine": "one", "route": "recipe", "examples": 1}, {"type": BAR, "engine": "two", "route": "recipe", "examples": 0},
                       {"type": LINE, "engine": "one", "route": "recipe", "examples": 0}, {"type": SHOWN, "engine": "two", "route": "example", "examples": 3},
                       {"type": "techniques/x/y", "engine": "one", "route": "example", "examples": 1}]
        self.write(resources / "realizations.json", {"realizations": self.routes})
        projection = self.engine / "Sources/DiagramProjection/Resources"
        self.write(projection / "left-out-options.json", [{"type": BAR, "engine": "two", "option": "data/*/note", "effect": "noted", "reason": "No room."}])
        self.write(projection / "known-options.json", {"catalogue": "1.0.0", "types": {t: {"data": [], "data/*/value": [], "data/*/note": []} for t in types}})
        (self.engine / "VERSION").write_text("0.1.0\n")

    @staticmethod
    def write(path: Path, value) -> None:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps(value), encoding="utf-8")

    def inventory(self) -> tool.Inventory:
        return tool.Inventory(self.engine, self.catalogue)


PASSED, SKIPPED = {"state": "passed"}, {"state": "notNeeded"}


def seen(selector: str, engine: str, fixture: str = "example", **changes) -> dict:
    """An observation in which everything worked."""
    outputs = [{"format": f, "step": PASSED, "width": 640, "height": 360, "elements": 4, "text": "searchable", "labelsExpected": 2, "labelsFound": 2, "ink": 0.1,
                "digest": f"{f}-digest"} for f in tool.FORMATS]
    return {"record": "observation", "type": selector, "engine": engine, "fixture": fixture, "fixtureDigest": "1" * 64, "sourceDigest": "2" * 64,
            "contract": PASSED, "preparation": SKIPPED, "selection": PASSED, "projection": PASSED, "backend": PASSED, "suitability": "suitable", "usedEngine": engine,
            "backendVersion": "1", "additive": None, "violations": [], "unresolvedInputs": [], "defaults": [], "omittedOptions": [], "outputs": outputs} | changes


def stopped(selector: str, engine: str, step: str, state: str, code: str, fixture: str = "example", **changes) -> dict:
    """An observation that came as far as `step`."""
    names, later = tool.STEPS[:-1], {"state": "notRun"}
    steps = {name: PASSED if names.index(name) < names.index(step) else {"state": state, "code": code, "message": f"{code}!"} if name == step else later for name in names}
    return seen(selector, engine, fixture, **steps, usedEngine=None, outputs=[{"format": f, "step": later} for f in tool.FORMATS], **changes)


class CoverageTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = Path(folder.name)
        self.bench = Bench(self.folder)
        fixtures = self.folder / "fixtures.json"
        Bench.write(fixtures, {"version": 1, "fixtures": [{"id": "option-note", "type": BAR}]})
        patch = mock.patch.object(tool, "FIXTURES", fixtures)
        patch.start()
        self.addCleanup(patch.stop)
        self.revision = {"revision": A, "modified": False}
        self.all = [seen(BAR, "one"), seen(BAR, "one", "option-note"),
                    seen(BAR, "two"), seen(BAR, "two", "option-note", omittedOptions=[
                        {"option": "data/*/note", "path": "data/0/note", "effect": "noted", "message": "No room.", "engines": ["one"]}]),
                    seen(LINE, "one"), seen(LINE, "one", "computation"),
                    stopped(SHOWN, "two", "selection", "unsupported", "noRecipe")]

    def part(self, name: str, observations: list[dict], platform="macOS", shard=1, shards=1, complete=True, types=None, build=None, backends=None) -> Path:
        build = {"record": "build", "engine": self.revision, "catalogue": {"version": "1.0.0", "revision": B, "modified": False}, "toolchain": "Swift 6.4", "system": "System 1",
                 "packages": [{"identity": "one", "version": "1.0.0", "revision": A}], "fixtures": tool.digest(tool.FIXTURES.read_bytes()), "probe": "3" * 64} | (build or {})
        declared = [{"engine": e, "language": e, "package": e, "platforms": ["macOS"], "formats": ["pdf", "png", "svg"] if e == "one" else ["pdf", "png"], "version": "1", "unavailable": None}
                    for e in ("one", "two")]
        header = {"record": "run", "format": 2, "platform": platform, "architecture": "arm64", "catalogueTypes": types or sorted([BAR, LINE, SHOWN, NEW]),
                  "backends": backends or declared, "labels": 4, "shard": shard, "shards": shards, "renders": True}
        lines = [build, header, *observations] + ([{"record": "end", "observations": len(observations), "seconds": 1.5}] if complete else [])
        path = self.folder / f"{name}.jsonl"
        path.write_text("".join(json.dumps(line) + "\n" for line in lines), encoding="utf-8")
        return path

    def export(self, *paths: Path) -> dict:
        return tool.export(self.bench.inventory(), tool.load_observations(list(paths)), self.revision, B)[0]

    def row(self, data: dict, selector: str, engine: str, fixture="example", platform="macOS", fmt="pdf") -> dict:
        found = [r for r in data["rows"] if (r["type"], r["requestedEngine"], r["fixture"], r["platform"], r["format"]) == (selector, engine, fixture, platform, fmt)]
        self.assertEqual(len(found), 1)
        return found[0]

    def refused(self, text: str, *paths: Path) -> None:
        with self.assertRaisesRegex(tool.CoverageError, text):
            self.export(*paths)

    # Control groups

    ADDITIVE = {"code": "additivityUnconfirmed", "path": "qualifications.additive", "message": "Nobody said it."}
    DENIED = {"code": "notAdditive", "path": "qualifications.additive", "message": "They aren't."}

    def group(self, **changes) -> None:
        """A second fixture file with one group about additivity. `changes` replaces its parts."""
        fixtures = [{"id": "yes", "type": LINE, "set": {tool.ADDITIVE: True}, "basis": "Each item is counted once."}, {"id": "no", "type": LINE, "set": {tool.ADDITIVE: False}}]
        control = {"id": "sum/line", "type": LINE, "input": "qualifications.additive", "judgement": "The parts exclude each other.",
                   "cases": [{"fixture": "example", "role": "original"}, {"fixture": "yes", "role": "positive"}, {"fixture": "no", "role": "negative"}]}
        Bench.write(tool.FIXTURES, {"version": 2, "fixtures": changes.pop("fixtures", fixtures), "controls": changes.pop("controls", [control | changes])})

    def grouped(self, **changes) -> list[dict]:
        """What a sound engine does with the cases of that group."""
        cases = {"example": seen(LINE, "one", suitability="needsInformation", unresolvedInputs=[self.ADDITIVE]), "yes": seen(LINE, "one", "yes", additive=True),
                 "no": stopped(LINE, "one", "contract", "refused", "semanticViolations", "no", additive=False, violations=[self.DENIED], sourceDigest=None)} | changes
        return [seen(BAR, "one"), seen(BAR, "two"), seen(LINE, "one", "computation"), stopped(SHOWN, "two", "selection", "unsupported", "noRecipe"), *cases.values()]

    def test_the_cases_of_a_group_are_linked(self):
        self.group()
        data = self.export(self.part("all", self.grouped()))
        self.assertEqual(tool.problems(data, ["macOS"]), [])
        yes = self.row(data, LINE, "one", "yes")
        self.assertEqual((yes["control"], yes["qualifications"]), ({"id": "sum/line", "role": "positive"}, {"additive": True, "basis": "Each item is counted once."}))
        self.assertIsNone(self.row(data, BAR, "one")["control"])
        route = data["controls"][0]["routes"][0]
        self.assertEqual([(o["role"], o["results"]["pdf"], o["missingFacts"], o["brokenRules"]) for o in route["outcomes"]],
                         [("original", "proven", ["qualifications.additive"], []), ("positive", "proven", [], []), ("negative", "refused", [], ["qualifications.additive"])])
        self.assertEqual(route["changes"], [{"from": "example", "to": "yes", "source": False, "png": False, "svg": False}, {"from": "example", "to": "no", "source": None, "png": None, "svg": None}])

    def test_a_sum_needs_a_reason(self):
        self.group(fixtures=[{"id": "yes", "type": LINE, "set": {tool.ADDITIVE: True}}, {"id": "no", "type": LINE, "set": {}}])
        self.refused("without a basis: yes of marks/line/plain")

    def test_a_group_is_complete_and_current(self):
        two = [{"fixture": "example", "role": "original"}, {"fixture": "yes", "role": "positive"}]
        self.group(cases=two)
        self.refused("sum/line has no case for negative")
        self.group(cases=[*two, {"fixture": "gone", "role": "negative"}])
        self.refused("cases that don't exist: gone")
        self.group(cases=[*two, {"fixture": "yes", "role": "negative"}])
        self.refused("cases in control groups more than once")

    def test_a_case_that_ran_with_another_fact_is_an_error(self):
        self.group()
        self.refused("ran with additive None, the case says True", self.part("all", self.grouped(yes=seen(LINE, "one", "yes"))))

    def test_facts_that_change_nothing_fail_the_check(self):
        self.group()
        drawn = self.export(self.part("drawn", self.grouped(no=seen(LINE, "one", "no", additive=False))))
        self.assertTrue(any("goes on although" in p for p in tool.problems(drawn)))
        silent = self.export(self.part("silent", self.grouped(example=seen(LINE, "one"))))
        self.assertTrue(any("nobody asks for qualifications.additive" in p for p in tool.problems(silent)))
        asking = self.export(self.part("asking", self.grouped(yes=seen(LINE, "one", "yes", additive=True, unresolvedInputs=[self.ADDITIVE]))))
        self.assertTrue(any("still asks" in p for p in tool.problems(asking)))

    def test_a_group_changed_by_hand_fails_the_check(self):
        self.group()
        sound = self.export(self.part("all", self.grouped()))
        def broken(change) -> str:
            data = copy.deepcopy(sound)
            change(data)
            return " ".join(tool.problems(data))
        self.assertIn("belongs to None", broken(lambda d: self.row(d, LINE, "one", "yes").update(control=None)))
        self.assertIn("other qualifications", broken(lambda d: self.row(d, LINE, "one", "yes").update(qualifications={"additive": True, "basis": "Because."})))
        self.assertIn("without a basis", broken(lambda d: self.row(d, BAR, "one").update(qualifications={"additive": True, "basis": None})))
        self.assertIn("is there twice", broken(lambda d: d["controls"].append(d["controls"][0])))
        self.assertIn("its routes are not", broken(lambda d: d["controls"][0].update(routes=[])))
        self.assertIn("no rows of no on one", broken(lambda d: d.update(rows=[r for r in d["rows"] if r["fixture"] != "no"])))

    def test_a_comparison_has_every_case_of_a_group(self):
        self.group()
        omitted = [{"option": "data/*/note", "path": "data[0].note", "effect": "noted", "message": "No room.", "engines": []}]
        base = self.export(self.part("base", self.grouped(yes=seen(LINE, "one", "yes", additive=True, omittedOptions=omitted, sourceDigest="4" * 64))))
        delta = tool.compare(base, self.export(self.part("head", self.grouped())))
        self.assertEqual(len(delta["controls"]), 9)
        changed = [c for c in delta["controls"] if c["changed"]]
        self.assertEqual({(c["fixture"], tuple(c["changed"])) for c in changed}, {("yes", ("omittedFields", "sourceDigest"))})
        self.assertEqual((changed[0]["qualifications"]["basis"], changed[0]["before"]["build"], changed[0]["before"]["omittedFields"][0]["path"]), ("Each item is counted once.", A, "data[0].note"))
        self.assertIn("omits `data[0].note`", tool.delta_page(delta))

    # The denominator

    def test_every_type_has_one_profile_with_or_without_a_route(self):
        data = self.export(self.part("all", self.all))
        self.assertEqual([p["type"] for p in data["profiles"]], sorted([BAR, LINE, SHOWN, NEW]))
        self.assertEqual({p["type"]: p["route"] for p in data["profiles"]}, {BAR: "recipe", LINE: "recipe", SHOWN: "exampleOnly", NEW: "none"})
        self.assertEqual(data["outsideCatalogue"], ["techniques/x/y"])
        self.assertEqual(tool.problems(data, ["macOS"]), [])

    def test_a_former_key_is_named_and_not_counted(self):
        bar = next(p for p in self.export()["profiles"] if p["type"] == BAR)
        self.assertEqual(bar["formerKeys"], ["marks/bar/old"])

    def test_each_combination_has_one_row(self):
        # Seven cases, three formats, four platforms.
        self.assertEqual(len(self.export()["rows"]), 7 * 3 * 4)

    def test_a_type_twice_is_an_error(self):
        self.bench.models[0]["families"][0]["profiles"] *= 2
        Bench.write(self.bench.catalogue / "Sources/DiagramProfiles/Catalog/taxonomy.json", {"models": self.bench.models})
        self.refused("more than once: marks/bar/plain")

    def test_a_type_without_a_contract_is_an_error(self):
        (self.bench.catalogue / "Sources/DiagramProfiles/Catalog/contracts" / f"{NEW}.json").unlink()
        self.refused("without a contract")

    def test_a_route_of_an_unknown_type_is_an_error(self):
        Bench.write(self.bench.engine / "Sources/DiagramCatalog/Resources/realizations.json", {"realizations": [{"type": "marks/bar/old", "engine": "one", "route": "recipe", "examples": 0}]})
        self.refused("unknown types")

    def test_two_routes_for_the_same_engine_are_an_error(self):
        Bench.write(self.bench.engine / "Sources/DiagramCatalog/Resources/realizations.json", {"realizations": self.bench.routes + self.bench.routes[:1]})
        self.refused("routes more than once")

    # Evidence

    def test_only_a_decoded_drawing_of_the_requested_engine_is_proof(self):
        data = self.export(self.part("all", self.all))
        row = self.row(data, BAR, "one")
        self.assertEqual((row["result"], row["usedEngine"], row["drawing"]["labelsFound"], row["evidence"]["run"]), ("proven", "one", 2, "macOS"))
        self.assertEqual(self.row(data, SHOWN, "two")["result"], "unsupported")
        self.assertEqual(self.row(data, SHOWN, "two")["code"], "noRecipe")

    def test_nobody_ran_it_is_no_result(self):
        data = self.export(self.part("all", self.all))
        row = self.row(data, BAR, "one", platform="iOS")
        self.assertEqual((row["result"], row["code"], row["evidence"]), ("unsupported", "unsupportedPlatform", None))
        backends = [{"engine": "one", "language": "one", "package": "one", "platforms": ["iOS", "macOS"], "formats": ["pdf"], "version": "1", "unavailable": None}]
        data = self.export(self.part("all", self.all, backends=backends))
        self.assertEqual(self.row(data, BAR, "one", platform="iOS")["result"], "notRun")
        self.assertEqual(self.row(data, BAR, "one", platform="iOS", fmt="svg")["code"], "formatNotOffered")

    def test_a_drawing_of_another_engine_never_counts(self):
        self.all[0] = seen(BAR, "one", usedEngine="two")
        self.refused("proven by two", self.part("all", self.all))

    def test_a_reported_wrong_engine_fails_the_check(self):
        self.all[0] = seen(BAR, "one", usedEngine="two", projection={"state": "failed", "code": "wrongEngine", "message": "asked for one, got two"})
        data = self.export(self.part("all", self.all))
        self.assertEqual(self.row(data, BAR, "one")["usedEngine"], "two")
        self.assertIn("wrongEngine", " ".join(tool.problems(data)))

    def test_a_missing_backend_says_why(self):
        self.all[0] = stopped(BAR, "one", "backend", "blocked", "notLinked")
        data = self.export(self.part("all", self.all))
        row = self.row(data, BAR, "one")
        self.assertEqual((row["result"], row["stoppedAt"], row["code"], row["message"]), ("blocked", "backend", "notLinked", "notLinked!"))
        self.assertEqual(tool.problems(data), [])

    def test_a_lost_option_fails_the_check(self):
        self.all[1] = stopped(BAR, "one", "projection", "failed", "optionLost", "option-note")
        self.assertIn("optionLost", " ".join(tool.problems(self.export(self.part("all", self.all)))))

    def test_a_refused_option_can_not_be_projected(self):
        self.all[3]["omittedOptions"][0]["effect"] = "refused"
        self.assertIn("although an option is refused", " ".join(tool.problems(self.export(self.part("all", self.all)))))

    def test_an_option_without_words_counts_for_the_route(self):
        bar = next(p for p in self.export()["profiles"] if p["type"] == BAR)
        self.assertEqual([r["undrawnOptions"] for r in bar["routes"]], [[], [{"option": "data/*/note", "effect": "noted", "reason": "No room."}]])

    def test_a_member_newer_than_the_recipes_counts_as_refused(self):
        path = self.bench.engine / "Sources/DiagramProjection/Resources/known-options.json"
        known = tool.read(path)
        del known["types"][BAR]["data/*/note"]
        Bench.write(path, known)
        bar = next(p for p in self.export()["profiles"] if p["type"] == BAR)
        self.assertEqual([o["option"] for o in bar["routes"][0]["undrawnOptions"] if o["effect"] == "refused"], ["data/*/note"])

    def test_poor_output_fails_the_check(self):
        self.all[0]["outputs"][1]["step"] = {"state": "failed", "code": "blank", "message": "nothing drawn"}
        data = self.export(self.part("all", self.all))
        self.assertEqual([self.row(data, BAR, "one", fmt=f)["result"] for f in tool.FORMATS], ["proven", "failed", "proven"])
        self.assertIn("blank", " ".join(tool.problems(data)))

    # Runs

    def test_shards_and_their_order_make_no_difference(self):
        one = tool.dump(self.export(self.part("all", self.all)))
        parts = [self.part(f"part-{n}", self.all[n - 1::3], shard=n, shards=3) for n in (3, 1, 2)]
        self.assertEqual(tool.dump(self.export(*parts)), one)

    def test_a_packed_run_gives_the_same_export(self):
        parts = [self.part(f"part-{n}", self.all[n - 1::2], shard=n, shards=2) for n in (1, 2)]
        packed = self.folder / "run.jsonl.xz"
        packed.write_bytes(tool.pack(parts))
        self.assertEqual(tool.dump(self.export(packed)), tool.dump(self.export(*parts)))
        self.refused("was observed before", packed, parts[0])

    def test_the_same_case_twice_is_an_error(self):
        self.refused("was observed before", self.part("one", self.all), self.part("two", self.all[:1]))

    def test_a_case_that_nothing_declares_is_an_error(self):
        self.refused("nothing declares", self.part("all", self.all + [seen(NEW, "one")]))

    def test_other_types_in_the_run_are_an_error(self):
        self.refused("other types", self.part("all", self.all, types=[BAR]))

    def test_another_revision_is_an_error(self):
        self.refused("the sources are", self.part("all", self.all, build={"engine": {"revision": B, "modified": False}}))
        self.refused("read the catalogue at", self.part("all", self.all, build={"catalogue": {"version": "1.0.0", "revision": A, "modified": False}}))

    def test_parts_of_different_builds_are_an_error(self):
        self.refused("another build", self.part("one", self.all[:3]), self.part("two", self.all[3:], build={"toolchain": "Swift 6.5"}))

    def test_a_stopped_run_is_incomplete_and_the_rest_not_run(self):
        path = self.part("all", self.all[:2], complete=False)
        path.write_text(path.read_text() + '{"record": "obse', encoding="utf-8")
        data = self.export(path)
        self.assertEqual(self.row(data, LINE, "one")["result"], "notRun")
        self.assertEqual(tool.problems(data), [])
        self.assertIn("macOS: 2 of 7 cases observed", tool.problems(data, ["macOS"]))
        self.assertIn("no run on linux", tool.problems(data, ["linux"]))

    def test_times_and_artwork_stay_out_of_the_export(self):
        data, volatile = tool.export(self.bench.inventory(), tool.load_observations([self.part("all", self.all)]), self.revision, B)
        text = tool.dump(data)
        self.assertNotIn("pdf-digest", text)
        self.assertNotIn("seconds", text)
        self.assertEqual(volatile["parts"][0]["seconds"], 1.5)
        self.assertEqual(volatile["artwork"][0]["digest"], "pdf-digest")

    # Check

    def test_the_check_finds_what_was_changed_by_hand(self):
        good = self.export(self.part("all", self.all))
        def after(change) -> str:
            data = copy.deepcopy(good)
            change(data)
            return " ".join(tool.problems(data))
        self.assertIn("more than one profile", after(lambda d: d["profiles"].insert(0, d["profiles"][0])))
        self.assertIn("more than one row", after(lambda d: d["rows"].insert(0, d["rows"][0])))
        self.assertIn("no row for", after(lambda d: d["rows"].pop(0)))
        self.assertIn("the index", after(lambda d: d["profiles"].pop()))
        self.assertIn("schema", after(lambda d: d["rows"][0].pop("steps")))
        self.assertIn("schema", after(lambda d: d.update(version=3)))
        proven = next(i for i, r in enumerate(good["rows"]) if r["result"] == "proven")
        self.assertIn("without a drawing of the requested engine", after(lambda d: d["rows"][proven].update(usedEngine="two")))
        self.assertIn("without a drawing of the requested engine", after(lambda d: d["rows"][proven]["steps"].update(output="failed")))
        unsupported = next(i for i, r in enumerate(good["rows"]) if r["result"] == "unsupported")
        self.assertIn("without a reason", after(lambda d: d["rows"][unsupported].update(code=None)))

    def test_an_extract_holds_together(self):
        part = tool.extract(self.export(self.part("all", self.all)), [BAR, NEW])
        self.assertEqual(tool.problems(part, ["macOS"]), [])
        self.assertEqual((part["summary"]["types"], part["summary"]["withoutRoute"], part["runs"][0]["cases"]), (2, 1, 4))
        with self.assertRaisesRegex(tool.CoverageError, "no profile"):
            tool.extract(part, [LINE])

    # Compare

    def test_a_first_recipe_and_a_changed_option_are_told_apart(self):
        base = self.export(self.part("all", self.all))
        self.bench.routes.append({"type": NEW, "engine": "two", "route": "recipe", "examples": 0})
        Bench.write(self.bench.engine / "Sources/DiagramCatalog/Resources/realizations.json", {"realizations": self.bench.routes})
        Bench.write(self.bench.engine / "Sources/DiagramProjection/Resources/left-out-options.json", [])
        delta = tool.compare(base, self.export(self.part("all", self.all + [seen(NEW, "two")])))
        self.assertEqual(delta["firstRecipes"]["types"], [{"type": NEW, "engines": ["two"]}])
        self.assertEqual(delta["existingTypes"]["options"],
                         [{"type": BAR, "engine": "two", "option": "data/*/note", "change": "drawn", "before": "noted", "after": None}])
        self.assertEqual((delta["existingTypes"]["count"], delta["existingTypes"]["recipesAdded"], delta["noLongerProven"]), (2, [], []))

    def test_a_removed_recipe_and_a_lost_proof_fail_the_comparison(self):
        base, head = self.folder / "base.json", self.folder / "head.json"
        base.write_text(tool.dump(self.export(self.part("all", self.all))))
        lost = [o for o in self.all if (o["type"], o["engine"]) != (BAR, "two")]
        lost[0] = stopped(BAR, "one", "backend", "failed", "backendFailure")
        Bench.write(self.bench.engine / "Sources/DiagramCatalog/Resources/realizations.json", {"realizations": [r for r in self.bench.routes if (r["type"], r["engine"]) != (BAR, "two")]})
        head.write_text(tool.dump(self.export(self.part("all", lost))))
        delta = tool.compare(tool.read(base), tool.read(head))
        self.assertEqual(delta["existingTypes"]["recipesRemoved"], [{"type": BAR, "engine": "two"}])
        self.assertEqual({r["format"] for r in delta["noLongerProven"]}, set(tool.FORMATS))
        with mock.patch.object(sys, "argv", ["profile_coverage.py", "compare", str(base), str(head), "--out", str(self.folder / "delta"), "--fail-on-loss"]), mock.patch("sys.stderr"):
            self.assertEqual(tool.main(), 1)


if __name__ == "__main__":
    unittest.main()
