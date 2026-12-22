#!/bin/bash
# Puts a number, month, year or date in front of each selected name, or takes one off.
set -euo pipefail
export LC_ALL=en_US.UTF-8

[ "$#" -gt 0 ] || exit 0

exists() { [ -e "$1" ] || [ -L "$1" ]; }

# Month names are always English, whatever language the Mac uses.
months=(January February March April May June July August September October November December)
today=$(date +%Y-%m-%d)
year="${today%%-*}"
month="${months[$((10#${today:5:2} - 1))]}"

choice=$(osascript - "Numbers: 01-, 02-, 03-" "Month, short: ${month:0:3}-" "Month, full: $month-" \
  "Year: $year-" "Year and month: ${today%-*}-" "Full date: $today-" "Remove a prefix" <<'APPLESCRIPT'
on run choices
  tell current application to activate
  set picked to choose from list choices with title "Add Prefix" with prompt "What should go in front of the name?" default items {item 1 of choices} OK button name "Rename"
  if picked is false then return ""
  return item 1 of picked
end run
APPLESCRIPT
)
[ -n "$choice" ] || exit 0

prefix=""
case "$choice" in
  "Numbers:"* | "Remove a prefix") ;;
  *": "*) prefix="${choice#*: }" ;;
  *) exit 1 ;;
esac

# Sets new to the name without its prefix, or fails if it has none.
date_pattern='^[0-9]{4}-(0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[01])'
all_months=$(IFS='|'; printf '%s' "${months[*]}|Jan|Feb|Mar|Apr|Jun|Jul|Aug|Sep|Oct|Nov|Dec")
other_pattern="^([0-9]{4}-(0[1-9]|1[0-2])|[0-9]{2,4}|$all_months)-(.+)$"
remove_prefix() {
  if [[ "$1" =~ ${date_pattern}[\ -](.+)$ ]]; then
    new="${BASH_REMATCH[3]}"
  elif [[ "$1" =~ ${date_pattern}([^0-9]|$) ]]; then
    return 1 # a date and nothing else, such as 2026-12-22.txt: don't take off half of it
  elif [[ "$1" =~ ^[0-9]{4}-(0[1-9]|1[0-2])([^0-9-]|$) ]]; then
    return 1 # the same for 2026-12.txt
  elif [[ "$1" =~ $other_pattern ]]; then
    new="${BASH_REMATCH[3]}"
  else
    return 1
  fi
}

# The order Finder shows, so file2 comes before file10. Items inside a selected folder come
# before the folder, because renaming the folder first would change where they are.
order=$(osascript -l JavaScript - "$@" <<'JS'
function run(paths) {
  const items = paths.map((path, index) => {
    const parts = path.split('/');
    return {index, depth: parts.length, name: $(parts[parts.length - 1])};
  });
  items.sort((a, b) => b.depth - a.depth || Number(a.name.localizedStandardCompare(b.name)) || a.index - b.index);
  return items.map(item => item.index + 1).join(' ');
}
JS
)

width=2
[ "$#" -lt 100 ] || width="${##}" # the number of digits in $#
number=1
problems=()
for position in $order; do
  file="${!position}"
  name="${file##*/}"
  if [[ "$name" == .* ]]; then
    problems+=("$name: is a hidden file, so it was skipped")
    continue
  fi
  case "$choice" in
    "Numbers:"*) new="$(printf "%0${width}d" "$number")-$name" ;;
    "Remove a prefix")
      if ! remove_prefix "$name"; then
        problems+=("$name: has no prefix to remove")
        continue
      fi
      if [[ "$new" == .* ]]; then
        problems+=("$name: would become a hidden file, so it was skipped")
        continue
      fi
      ;;
    *) new="$prefix$name" ;;
  esac
  target="${file%/*}/$new"
  if exists "$target"; then
    problems+=("$name: $new already exists")
    continue
  fi
  mv -n "$file" "$target" 2>/dev/null || true
  if exists "$file" || ! exists "$target"; then
    problems+=("$name: could not be renamed")
    continue
  fi
  number=$((number + 1))
done

# Tell the person, then finish normally: after an error, macOS would add a second message that says nothing useful.
if [ "${#problems[@]}" -gt 0 ]; then
  message=$(printf '%s\n' "${problems[@]:0:10}")
  [ "${#problems[@]}" -le 10 ] || message+=$'\n'"and $((${#problems[@]} - 10)) more"
  osascript - "$message" >/dev/null <<'APPLESCRIPT' || exit 1
on run argv
  tell current application to activate
  display alert "Add Prefix" message (item 1 of argv)
end run
APPLESCRIPT
fi
