#!/bin/bash
# Runs with $RUN set to run.sh, inside an empty temporary folder.
# A stand-in pbcopy keeps the real clipboard untouched.
set -euo pipefail

mkdir bin
printf '#!/bin/bash\ncat > "%s/clipboard"\n' "$PWD" > bin/pbcopy
chmod +x bin/pbcopy
export PATH="$PWD/bin:$PATH"
export HOME="$PWD/home [me]*"

check() { # expected text, then the selection
  printf '%s' "$1" > expected
  shift
  /bin/bash "$RUN" "$@"
  cmp expected clipboard
}

project="$HOME/work/my [app]*"
mkdir -p "$project/.git" "$project/nested"
touch "$project/nested/.git" # a submodule or worktree has a file instead
line_break=$'two\nlines'

check 'src/Button.tsx' "$project/src/Button.tsx"
check "src/café \$(id)/100% \"it's\"" "$project/src/café \$(id)/100% \"it's\""
check "src/$line_break" "$project/src/$line_break"
check 'README' "$project/README"
check 'lib/a.c' "$project/nested/lib/a.c"
# The project folder itself isn't inside the project.
# shellcheck disable=SC2088 # a real ~ is what we want
check '~/work/my [app]*' "$project"
# shellcheck disable=SC2088
check '~/notes.txt' "$HOME/notes.txt"
check "$HOME-other/a.txt" "$HOME-other/a.txt"
check '/Applications' '/Applications'

# shellcheck disable=SC2088
check 'src/a b.txt
~/c.txt
/Library/-d.txt' "$project/src/a b.txt" "$HOME/c.txt" "/Library/-d.txt"

rm clipboard
/bin/bash "$RUN"
[ ! -e clipboard ]
