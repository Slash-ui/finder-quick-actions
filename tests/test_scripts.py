"""Tests for the scripts. Run: python3 -m unittest discover -s tests"""
import os
import plistlib
import re
import subprocess
import sys
import tempfile
import unittest
import zipfile
from datetime import date
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))

import commits  # noqa: E402
import qa  # noqa: E402
import release  # noqa: E402
import website  # noqa: E402

GOOD = "#!/bin/bash\nset -euo pipefail\n"
META = '{"name": "Demo", "description": "Does a thing.", "accepts": ["public.item"]}'


class Validate(unittest.TestCase):
    def problems(self, script=GOOD, meta=META, slug="demo"):
        with tempfile.TemporaryDirectory() as work:
            folder = Path(work) / slug
            folder.mkdir()
            (folder / "run.sh").write_text(script)
            (folder / "test.sh").write_text("#!/bin/bash\n")
            (folder / "action.json").write_text(meta)
            return qa.check(folder)

    def test_good_action(self):
        self.assertEqual(self.problems(), [])

    def test_forbidden_commands(self):
        for line in ('eval "$1"', "bash -c \"$1\"", "sudo ls", "curl https://example.com", "rm -rf x",
                     "rm -fr x", "echo x | base64 -D", "xattr -d com.apple.quarantine x"):
            with self.subTest(line=line):
                self.assertEqual(len(self.problems(GOOD + line + "\n")), 1)

    def test_comments_are_not_code(self):
        self.assertEqual(self.problems(GOOD + "# never use eval\n"), [])

    def test_bad_metadata(self):
        for meta in ("[]", "{", META.replace("Demo", "../Demo"), META.replace('["public.item"]', "[]"),
                     META.replace('"name"', '"title"')):
            with self.subTest(meta=meta):
                self.assertTrue(self.problems(meta=meta))

    def test_script_rules_and_slug(self):
        self.assertTrue(self.problems("#!/bin/zsh\nset -euo pipefail\n"))
        self.assertTrue(self.problems("#!/bin/bash\n"))
        self.assertTrue(self.problems(slug="Bad_Name"))


class Bundle(unittest.TestCase):
    def test_logo_notice_is_everywhere_the_licence_is(self):
        for name in ("LICENSE", "README.md", "docs/user-guide.md", "site/index.html"):
            text = " ".join((ROOT / name).read_text("utf-8").split())
            self.assertIn("belongs to Slash UI Pte Ltd (UEN 202601423D)", text, name)
            self.assertIn("not for public use", text, name)

    def test_readme_lists_every_action(self):
        readme = (ROOT / "README.md").read_text("utf-8")
        for folder, meta in qa.load([]):
            self.assertIn(f"[{meta['name']}](actions/{folder.name}/run.sh)", readme)

    def test_script_survives_the_build_and_builds_repeat(self):
        folder = ROOT / "actions/copy-path"
        with tempfile.TemporaryDirectory() as work:
            first = qa.build(qa.load(["copy-path"]), Path(work))[0]
            data = (first / "Contents/document.wflow").read_bytes()
            step = plistlib.loads(data)["actions"][0]["action"]["ActionParameters"]
            self.assertEqual(step["COMMAND_STRING"], (folder / "run.sh").read_text())
            second = qa.build(qa.load(["copy-path"]), Path(work))[0]
            self.assertEqual(data, (second / "Contents/document.wflow").read_bytes())

    def test_packages_hold_everything_and_repeat(self):
        actions = qa.load([])
        with tempfile.TemporaryDirectory() as work:
            out = Path(work) / "release"
            first = {p.name: p.read_bytes() for p in qa.package(actions, out)}
            self.assertEqual(first, {p.name: p.read_bytes() for p in qa.package(actions, out)})
            self.assertEqual(len(first), len(actions) + 2)
            everything = next(out.glob("finder-quick-actions-*.zip"))
            with zipfile.ZipFile(everything) as archive:
                names = archive.namelist()
                readme = archive.read(f"{everything.stem}/README.md").decode()
            for name in ["LICENSE"] + [f"{meta['name']}.workflow/Contents/{part}" for _, meta in actions
                                       for part in ("Info.plist", "document.wflow")]:
                self.assertIn(f"{everything.stem}/{name}", names)
            self.assertNotIn("{{", readme)
            for folder, _ in actions:
                self.assertIn(f"{folder.name}-", readme)

    def test_install_never_replaces_someone_elses_action(self):
        with tempfile.TemporaryDirectory() as work:
            env = {**os.environ, "QA_SERVICES_DIR": work}

            def call(command):
                return subprocess.run([sys.executable, str(ROOT / "scripts/qa.py"), command, "copy-path"],
                                      env=env, capture_output=True, text=True)

            plist = Path(work) / "Copy Path.workflow/Contents/Info.plist"
            plist.parent.mkdir(parents=True)
            plist.write_bytes(plistlib.dumps({"mine": True}))
            self.assertEqual(call("install").returncode, 1)
            self.assertEqual(call("uninstall").returncode, 0)
            self.assertEqual(plistlib.loads(plist.read_bytes()), {"mine": True})

            plist.unlink()
            plist.parent.rmdir()
            plist.parent.parent.rmdir()
            self.assertEqual(call("install").returncode, 0)
            self.assertEqual(call("install").returncode, 0)  # updating our own is fine
            self.assertTrue(plist.exists())
            self.assertEqual(call("uninstall").returncode, 0)
            self.assertEqual(os.listdir(work), [])


