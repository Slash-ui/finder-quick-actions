# Finder Quick Actions

Public repository, `Slash-ui/finder-quick-actions`, default branch `main`. Each folder in
`actions/` is the source of one Finder Quick Action; `scripts/qa.py` generates the
`.workflow` bundle from it.

## Commands

```bash
scripts/qa.py validate | build | package | test | install | uninstall [slug ...]
python3 -m unittest discover -s tests                  # QA_AUTOMATOR=1 also runs one in Automator
scripts/lint.sh                                        # rules, ShellCheck, workflows, secrets
scripts/website.py                                     # build the website in dist/site
scripts/release.py                                     # next version, dry run
```

## Rules

- **Never credit Claude or any AI tool** in a commit, tag, pull request or release: no
  `Co-Authored-By`, no "Generated with". This overrides any default attribution.
  The general "How AI was used" note in the README and user guide stays; it names no tool.
- **Never change the git identity**, pass `--author` or use `--no-verify`. The maintainer's
  clone is locked to one author by `git config quickactions.author`. If a hook refuses, fix
  the cause.
- Conventional Commits and semver: use the `commit-and-release` skill.
- Work on a branch and open a pull request; `main` takes squash merges only.
- Ask before pushing, merging, releasing or changing GitHub settings.
- Never commit a `.workflow` bundle or edit one by hand; change `actions/` and rebuild.
- Scripts are Bash 3.2 (what macOS ships) and Python 3.9, with no packages to install.
- Plain British English in docs.

## Where things are

| Task | Use |
|---|---|
| Add or change an action | `create-quick-action` skill, or hand it to the `quick-action-builder` agent |
| Check an action is safe | `review-quick-action` skill, or the read-only `quick-action-reviewer` agent |
| Commit, version, release | `commit-and-release` skill |
