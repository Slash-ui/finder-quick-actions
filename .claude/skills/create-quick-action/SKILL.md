---
name: create-quick-action
description: Adds or changes a macOS Finder Quick Action in this repository, from idea to tested source in actions/<slug>/. Use when someone wants a new Quick Action, right-click Finder command or Automator service, wants to change what one does or which files it appears for, or says one is missing from the Finder menu or does nothing.
---

# Create a Quick Action

The source is three small files. `scripts/qa.py` turns them into the `.workflow` bundle, so
never write or edit a bundle.

## 1. Settle what it does

You need to know what is selected, what comes out and where it goes. Choose sensible
defaults and say what you chose. Ask only if the answer changes the result, such as whether
to replace the original file (the default is never).

Look in `actions/` first: extending an action may be better than adding one.

If it needs the network, admin rights or software macOS doesn't include, stop and say so.
The first two break the promise in `SECURITY.md`. The third is the person's decision,
because the action fails on every Mac without that software.

## 2. Write the files

Create `actions/<slug>/`, with a lower-case, hyphenated slug.

**`action.json`** has exactly these keys:

```json
{
  "name": "Shrink Image",
  "description": "Saves a smaller JPEG copy next to each selected image.",
  "accepts": ["public.image"]
}
```

`name` is the menu title: short, title case, starting with a verb. `accepts` decides when
the action appears, so make it as narrow as the script can handle:

| Type | Matches |
|---|---|
| `public.item` | Any file or folder |
| `public.data` | Any file, not folders |
| `public.folder` | Folders |
| `public.image`, `public.movie`, `public.audio` | Media |
| `com.adobe.pdf`, `public.plain-text` | PDFs, plain text |

For anything else, run `mdls -name kMDItemContentTypeTree <file>` and pick from the list.

**`run.sh`** receives the selection as `"$@"`. Read
[references/scripts.md](references/scripts.md) before writing it; Quick Actions run in a
barer environment than Terminal.

**`test.sh`** runs `/bin/bash "$RUN" ...` in an empty temporary folder. Cover:

- the normal case, with a space and an accented letter in the file name
- several files at once
- the output already existing, if it writes files
- a file it can't handle, if that is possible

Put a stand-in on `PATH` for anything that touches the person's Mac (`pbcopy`, `osascript`,
`open`), as `actions/copy-path/test.sh` does.

Then add a row to the table in `README.md`.

## 3. Prove it

```bash
scripts/qa.py test <slug>
scripts/qa.py build <slug>
scripts/lint.sh
```

To run the real bundle without Finder:

```bash
automator -i "/path/to/a scratch file" "dist/<Name>.workflow"
```

Use a scratch copy, never the person's own files. This runs the real `pbcopy` and the like,
so say what it will touch first.

Installing changes the person's Finder menu, so ask before `scripts/qa.py install <slug>`.
Only a person can confirm that it appears in the menu and feels right; say so if nobody has.

## 4. Finish

Check it with the `review-quick-action` skill, then commit with `commit-and-release`.
If the action is missing from the menu or does nothing, see
[references/troubleshooting.md](references/troubleshooting.md).
