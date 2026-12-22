# Contributing

## Set up

You need a Mac with Apple silicon (the pinned scanners are for that) and Apple's command
line tools.

```bash
scripts/setup.sh
```

It turns on the git hooks and downloads the scanners into `.tools/`.

## Add an action

Each action is a folder in `actions/`, named in lower case with hyphens:

| File | What it holds |
|---|---|
| `action.json` | `name` (the menu title), `description`, and `accepts` (the file types it works on) |
| `run.sh` | The script. The selected files arrive as `"$@"` |
| `test.sh` | A test that runs `"$RUN"` in an empty temporary folder |

Copy `actions/copy-path` to start, and add a row to the table in the README. The rules
for scripts are in [SECURITY.md](SECURITY.md) and
[the script guide](.claude/skills/create-quick-action/references/scripts.md).

```bash
scripts/qa.py test my-action       # test the script
scripts/qa.py install my-action    # try it from Finder
scripts/lint.sh                    # the same checks as GitHub
```

Edit the source, never a built `.workflow`; those are generated and not committed.

## Commits and versions

Commits and pull request titles follow
[Conventional Commits](https://www.conventionalcommits.org), with the action's folder
name as the scope:

```
feat(shrink-image): add an action that makes images smaller
```

| Change | Type | Next version |
|---|---|---|
| New action or option | `feat` | minor |
| Bug fix, or the same result faster | `fix`, `perf` | patch |
| Removed or renamed action, different output, newer macOS needed | add `!`, as in `feat!:` | major (minor while on 0.x) |
| Anything else | `docs`, `test`, `ci`, `build`, `refactor`, `style`, `chore` | none |

Pull requests are squashed, so the title becomes the commit. Commits are by people: you
may use an AI tool, but it isn't credited as author or co-author, and you answer for
what it wrote.

## Releases (maintainers)

```bash
scripts/release.py        # show the next version and its notes
scripts/release.py cut    # open the release pull request
scripts/release.py tag    # after the merge: sign and push the tag
```

GitHub runs the checks again on the tag, then builds the packages, signs a record of where
they were built, publishes the release and updates the
[website](https://slash-ui.github.io/finder-quick-actions/). The release page has download
links, the changelog entry and `docs/user-guide.md`, which is also the README in each
package. To see both first, run `scripts/qa.py package` and `scripts/release.py notes X.Y.Z`.

The website is built from `site/` and the actions; to see it, run `scripts/website.py` and
open `dist/site/index.html`. The macOS tests on GitHub run only for a release: on its pull
request and on its tag. For anything else, run `scripts/qa.py test` on your Mac first.

The repository's security settings live in `scripts/github-settings.sh`.
