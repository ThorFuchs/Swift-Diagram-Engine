#!/usr/bin/env python3
"""Tests of the documentation site's release decisions, template and checks.

    python3 Scripts/Docs/test_docs_site.py

Adapted from Scripts/Docs/test_docs_site.py of Swift Math Engine (Apache-2.0).
"""
import importlib.util
import json
import os
import shutil
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))


def load(name, file):
    spec = importlib.util.spec_from_file_location(name, os.path.join(HERE, file))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


resolve = load('resolve_release', 'resolve-release.py')


def release(tag, draft=False, prerelease=False, assets=()):
    return {'tag_name': tag, 'draft': draft, 'prerelease': prerelease,
            'html_url': f'https://github.com/o/r/releases/tag/{tag}', 'published_at': '2026-12-18T14:28:30Z',
            'assets': [{'name': a, 'browser_download_url': f'https://example.invalid/{a}'} for a in assets]}


RELEASES = [release('1.1.0-rc.1', prerelease=True), release('1.0.1', assets=['Gallery.dmg']), release('1.0.0'),
            release('1.0.0-rc.3', prerelease=True), release('2.0.0', draft=True)]
SHAS = {'1.0.1': 'a' * 40, '1.0.0': 'b' * 40, '1.1.0': 'c' * 40}


def published(tag, **flags):
    return {'action': 'published', 'release': release(tag, **flags)}


class ReleaseDecisions(unittest.TestCase):
    def decide(self, name, event, ref='refs/tags/x', releases=RELEASES):
        return resolve.decide(name, event, ref, 'main', releases, SHAS.__getitem__)

    def test_newest_stable_release_is_published(self):
        plan = self.decide('release', published('1.0.1'))
        self.assertEqual((plan['deploy'], plan['mode'], plan['tag'], plan['sha']), (True, 'release', '1.0.1', 'a' * 40))
        self.assertEqual(plan['assets'][0]['name'], 'Gallery.dmg')

    def test_older_tag_is_not_published(self):
        with self.assertRaisesRegex(resolve.Rejected, 'not the newest stable release'):
            self.decide('release', published('1.0.0'))

    def test_prerelease_and_draft_are_not_published(self):
        with self.assertRaisesRegex(resolve.Rejected, 'prerelease'):
            self.decide('release', published('1.1.0-rc.1', prerelease=True))
        with self.assertRaisesRegex(resolve.Rejected, 'draft'):
            self.decide('release', published('2.0.0', draft=True))

    def test_prerelease_version_without_flag_is_not_published(self):
        with self.assertRaisesRegex(resolve.Rejected, 'not a stable version'):
            self.decide('release', published('1.1.0-rc.1'))

    def test_edited_release_is_not_published(self):
        with self.assertRaisesRegex(resolve.Rejected, 'not published'):
            self.decide('release', {'action': 'edited', 'release': release('1.0.1')})

    def test_rejections_of_releases_do_not_fail_the_run(self):
        try:
            self.decide('release', published('1.0.0'))
        except resolve.Rejected as rejected:
            self.assertFalse(rejected.fatal)

    def test_manual_rebuild_resolves_current_stable_release(self):
        plan = self.decide('workflow_dispatch', {}, ref='refs/heads/main')
        self.assertEqual((plan['deploy'], plan['tag'], plan['sha']), (True, '1.0.1', 'a' * 40))

    def test_manual_rebuild_from_other_ref_fails(self):
        for ref in ('refs/heads/feature', 'refs/tags/1.0.0'):
            with self.assertRaises(resolve.Rejected) as context:
                self.decide('workflow_dispatch', {}, ref=ref)
            self.assertTrue(context.exception.fatal)

    def test_manual_rebuild_without_stable_release_fails(self):
        with self.assertRaisesRegex(resolve.Rejected, 'no stable release'):
            self.decide('workflow_dispatch', {}, ref='refs/heads/main', releases=[release('1.0.0-rc.1', prerelease=True)])

    def test_pull_request_is_a_preview(self):
        event = {'pull_request': {'number': 7, 'head': {'sha': 'd' * 40}}}
        plan = self.decide('pull_request', event)
        self.assertEqual((plan['build'], plan['deploy'], plan['mode'], plan['sha']), (True, False, 'preview', 'd' * 40))

    def test_highest_version_wins_over_list_order(self):
        newer = [release('1.0.10'), release('1.0.9'), release('1.0.2')]
        self.assertEqual(resolve.latest_stable(newer)['tag_name'], '1.0.10')

    def test_recheck_refuses_stale_builds(self):
        resolve.recheck('1.0.1', 'a' * 40, RELEASES, SHAS.__getitem__)
        with self.assertRaisesRegex(resolve.Rejected, 'no longer the newest'):
            resolve.recheck('1.0.1', 'a' * 40, RELEASES + [release('1.1.0')], SHAS.__getitem__)
        with self.assertRaisesRegex(resolve.Rejected, 'moved'):
            resolve.recheck('1.0.1', 'e' * 40, RELEASES, SHAS.__getitem__)


if __name__ == '__main__':
    unittest.main(verbosity=2)
