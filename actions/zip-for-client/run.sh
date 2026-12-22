#!/bin/bash
# Zips the selected items, leaving out working files a client doesn't need.
# It goes by name only: it can't tell whether another file holds something private.
set -euo pipefail
export LC_ALL=en_US.UTF-8

[ "$#" -gt 0 ] || exit 0

# Shows a message, then finishes normally: after an error, macOS would add a second message that says nothing useful.
stop() {
  osascript - "$1" >/dev/null <<'APPLESCRIPT' || exit 1
on run argv
  tell current application to activate
  display alert "Zip for Client" message (item 1 of argv)
end run
APPLESCRIPT
  exit 0
}

folder="${1%/*}"
items=()
for file in "$@"; do
  # A search or an open list can select items in several folders.
  [ "${file%/*}" = "$folder" ] || stop "Please select items from one folder only. No zip was made."
  items+=("./${file##*/}") # ./ so a name can't be read as an option
done
cd "${folder:-/}" 2>/dev/null || stop "The folder could not be opened. No zip was made."

# Capitals don't matter for .git and .env, because Mac disks usually ignore them too.
# zip matches these against the whole path inside the zip, and * also matches /.
leave_out=()
skip=(-false)
for name in '.[gG][iI][tT]' node_modules .DS_Store '.[eE][nN][vV]' '.[eE][nN][vV].*'; do
  leave_out+=("$name" "$name/*" "*/$name" "*/$name/*")
  skip+=(-o -name "$name")
done

# zip says nothing about a folder it can't open or an item that has gone, so look first.
find "${items[@]}" \( "${skip[@]}" \) -prune -o -print >/dev/null 2>&1 ||
  stop "Some files or folders could not be read, so no zip was made."

work=$(mktemp -d "./.zip-for-client-XXXXXX" 2>/dev/null) || stop "This folder can't be written to. No zip was made."
trap 'rm -f "$work/new.zip"; rmdir "$work"' EXIT

# -y stores a link as a link, so nothing from outside the selection gets in.
status=0
zip -r -q -X -y "$work/new.zip" "${items[@]}" -x "${leave_out[@]}" >/dev/null 2>&1 || status=$?
case "$status" in
  0) ;;
  12) stop "Everything you selected is on the list of things to leave out, so no zip was made." ;;
  18) stop "Some files could not be read, so no zip was made." ;;
  *) stop "The zip could not be made. Check that the disk has enough space." ;;
esac

name="Archive"
[ "$#" -gt 1 ] || name="${1##*/}"
output="./$name.zip"
number=2
while [ -e "$output" ] || [ -L "$output" ]; do
  output="./$name $number.zip"
  number=$((number + 1))
done
mv -n "$work/new.zip" "$output" 2>/dev/null || true
[ ! -e "$work/new.zip" ] || stop "The zip could not be saved."
