#!/bin/bash
# Copies each selected item to the next free version: Quote.docx, Quote_v2.docx, Quote_v3.docx.
set -euo pipefail
export LC_ALL=en_US.UTF-8

exists() { [ -e "$1" ] || [ -L "$1" ]; }

# Some documents and every app are folders that Finder shows as one file.
is_plain_folder() {
  [ -d "$1" ] && [ ! -L "$1" ] || return 1
  [ "$(osascript -l JavaScript - "$1" <<'JS'
ObjC.import('AppKit');
function run(args) { return $.NSWorkspace.sharedWorkspace.isFilePackageAtPath(args[0]); }
JS
  )" = "false" ]
}

# Sets base and ext. A plain folder has no extension, whatever dots are in its name.
split_name() {
  base="${1##*/}"
  ext=""
  if is_plain_folder "$1"; then return; fi
  # In turn: .tar.gz, part numbers such as .7z.001, .sqlite-wal, then anything with a letter in it.
  if [[ "$base" =~ ^(.+)(\.[Tt][Aa][Rr]\.[A-Za-z0-9]+)$ ]] ||
    [[ "$base" =~ ^(.+)(\.[A-Za-z0-9]?[A-Za-z][A-Za-z0-9]*\.[0-9]{3})$ ]] ||
    [[ "$base" =~ ^(.+)(\.[A-Za-z][A-Za-z0-9]*(-[A-Za-z0-9]+)+)$ ]] ||
    { [[ "$base" =~ ^(.+)(\.[A-Za-z0-9]{1,15})$ ]] && [[ "${BASH_REMATCH[2]}" == *[A-Za-z]* ]]; }; then
    base="${BASH_REMATCH[1]}"
    ext="${BASH_REMATCH[2]}"
  fi
}

# A copy keeps a lock, or a rule against deleting it, and then can't be renamed or removed.
unlock() {
  chflags -R nouchg,nouappnd "$1" 2>/dev/null || true
  chmod -RN "$1" 2>/dev/null || true
}

# Clears away an unfinished copy and says what became of it.
clear_unfinished() {
  if [ -d "$1" ] && [ ! -L "$1" ]; then
    if osascript -l JavaScript - "$1" >/dev/null 2>&1 <<'JS'
function run(args) {
  const url = $.NSURL.fileURLWithPath(args[0]);
  if (!$.NSFileManager.defaultManager.trashItemAtURLResultingItemURLError(url, null, null)) throw new Error('not moved');
}
JS
    then
      printf 'could not be copied in full. The unfinished copy is in the Bin'
    else
      printf 'could not be copied in full. Please delete "%s"' "${1##*/}"
    fi
  else
    rm -f "$1" 2>/dev/null || true
    printf 'could not be copied'
    if exists "$1"; then printf '. Please delete "%s"' "${1##*/}"; fi
  fi
}

problems=()
unfinished=""
trap 'unlock "$unfinished"; clear_unfinished "$unfinished" >/dev/null; exit 143' INT TERM
for file in "$@"; do
  folder="${file%/*}"
  split_name "$file"
  number=2
  digits=1
  if [[ "$base" =~ ^(.+)_v([0-9]{1,9})$ ]]; then
    base="${BASH_REMATCH[1]}"
    digits="${#BASH_REMATCH[2]}"
    number=$((10#${BASH_REMATCH[2]} + 1)) # 10# because 09 would be read as octal
  fi

  # Copy under a temporary name, so the final name only ever holds a whole copy.
  unfinished="$folder/Unfinished copy $$-$RANDOM"
  while exists "$unfinished"; do unfinished="$folder/Unfinished copy $$-$RANDOM"; done
  copied=yes
  cp -Rp "$file" "$unfinished" 2>/dev/null || copied=no
  unlock "$unfinished"
  # Pick the name only now: a slow copy leaves time for the action to be run again.
  while [ "$copied" = yes ]; do
    target="$folder/${base}_v$(printf "%0${digits}d" "$number")$ext"
    number=$((number + 1))
    if exists "$target"; then continue; fi
    mv -n "$unfinished" "$target" 2>/dev/null || true
    # If a folder took the name a moment ago, mv puts the copy inside it. Take it out again.
    inside="$target/${unfinished##*/}"
    if ! exists "$inside"; then break; fi
    mv -n "$inside" "$unfinished" 2>/dev/null || break
  done
  if [ "$copied" = yes ] && ! exists "$unfinished" && ! exists "$inside"; then continue; fi
  problems+=("${file##*/}: $(clear_unfinished "$unfinished")")
done

# Tell the person, then finish normally: after an error, macOS would add a second message that says nothing useful.
if [ "${#problems[@]}" -gt 0 ]; then
  message=$(printf '%s\n' "${problems[@]:0:10}")
  [ "${#problems[@]}" -le 10 ] || message+=$'\n'"and $((${#problems[@]} - 10)) more"
  osascript - "$message" >/dev/null <<'APPLESCRIPT' || exit 1
on run argv
  tell current application to activate
  display alert "Save New Version" message (item 1 of argv)
end run
APPLESCRIPT
fi
