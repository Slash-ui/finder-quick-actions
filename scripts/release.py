#!/usr/bin/env python3
"""Cut a release. Version numbers follow semver, worked out from the commits.

    scripts/release.py            show the next version and notes; changes nothing
    scripts/release.py cut        make release/X.Y.Z, push it, open a pull request
    scripts/release.py tag        after the merge: sign and push the vX.Y.Z tag
    scripts/release.py notes X.Y.Z    print the release page: downloads, changes, user guide

Breaking changes bump MAJOR (MINOR while on 0.x), feat bumps MINOR, and fix,
perf and revert bump PATCH. Other commit types release nothing by themselves.
"""
import re
import subprocess
import sys
from datetime import date
from pathlib import Path

import qa
from commits import SUBJECT

ROOT = Path(__file__).resolve().parent.parent
VERSION = ROOT / "VERSION"
CHANGELOG = ROOT / "CHANGELOG.md"
SITE_URL = "https://slash-ui.github.io/finder-quick-actions/"
BREAKING = re.compile(r"^BREAKING[ -]CHANGE: (.+)", re.M)


def run(*args):
    return subprocess.run(args, check=True, capture_output=True, text=True, cwd=ROOT).stdout.strip()


def parse(version):
    if not re.fullmatch(r"(0|[1-9]\d*)(\.(0|[1-9]\d*)){2}", version):
        sys.exit(f"error: '{version}' is not a version like 1.4.0")
    return tuple(int(part) for part in version.split("."))


def next_version(current, messages):
    """Return (version, notes by heading), or (None, {}) if nothing to release."""
    groups = {"Breaking changes": [], "Features": [], "Fixes": []}
    for message in messages:
        match = SUBJECT.fullmatch(message.strip().splitlines()[0])
        if not match:
            sys.exit(f"error: not a Conventional Commit: {message.splitlines()[0]}")
        scope = f"**{match['scope']}:** " if match["scope"] else ""
        footer = BREAKING.search(message)
        if match["breaking"] or footer:
            groups["Breaking changes"].append(scope + (footer[1] if footer else match["summary"]))
        elif match["type"] == "feat":
            groups["Features"].append(scope + match["summary"])
        elif match["type"] in ("fix", "perf", "revert"):
            groups["Fixes"].append(scope + match["summary"])

    major, minor, patch = parse(current)
    if groups["Breaking changes"] and major > 0:
        version = (major + 1, 0, 0)
    elif groups["Breaking changes"] or groups["Features"]:
        version = (major, minor + 1, 0)
    elif groups["Fixes"]:
        version = (major, minor, patch + 1)
    else:
        return None, {}
    return ".".join(map(str, version)), {k: v for k, v in groups.items() if v}


def render(version, groups, day):
    lines = [f"## [{version}] - {day.day} {day:%B %Y}", ""]
    for heading, items in groups.items():
        lines += [f"### {heading}", "", *(f"- {item}" for item in items), ""]
    return "\n".join(lines)


def add_entry(changelog, entry):
    """Put the new entry above the newest existing one."""
    head, separator, rest = changelog.partition("\n## ")
    return head.rstrip() + "\n\n" + entry + (separator + rest if separator else "")


def section(changelog, version):
    match = re.search(rf"^## \[{re.escape(version)}\].*?\n(.*?)(?=^## |\Z)", changelog, re.M | re.S)
    if not match:
        sys.exit(f"error: CHANGELOG.md has no entry for {version}")
    return match[1].strip()


def notes(version):
    """The text of the GitHub Release."""
    changes = section(CHANGELOG.read_text("utf-8"), version)
    actions = qa.load([])
    single = "\n".join(f"- [{meta['name']} only]({qa.download_url(version, f'{folder.name}-{version}.zip')})"
                       for folder, meta in actions)
    return f"""## Download

**[Download all Quick Actions]({qa.download_url(version, f'finder-quick-actions-{version}.zip')})** in one zip, or take one at a time:

{single}

Check your download with [SHA256SUMS]({qa.download_url(version, 'SHA256SUMS')}). For a quick introduction, see the [website]({SITE_URL}).

## What's changed

{changes}

{qa.guide(actions, version)}"""


def plan():
    current = VERSION.read_text("utf-8").strip()
    tag = f"v{current}"
    if run("git", "tag", "-l", tag):
        span = f"{tag}..HEAD"
    elif current == "0.0.0":
        span = "HEAD"
    else:
        sys.exit(f"error: VERSION is {current} but there is no {tag} tag; run: scripts/release.py tag")
    log = run("git", "log", "--no-merges", "--format=%B%x00", span)
    messages = [m.strip() for m in log.split("\0") if m.strip()]
    version, groups = next_version(current, messages)
    if not version:
        sys.exit(f"Nothing to release since {current}.")
    return version, render(version, groups, date.today())


def require_current_main():
    if run("git", "branch", "--show-current") != "main":
        sys.exit("error: switch to main first")
    if run("git", "status", "--porcelain"):
        sys.exit("error: there are uncommitted changes")
    run("git", "fetch", "--tags", "origin", "main")
    if run("git", "rev-parse", "HEAD") != run("git", "rev-parse", "origin/main"):
        sys.exit("error: main does not match origin/main")


def cut():
    require_current_main()
    version, entry = plan()
    branch = f"release/{version}"
    title = f"chore(release): {version}"
    run("git", "switch", "-c", branch)
    VERSION.write_text(version + "\n", "utf-8")
    CHANGELOG.write_text(add_entry(CHANGELOG.read_text("utf-8"), entry), "utf-8")
    run("git", "add", "VERSION", "CHANGELOG.md")
    run("git", "commit", "-m", title)
    run("git", "push", "-u", "origin", branch)
    print(run("gh", "pr", "create", "--base", "main", "--title", title, "--body", entry))
    print("After the merge: git switch main && git pull && scripts/release.py tag")


def tag():
    require_current_main()
    version = VERSION.read_text("utf-8").strip()
    parse(version)
    subject = run("git", "log", "-1", "--format=%s")
    if not re.fullmatch(rf"chore\(release\): {re.escape(version)}( \(#\d+\))?", subject):
        sys.exit(f"error: the latest commit on main is not the {version} release")
    section(CHANGELOG.read_text("utf-8"), version)
    run("git", "tag", "-s", f"v{version}", "-m", f"v{version}")
    run("git", "push", "origin", f"refs/tags/v{version}")
    print(f"Pushed v{version}. GitHub now runs the tests and publishes the release.")


def main():
    args = sys.argv[1:]
    if not args:
        version, entry = plan()
        print(f"Next version: {version}\n\n{entry}")
    elif args == ["cut"]:
        cut()
    elif args == ["tag"]:
        tag()
    elif len(args) == 2 and args[0] == "notes":
        print(notes(args[1]))
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    try:
        main()
    except subprocess.CalledProcessError as error:
        sys.exit(f"error: {' '.join(error.cmd)} failed\n{error.stderr}")
