# Writing run.sh

Start from this:

```bash
#!/bin/bash
# One line on what it does.
set -euo pipefail
export LC_ALL=en_US.UTF-8

for file in "$@"; do
  ...
done
```

## The environment

- **Bash 3.2.** No `mapfile`, `declare -A`, `${name,,}` or `${name@Q}`. An empty array
  under `set -u` is an error: write `${list[@]+"${list[@]}"}`.
- **A short `PATH`.** Homebrew isn't on it. Use what macOS ships: `sips`, `ditto`,
  `textutil`, `mdls`, `plutil`, `osascript`, `pbcopy`.
- **No locale**, which garbles accented names in `pbcopy` and others. Hence `LC_ALL`.
- **macOS versions of the tools.** `sed -i ''`, `stat -f`, `date -v`; no `readlink -f` on
  older systems.
- **No terminal.** Nobody sees printed output. An error makes macOS show a generic message.

## Treat names and contents as untrusted

- Quote every expansion: `"$file"`. Selected paths are absolute, so they never start with
  `-`; anything you derive from one (such as a base name) might, so put `--` before it.
- Never build a command, `sed` program or AppleScript from a name. Pass it as an argument:

  ```bash
  osascript - "$message" <<'APPLESCRIPT'
  on run argv
    display notification (item 1 of argv) with title "Shrink Image"
  end run
  APPLESCRIPT
  ```

- Use `mktemp -d` for temporary files, with `trap 'rm -f ...' EXIT`. Never a fixed `/tmp` name.

## Protect people's files

- Write a new file; don't change the original unless the action's name says so.
- Never overwrite. Pick a free name:

  ```bash
  output="${file%.*}-small.jpg"
  number=2
  while [ -e "$output" ] || [ -L "$output" ]; do
    output="${file%.*}-small-$number.jpg"
    number=$((number + 1))
  done
  ```

- `${file%.*}` cuts at a dot in a folder name if the file has no extension. Split off
  `${file##*/}` first when that can happen.
- Write to a temporary name in the same folder, then `mv -n`, so a failure leaves no half file.
- One bad file shouldn't stop the rest: note it, carry on, then report.
- Don't delete. If the action is about removing things, move them to the Trash through Finder.

## Tell the person

If the result isn't visible in Finder, show a short notification. Say what happened and to
how many items. Never show an error code by itself.

After your own message, exit 0. If a script exits with an error, macOS adds a second message
that says only 'The action "Run Shell Script" encountered an error'. Exit 1 only if your own
message couldn't be shown.
