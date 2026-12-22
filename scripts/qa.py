#!/usr/bin/env python3
"""Check, build, test and install the Quick Actions in actions/.

    scripts/qa.py validate            check every action against the rules
    scripts/qa.py build               write dist/<Name>.workflow
    scripts/qa.py package             write the release zips and SHA256SUMS to dist/release
    scripts/qa.py test                run every action's test.sh
    scripts/qa.py install [slug ...]  build, then copy to ~/Library/Services
    scripts/qa.py uninstall [slug ...]

Name one or more slugs to limit any command to those actions.
Needs only the Python 3.9 that comes with Apple's command line tools.
"""
import argparse
import hashlib
import json
import os
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
import uuid
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REPO_URL = "https://github.com/Slash-ui/finder-quick-actions"
BUNDLE_PREFIX = "com.slashui.finder-quick-actions."
SLUG = re.compile(r"[a-z0-9]+(-[a-z0-9]+)*")
NAME = re.compile(r"[A-Za-z0-9][A-Za-z0-9 &+()-]{0,39}")
UTI = re.compile(r"[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+")
KEYS = {"name", "description", "accepts"}

# Things an action must never do. This catches mistakes, not a determined
# attacker: every script is still read by a person before it is merged.
FORBIDDEN = {
    r"\beval\b": "eval runs text as code; a file name could become a command",
    r"\b(ba|z)?sh\s+-c\b": "sh -c runs text as code; call the command directly",
    r"\bsudo\b|with administrator privileges": "actions never ask for admin rights",
    r"\b(curl|wget|nc|ncat|telnet|ssh|scp|sftp)\b": "actions never use the network",
    r"\bbase64\s+(-d|-D|--decode)\b": "no hidden code: scripts stay readable",
    r"\brm\s+-\w*[rR]": "no recursive delete; move items to the Trash instead",
    r"\bxattr\b.*quarantine|\bspctl\b": "actions never switch off macOS protection",
}


def check(folder):
    """Return a list of problems with one action folder."""
    problems = []
    if not SLUG.fullmatch(folder.name):
        problems.append("folder name must be lower-case words joined by hyphens")
    for name in ("action.json", "run.sh", "test.sh"):
        path = folder / name
        if path.is_symlink() or not path.is_file():
            problems.append(f"{name} is missing or is not a regular file")
    if problems:
        return problems

    try:
        meta = json.loads((folder / "action.json").read_text("utf-8"))
    except ValueError as error:
        return [f"action.json is not valid JSON: {error}"]
    if not isinstance(meta, dict) or set(meta) != KEYS:
        return [f"action.json must have exactly these keys: {', '.join(sorted(KEYS))}"]
    if not isinstance(meta["name"], str) or not NAME.fullmatch(meta["name"]):
        problems.append("name must be 1 to 40 plain characters")
    if not isinstance(meta["description"], str) or not meta["description"].strip():
        problems.append("description must say what the action does")
    accepts = meta["accepts"]
    if (not isinstance(accepts, list) or not accepts
            or not all(isinstance(a, str) and UTI.fullmatch(a) for a in accepts)):
        problems.append("accepts must list file types such as public.image")

    lines = (folder / "run.sh").read_text("utf-8").splitlines()
    if not lines or lines[0] != "#!/bin/bash":
        problems.append("run.sh must start with #!/bin/bash")
    if "set -euo pipefail" not in lines:
        problems.append("run.sh must contain the line: set -euo pipefail")
    for number, line in enumerate(lines, 1):
        if line.lstrip().startswith("#"):
            continue
        for pattern, reason in FORBIDDEN.items():
            if re.search(pattern, line):
                problems.append(f"run.sh:{number}: {reason}")
    return problems


def load(slugs):
    """Validate the chosen actions and return (folder, metadata) pairs."""
    folders = sorted(p for p in (ROOT / "actions").iterdir() if p.is_dir())
    unknown = set(slugs) - {f.name for f in folders}
    if unknown:
        sys.exit(f"error: no such action: {', '.join(sorted(unknown))}")

    failed = False
    names = {}
    actions = []
    for folder in folders:
        problems = check(folder)
        if not problems:
            meta = json.loads((folder / "action.json").read_text("utf-8"))
            other = names.setdefault(meta["name"].lower(), folder.name)
            if other != folder.name:
                problems.append(f"name is already used by {other}")
            if not slugs or folder.name in slugs:
                actions.append((folder, meta))
        for problem in problems:
            failed = True
            print(f"actions/{folder.name}: {problem}", file=sys.stderr)
    if failed:
        sys.exit(1)
    return actions


def stable_uuid(slug, part):
    """The same source always builds the same bundle."""
    return str(uuid.uuid5(uuid.NAMESPACE_DNS, f"{slug}.{part}.{BUNDLE_PREFIX}")).upper()


