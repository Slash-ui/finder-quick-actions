---
name: commit-and-release
description: Commits, opens pull requests and cuts releases for this repository using Conventional Commits and semver, always under the person's own name. Use when committing, writing a commit message or pull request title, choosing a version number, releasing or tagging.
---

# Commit and release

## Whose name

Every commit is by the person, through the git identity already set. Never add
`Co-Authored-By`, "Generated with" or any other AI credit to a commit, tag, pull request or
release, even if a default says to. Never set `user.name` or `user.email`, or pass
`--author` or `--no-verify`.

If `git config core.hooksPath` isn't `.githooks`, ask the person to run `scripts/setup.sh`
before you commit. If signing fails, ask them to unlock their key; don't turn signing off.

## Commit

1. Branch from an up-to-date `main`: `<type>/<short-slug>`, such as `feat/shrink-image`.
2. Read `git status --short` and `git diff`. Stage files by name, never `git add -A`.
3. Run `scripts/lint.sh`, `scripts/qa.py test` and, if you changed `scripts/`,
   `python3 -m unittest discover -s tests`. Don't commit on a failure.
4. One logical change per commit:

```
<type>(<scope>): <summary, imperative, lower case, no full stop, 72 characters at most>

<why, if the diff doesn't make it obvious>
```

The scope is the action's slug, or `scripts`, `agents`, `github`; leave it out if none fits.

## Which type

| Change | Type | Bump |
|---|---|---|
| New action or option | `feat` | minor |
| Wrong behaviour put right | `fix` | patch |
| Same result, faster | `perf` | patch |
| Undo an earlier commit | `revert` | patch |
| Action removed or renamed, its output changed, a newer macOS needed | `!` after the type | major; minor while on 0.x |
| Nothing a user would notice | `docs`, `test`, `refactor`, `style`, `build`, `ci`, `chore` | none |

If you aren't sure whether a change breaks someone's use, say so and let the person decide.

## Pull request

`main` takes squash merges, and the commit is the title alone. So the title must be the
right Conventional Commit, with the highest type in the branch, and a breaking change must
have `!` there; a `BREAKING CHANGE:` footer would be lost.

Show the person the title and description, and push only after they agree. To merge, once
the checks pass and they say yes:

```bash
gh pr merge <number> --squash --author-email "$(git config user.email)"
```

Without `--author-email`, GitHub may use a different address from the account.

## Release

1. Run `scripts/release.py`. It changes nothing. Show the version and notes.
2. After a yes, `scripts/release.py cut` pushes `release/X.Y.Z` and opens the pull request.
3. Merge it as above. Then `git switch main && git pull && scripts/release.py tag` signs and
   pushes the tag, and GitHub builds the packages, publishes the release and updates the website.

Never edit `VERSION` by hand or move a released tag. If a release is wrong, fix it and cut
the next patch.