class Website(unittest.TestCase):
    def test_page_is_complete_and_loads_nothing_from_elsewhere(self):
        with tempfile.TemporaryDirectory() as work:
            out = Path(work) / "site"
            website.build(out)
            page = (out / "index.html").read_text("utf-8")
            style = (out / "style.css").read_text("utf-8")
            self.assertNotIn("{{", page)
            self.assertNotIn("<script", page)
            for anchor in re.findall(r'href="#([^"]+)"', page):
                self.assertIn(f'id="{anchor}"', page)
            local = re.findall(r'(?:src|href|poster)="((?!https:|#)[^"]+)"', page) + re.findall(r"url\(([^)]+)\)", style)
            for name in local:
                self.assertTrue((out / name).is_file(), name)
            for source in re.findall(r'src="([^"]+)"', page):
                self.assertFalse(source.startswith("http"), source)

    def test_every_recording_has_its_picture_and_shows_on_the_card(self):
        for video in (ROOT / "site/demos").glob("*.mp4"):
            self.assertTrue(video.with_suffix(".jpg").is_file(), video.name)
            self.assertIn(f'src="demos/{video.name}"', website.demo(video.stem, "Demo"))
        self.assertEqual(website.demo("no-such-action", "Demo"), "")

    def test_page_and_release_link_to_every_package(self):
        actions = qa.load([])
        with tempfile.TemporaryDirectory() as work:
            packages = [p.name for p in qa.package(actions, Path(work) / "release")]
        version = (ROOT / "VERSION").read_text("utf-8").strip()
        page = website.page(actions, version)
        with tempfile.TemporaryDirectory() as work:
            changelog = Path(work) / "CHANGELOG.md"
            changelog.write_text(f"# Changelog\n\n## [{version}] - today\n\n- a thing\n", "utf-8")
            with mock.patch.object(release, "CHANGELOG", changelog):
                notes = release.notes(version)
        self.assertIn(release.SITE_URL, notes)
        guide = qa.guide(actions, version)
        for name in packages:
            self.assertIn(qa.download_url(version, name), guide)
            self.assertIn(qa.download_url(version, name), page)
            self.assertIn(qa.download_url(version, name), notes)


@unittest.skipUnless(os.environ.get("QA_AUTOMATOR"), "set QA_AUTOMATOR=1 to run a bundle in Automator")
class Automator(unittest.TestCase):
    def test_automator_passes_files_as_arguments(self):
        with tempfile.TemporaryDirectory() as work:
            action = Path(work) / "demo"
            action.mkdir()
            (action / "run.sh").write_text(GOOD + 'printf "%s" "$1" > "$1.seen"\n')
            bundle = qa.build([(action, {"name": "Demo", "accepts": ["public.item"]})], Path(work))[0]
            target = Path(work) / "a $(id) file.txt"
            target.touch()
            subprocess.run(["automator", "-i", str(target), str(bundle)], check=True,
                           capture_output=True, timeout=60)
            self.assertEqual(Path(f"{target}.seen").read_text(), str(target))


class Commits(unittest.TestCase):
    def test_good_messages(self):
        for message in ("feat(copy-path): add an action", "fix!: drop macOS 12\n\nWhy.", "docs: README links",
                        "chore: thank Claude Dupont\n\nCo-authored-by: Claude Dupont <c@example.com>"):
            with self.subTest(message=message):
                self.assertEqual(commits.check_message(message), [])

    def test_bad_messages(self):
        for message in ("", "Add thing", "feat: Add thing", "feat: add thing.", "feature: add", "feat: " + "x" * 70,
                        "feat: x\nno blank line",
                        "feat: x\n\nCo-Authored-By: Claude Opus 5 <noreply@anthropic.com>",
                        "feat: x\n\nCo-authored-by: Claude <bot@example.com>",
                        "feat: x\n\nGenerated with [Claude Code](https://claude.com/claude-code)"):
            with self.subTest(message=message):
                self.assertTrue(commits.check_message(message))

    def test_identity(self):
        person = "Sam Tan <sam@example.com>"
        self.assertEqual(commits.check_identity(person, ""), [])
        self.assertEqual(commits.check_identity(person, person), [])
        self.assertTrue(commits.check_identity(person, "Someone Else <else@example.com>"))
        for tool in ("Claude <noreply@anthropic.com>", "claude <x@example.com>", "Claude Code <x@example.com>"):
            self.assertTrue(commits.check_identity(tool, ""))


class Release(unittest.TestCase):
    def test_semver(self):
        for current, messages, expected in (
            ("0.0.0", ["feat: a", "fix: b"], "0.1.0"),
            ("0.3.1", ["feat!: a"], "0.4.0"),
            ("1.2.3", ["fix: a", "docs: b"], "1.2.4"),
            ("1.2.3", ["feat: a"], "1.3.0"),
            ("1.2.3", ["fix: a\n\nBREAKING CHANGE: gone"], "2.0.0"),
            ("1.2.3", ["docs: a", "ci: b"], None),
        ):
            with self.subTest(current=current, messages=messages):
                self.assertEqual(release.next_version(current, messages)[0], expected)

    def test_changelog_round_trip(self):
        text = "# Changelog\n\nIntro.\n"
        for version in ("0.1.0", "0.2.0"):
            entry = release.render(version, {"Features": [f"thing {version}"]}, date(2026, 12, 4))
            text = release.add_entry(text, entry)
        self.assertLess(text.index("[0.2.0] - 4 December 2026"), text.index("[0.1.0]"))
        self.assertEqual(release.section(text, "0.2.0"), "### Features\n\n- thing 0.2.0")
        self.assertEqual(release.section(text, "0.1.0"), "### Features\n\n- thing 0.1.0")


if __name__ == "__main__":
    unittest.main()