def info_plist(slug, meta, version):
    return {
        "CFBundleIdentifier": BUNDLE_PREFIX + slug,
        "CFBundleName": meta["name"],
        "CFBundleShortVersionString": version,
        "NSServices": [{
            "NSBackgroundColorName": "background",
            "NSIconName": "NSActionTemplate",
            "NSMenuItem": {"default": meta["name"]},
            "NSMessage": "runWorkflowAsService",
            "NSRequiredContext": {"NSApplicationIdentifier": "com.apple.finder"},
            "NSSendFileTypes": meta["accepts"],
        }],
    }


def document(slug, script):
    """The Automator document: one Run Shell Script step, input as arguments."""
    finder = "/System/Library/CoreServices/Finder.app"
    step = "/System/Library/Automator/Run Shell Script.action"
    strings = {"Container": "List", "Types": ["com.apple.cocoa.string"]}
    defaults = [("inputMethod", 0), ("CheckedForUserDefaultShell", False),
                ("source", ""), ("COMMAND_STRING", ""), ("shell", "/bin/sh")]
    return {
        "AMApplicationBuild": "541",
        "AMApplicationVersion": "2.10",
        "AMDocumentVersion": "2",
        "actions": [{
            "action": {
                "AMAccepts": {**strings, "Optional": True},
                "AMActionVersion": "2.0.3",
                "AMApplication": ["Automator"],
                "AMParameterProperties": {name: {} for name, _ in defaults},
                "AMProvides": strings,
                "ActionBundlePath": step,
                "ActionName": "Run Shell Script",
                "ActionParameters": {
                    "COMMAND_STRING": script,
                    "CheckedForUserDefaultShell": True,
                    "inputMethod": 1,  # 1 = pass the selection as arguments
                    "shell": "/bin/bash",
                    "source": "",
                },
                "BundleIdentifier": "com.apple.RunShellScript",
                "CFBundleVersion": "2.0.3",
                "CanShowSelectedItemsWhenRun": False,
                "CanShowWhenRun": True,
                "Category": ["AMCategoryUtilities"],
                "Class Name": "RunShellScriptAction",
                "InputUUID": stable_uuid(slug, "input"),
                "Keywords": ["Shell", "Script", "Command", "Run", "Unix"],
                "OutputUUID": stable_uuid(slug, "output"),
                "UUID": stable_uuid(slug, "action"),
                "UnlocalizedApplications": ["Automator"],
                "arguments": {
                    str(i): {"default value": value, "name": name,
                             "required": "0", "type": "0", "uuid": str(i)}
                    for i, (name, value) in enumerate(defaults)
                },
                "conversionLabel": 0,
                "isViewVisible": 1,
                "location": "309.000000:305.000000",
                "nibPath": step + "/Contents/Resources/Base.lproj/main.nib",
            },
            "isViewVisible": 1,
        }],
        "connectors": {},
        "workflowMetaData": {
            "applicationBundleID": "com.apple.finder",
            "applicationBundleIDsByPath": {finder: "com.apple.finder"},
            "applicationPath": finder,
            "applicationPaths": [finder],
            "inputTypeIdentifier": "com.apple.Automator.fileSystemObject",
            "outputTypeIdentifier": "com.apple.Automator.nothing",
            "presentationMode": 15,
            "processesInput": False,
            "serviceApplicationBundleID": "com.apple.finder",
            "serviceApplicationPath": finder,
            "serviceInputTypeIdentifier": "com.apple.Automator.fileSystemObject",
            "serviceOutputTypeIdentifier": "com.apple.Automator.nothing",
            "serviceProcessesInput": False,
            "systemImageName": "NSActionTemplate",
            "useAutomaticInputType": False,
            "workflowTypeIdentifier": "com.apple.Automator.servicesMenu",
        },
    }


def build(actions, out):
    version = (ROOT / "VERSION").read_text("utf-8").strip()
    bundles = []
    for folder, meta in actions:
        bundle = out / f"{meta['name']}.workflow"
        if bundle.exists():
            shutil.rmtree(bundle)
        contents = bundle / "Contents"
        contents.mkdir(parents=True)
        script = (folder / "run.sh").read_text("utf-8")
        for name, data in (("Info.plist", info_plist(folder.name, meta, version)),
                           ("document.wflow", document(folder.name, script))):
            (contents / name).write_bytes(plistlib.dumps(data))
        bundles.append(bundle)
    return bundles


def download_url(version, name):
    return f"{REPO_URL}/releases/download/v{version}/{name}"


def guide(actions, version):
    """The user guide: the README in each package and part of the release notes."""
    rows = [f"| {meta['name']} | {', '.join(f'`{a}`' for a in meta['accepts'])} "
            f"| {meta['description']} | [`{folder.name}-{version}.zip`]"
            f"({download_url(version, f'{folder.name}-{version}.zip')}) |" for folder, meta in actions]
    text = (ROOT / "docs/user-guide.md").read_text("utf-8")
    text = text.replace("{{DOWNLOADS}}", f"{REPO_URL}/releases/download/v{version}")
    return text.replace("{{VERSION}}", version).replace("{{ACTIONS}}", "\n".join(rows))


