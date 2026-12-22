#!/usr/bin/env python3
"""Check commit messages and authors.

    scripts/commits.py message <file>     one message (the commit-msg hook)
    scripts/commits.py title <text>       a pull request title
    scripts/commits.py identity           who the next commit would be by
    scripts/commits.py range <rev> ...    commits, as git rev-list arguments

Messages follow Conventional Commits. Commits are by people: AI tools are never
named as author, committer or co-author. If `git config quickactions.author` is
set to "Name <email>", every commit made from this clone must be by that person.
"""
import re
import subprocess
import sys

TYPES = "feat|fix|docs|refactor|style|revert|perf|test|build|ci|chore"
SUBJECT = re.compile(rf"(?P<type>{TYPES})(\((?P<scope>[a-z0-9-]+)\))?(?P<breaking>!)?: (?P<summary>\S.*)")
LIMIT = 72

# Matches the tool ("Claude", "Claude Opus 5"), not a person called Claude Dupont.
AI_NAME = r"claude(\s+(code|opus|sonnet|haiku|fable|\d)[^<]*)?"
AI_IDENTITY = re.compile(rf"^\s*{AI_NAME}\s*<|@anthropic\.com>", re.I)
AI_TRAILER = re.compile(
    rf"^\s*[a-z-]+-by:\s*({AI_NAME}\s*(<|$)|.*@anthropic\.com)|generated (with|by) \[?claude|^claude-session:",
    re.I | re.M)


def git(*args):
    return subprocess.run(["git", *args], check=True, capture_output=True, text=True).stdout


def check_subject(subject):
    match = SUBJECT.fullmatch(subject)
    if not match:
        return [f"'{subject}' is not <type>(<scope>): <summary>; types: {TYPES.replace('|', ', ')}"]
    problems = []
    if len(subject) > LIMIT:
        problems.append(f"subject is {len(subject)} characters; the limit is {LIMIT}")
    if match["summary"].endswith("."):
        problems.append("subject must not end with a full stop")
    if re.match(r"[A-Z][a-z]", match["summary"]):
        problems.append("summary must start in lower case")
    return problems


def check_message(message):
    lines = message.strip().splitlines() or [""]
    problems = check_subject(lines[0])
    if len(lines) > 1 and lines[1].strip():
        problems.append("leave a blank line after the subject")
    if AI_TRAILER.search(message):
        problems.append("remove the AI credit line; commits are by people")
    return problems


def check_identity(identity, required):
    if AI_IDENTITY.search(identity):
        return [f"'{identity}' is an AI tool; commits are by people"]
    if required and identity != required:
        return [f"'{identity}' is not {required}"]
    return []


def required_author():
    result = subprocess.run(["git", "config", "quickactions.author"], capture_output=True, text=True)
    return result.stdout.strip()


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    command, args = sys.argv[1], sys.argv[2:]
    required = required_author()
    problems = []
    if command == "message" and len(args) == 1:
        with open(args[0], encoding="utf-8") as file:
            text = file.read().split("# ------------------------ >8")[0]
        problems = check_message("\n".join(l for l in text.splitlines() if not l.startswith("#")))
    elif command == "title" and len(args) == 1:
        problems = check_message(args[0])
    elif command == "identity" and not args:
        for variable in ("GIT_AUTHOR_IDENT", "GIT_COMMITTER_IDENT"):
            identity = git("var", variable).rsplit(" ", 2)[0]
            problems += check_identity(identity, required)
    elif command == "range" and args:
        for commit in git("rev-list", "--no-merges", *args).split():
            author, committer, message = git(
                "show", "-s", "--format=%an <%ae>%x00%cn <%ce>%x00%B", commit).split("\0", 2)
            found = check_message(message) + check_identity(author, required)
            if committer != author:
                found += check_identity(committer, required)
            problems += [f"{commit[:10]}: {problem}" for problem in found]
    else:
        sys.exit(__doc__)
    if problems:
        sys.exit("\n".join(f"error: {problem}" for problem in problems))


if __name__ == "__main__":
    main()
