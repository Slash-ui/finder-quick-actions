#!/bin/bash
# Copies a short path for each selected item to the clipboard, one per line:
# from the top of its Git project, from the home folder (~/...), or in full.
set -euo pipefail
export LC_ALL=en_US.UTF-8

[ "$#" -gt 0 ] || exit 0

short_path() {
  # Look upwards for .git, which is a folder in most projects and a file in some.
  local root="${1%/*}"
  while [ -n "$root" ]; do
    if [ -e "$root/.git" ]; then
      printf '%s\n' "${1#"$root"/}"
      return
    fi
    root="${root%/*}"
  done
  case "$1" in
    "$HOME"/*) printf '%s/%s\n' '~' "${1#"$HOME"/}" ;;
    *) printf '%s\n' "$1" ;;
  esac
}

# $(...) drops the last newline, so pasting one path doesn't press Return.
paths=$(for file in "$@"; do short_path "$file"; done)
printf '%s' "$paths" | pbcopy