def write_zip(path, files):
    """Fixed dates and no compression, so the same source gives the same bytes anywhere."""
    with zipfile.ZipFile(path, "w", zipfile.ZIP_STORED) as archive:
        for name, data in sorted(files.items()):
            entry = zipfile.ZipInfo(f"{path.stem}/{name}", (1980, 1, 1, 0, 0, 0))
            entry.create_system = 3  # Unix, so the file mode below is used
            entry.external_attr = 0o100644 << 16
            archive.writestr(entry, data)


def package(actions, out):
    """Write one zip per action, one with them all, and their checksums."""
    version = (ROOT / "VERSION").read_text("utf-8").strip()
    if out.exists():
        shutil.rmtree(out)
    out.mkdir(parents=True)
    common = {"README.md": guide(actions, version).encode("utf-8"),
              "LICENSE": (ROOT / "LICENSE").read_bytes()}
    everything = dict(common)
    zips = []
    with tempfile.TemporaryDirectory() as work:
        for (folder, _), bundle in zip(actions, build(actions, Path(work))):
            files = {str(p.relative_to(work)): p.read_bytes() for p in bundle.rglob("*") if p.is_file()}
            everything.update(files)
            zips.append(out / f"{folder.name}-{version}.zip")
            write_zip(zips[-1], {**common, **files})
    zips.append(out / f"finder-quick-actions-{version}.zip")
    write_zip(zips[-1], everything)
    sums = "".join(f"{hashlib.sha256(p.read_bytes()).hexdigest()}  {p.name}\n" for p in zips)
    (out / "SHA256SUMS").write_text(sums, "utf-8")
    return zips + [out / "SHA256SUMS"]


def run_tests(actions):
    failed = []
    for folder, _ in actions:
        with tempfile.TemporaryDirectory() as work:
            env = {**os.environ, "RUN": str(folder / "run.sh")}
            result = subprocess.run(["/bin/bash", str(folder / "test.sh")], cwd=work, env=env)
        print(f"{'ok  ' if result.returncode == 0 else 'FAIL'} {folder.name}")
        if result.returncode:
            failed.append(folder.name)
    if failed:
        sys.exit(f"error: tests failed: {', '.join(failed)}")


def services_dir():
    return Path(os.environ.get("QA_SERVICES_DIR") or Path.home() / "Library/Services")


def owner(bundle):
    """The bundle identifier of an installed Quick Action, or None."""
    try:
        return plistlib.loads((bundle / "Contents/Info.plist").read_bytes()).get("CFBundleIdentifier")
    except (OSError, ValueError, plistlib.InvalidFileException):
        return None


def refresh_menu():
    if "QA_SERVICES_DIR" not in os.environ:
        subprocess.run(["/System/Library/CoreServices/pbs", "-update"], check=False)


def install(actions):
    target = services_dir()
    # Check everything first, so a clash leaves nothing half installed.
    clashes = [meta["name"] for folder, meta in actions
               if os.path.lexists(target / f"{meta['name']}.workflow")
               and owner(target / f"{meta['name']}.workflow") != BUNDLE_PREFIX + folder.name]
    if clashes:
        sys.exit(f"error: {target} already has Quick Actions from somewhere else named: "
                 f"{', '.join(clashes)}\nNothing was installed. Rename or remove them first, "
                 "or install only the actions you want by slug.")
    target.mkdir(parents=True, exist_ok=True)
    for bundle in build(actions, target):
        print(f"installed {bundle}")
    refresh_menu()


def uninstall(actions):
    for folder, meta in actions:
        bundle = services_dir() / f"{meta['name']}.workflow"
        if owner(bundle) == BUNDLE_PREFIX + folder.name:
            shutil.rmtree(bundle)
            print(f"removed {bundle}")
    refresh_menu()


def main():
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("command", choices=["validate", "build", "package", "test", "install", "uninstall"])
    parser.add_argument("slugs", nargs="*")
    args = parser.parse_args()
    actions = load(args.slugs)
    if args.command == "validate":
        print(f"{len(actions)} action(s) follow the rules")
    elif args.command == "build":
        for bundle in build(actions, ROOT / "dist"):
            print(bundle.relative_to(ROOT))
    elif args.command == "package":
        if args.slugs:
            sys.exit("error: a release always packages every action; leave out the slugs")
        for path in package(actions, ROOT / "dist/release"):
            print(path.relative_to(ROOT))
    elif args.command == "test":
        run_tests(actions)
    elif args.command == "install":
        install(actions)
    else:
        uninstall(actions)


if __name__ == "__main__":
    main()
