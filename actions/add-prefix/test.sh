#!/bin/bash
# Runs with $RUN set to run.sh, inside an empty temporary folder.
# A stand-in osascript picks from the list and records the message instead of showing it.
# A stand-in date makes it always 22 December 2026.
set -euo pipefail

mkdir bin files
export STUB="$PWD"
cat > bin/osascript <<'STUB'
#!/bin/bash
if [ "$1" = "-l" ]; then exec /usr/bin/osascript "$@"; fi
if [[ "$(cat)" == *"choose from list"* ]]; then
  printf '%s\n' "${@:2}" | grep "^$(cat "$STUB/choice")" || true
else
  printf '%s\n' "${@:2}" > "$STUB/alert"
fi
STUB
cat > bin/date <<'STUB'
#!/bin/bash
[ "$1" = "+%Y-%m-%d" ] && echo "${TODAY:-2026-12-22}"
STUB
chmod +x bin/osascript bin/date
export PATH="$PWD/bin:$PATH"
cd files
here="$PWD"

pick() { printf '%s' "$1" > "$STUB/choice"; }
renames() { # choice, name, new name
  pick "$1"
  touch -- "$2"
  /bin/bash "$RUN" "$here/$2"
  [ -e "./$3" ] || { echo "$1: no $3 from $2" >&2; ls >&2; exit 1; }
  rm -- "$3"
}
keeps() { # a name with no prefix to remove
  pick 'Remove'
  touch -- "$1"
  /bin/bash "$RUN" "$here/$1"
  [ -e "./$1" ]
  grep -qF -- "$1: " "$STUB/alert"
  rm -- "$1" "$STUB/alert"
}

renames 'Numbers' test.txt 01-test.txt
renames 'Month, short' test.txt Dec-test.txt
renames 'Month, full' test.txt December-test.txt
renames 'Year:' test.txt 2026-test.txt
renames 'Year and month' test.txt 2026-12-test.txt
renames 'Full date' test.txt 2026-12-22-test.txt
TODAY=2027-08-09 renames 'Month, full' test.txt August-test.txt # 08 isn't a valid octal number
TODAY=2027-05-01 renames 'Month, short' test.txt May-test.txt

for name in 01-test.txt 100-test.txt Dec-test.txt December-test.txt May-test.txt 2026-test.txt \
  2026-12-test.txt 2026-12-22-test.txt '2026-12-22 test.txt'; do
  renames 'Remove' "$name" test.txt
done
renames 'Remove' 01-02-test.txt 02-test.txt # one at a time
for name in Mayor-t.txt test.txt 2026-12-22.txt 2026-12.txt 2026-12 1-test.txt december-test.txt 01-.hidden; do keeps "$name"; done

# Awkward names
odd="-café \$(id) 100% \"it's\""
renames 'Full date' "$odd" "2026-12-22-$odd"
renames 'Remove' "01-$odd" "$odd"
renames 'Year:' $'two\nlines' $'2026-two\nlines'
renames 'Remove' $'2026-two\nlines' $'two\nlines'
mkdir 'My Folder.old'
/bin/bash "$RUN" "$here/My Folder.old"
rm "$STUB/alert"
pick 'Year:'
/bin/bash "$RUN" "$here/My Folder.old"
[ -d '2026-My Folder.old' ]

# Natural order. A skipped file is reported and doesn't use up a number.
pick 'Numbers'
echo old > 02-file3
touch file10 file2 file3 .hidden File1
/bin/bash "$RUN" "$here/file10" "$here/.hidden" "$here/file3" "$here/file2" "$here/File1"
[ -e 01-File1 ]
[ -e 02-file2 ]
[ -e 03-file3 ]
[ -e 04-file10 ]
[ "$(cat "$STUB/alert")" = '.hidden: is a hidden file, so it was skipped' ]

echo taken > 01-a
touch a b
/bin/bash "$RUN" "$here/a" "$here/b"
[ -e a ]
[ -e 01-b ]
[ "$(cat 01-a)" = taken ]
[ "$(cat "$STUB/alert")" = 'a: 01-a already exists' ]
rm "$STUB/alert"

# A rename that fails is reported and doesn't use up a number.
cat > "$STUB/bin/mv" <<'STUB'
#!/bin/bash
case "$2" in */stuck) exit 0 ;; *) exec /bin/mv "$@" ;; esac
STUB
chmod +x "$STUB/bin/mv"
touch stuck unstuck
/bin/bash "$RUN" "$here/stuck" "$here/unstuck"
[ -e stuck ]
[ -e 01-unstuck ]
[ "$(cat "$STUB/alert")" = 'stuck: could not be renamed' ]
rm "$STUB/bin/mv" "$STUB/alert"

# Items inside a selected folder are still found.
mkdir -p outer/inner
touch outer/inner/x
/bin/bash "$RUN" "$here/outer" "$here/outer/inner" "$here/outer/inner/x"
[ -e 03-outer/02-inner/01-x ]

# Three digits from 100 items.
mkdir many
touch many/n{1..100}
/bin/bash "$RUN" "$here"/many/*
[ -e many/001-n1 ]
[ -e many/010-n10 ]
[ -e many/100-n100 ]

# Cancel changes nothing and says nothing.
pick 'nothing in the list'
/bin/bash "$RUN" "$here/a"
[ -e a ]
/bin/bash "$RUN"
[ ! -e "$STUB/alert" ]

# If our message can't be shown, it fails, so that macOS says something.
pick 'Numbers'
mv "$STUB/bin/osascript" "$STUB/bin/working"
cat > "$STUB/bin/osascript" <<'STUB'
#!/bin/bash
if [ "$1" = "-l" ] || [ "$#" -gt 2 ]; then exec "$STUB/bin/working" "$@"; fi
exit 1
STUB
chmod +x "$STUB/bin/osascript"
if /bin/bash "$RUN" "$here/.hidden"; then exit 1; fi
