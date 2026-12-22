#!/bin/bash
# Copies the full path of each selected item to the clipboard, one per line.
set -euo pipefail
export LC_ALL=en_US.UTF-8

[ "$#" -gt 0 ] || exit 0

# $(...) drops the last newline, so pasting one path doesn't press Return.
paths=$(printf '%s\n' "$@")
printf '%s' "$paths" | pbcopy
