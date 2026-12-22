#!/bin/bash
# Run once per clone: turns on the git hooks and downloads the scanners.
#   scripts/setup.sh                             contributors
#   scripts/setup.sh "Name <email>"              also lock this clone to one author
set -euo pipefail
cd "$(dirname "$0")/.."

git config --local core.hooksPath .githooks
if [ "$#" -gt 0 ]; then
  [[ "$1" =~ ^([^\<\>]+)\ \<([^\<\>\ ]+@[^\<\>\ ]+)\>$ ]] || { echo 'error: write the author as "Name <email>"' >&2; exit 2; }
  git config --local user.name "${BASH_REMATCH[1]}"
  git config --local user.email "${BASH_REMATCH[2]}"
  git config --local quickactions.author "$1"
fi
scripts/install-tools.sh
python3 scripts/commits.py identity
echo "Ready."
