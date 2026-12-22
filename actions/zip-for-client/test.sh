#!/bin/bash
# Runs with $RUN set to run.sh, inside an empty temporary folder.
# A stand-in osascript records the message instead of showing it.
set -euo pipefail

mkdir bin files
export STUB="$PWD"
cat > bin/osascript <<'STUB'
#!/bin/bash
cat > /dev/null
printf '%s\n' "${@:2}" > "$STUB/alert"
STUB
chmod +x bin/osascript
export PATH="$PWD/bin:$PATH"
cd files
here="$PWD"

holds() { # zip, then every name it should hold, in order
  local zip="$1"
  shift
  diff <(printf '%s\n' "$@") <(zipinfo -1 "$zip" | LC_ALL=C sort)
}
fails() { # words in the message, then the selection
  local words="$1"
  shift
  /bin/bash "$RUN" "$@"
  grep -q "$words" "$STUB/alert"
}

mkdir -p site/.git/objects site/node_modules/x site/src/node_modules site/.env.d site/sub site/.github
touch site/.git/config site/node_modules/x/y site/src/node_modules/z site/.DS_Store site/src/.DS_Store \
  site/.env site/src/.env.local site/.env.d/keys site/index.html site/src/my.env site/src/environment \
  site/.gitignore site/.github/ci.yml
echo 'gitdir: elsewhere' > site/sub/.git
echo secret > outside.txt
ln -s ../outside.txt site/link
/bin/bash "$RUN" "$here/site"
holds site.zip site/ site/.github/ site/.github/ci.yml site/.gitignore site/index.html site/link \
  site/src/ site/src/environment site/src/my.env site/sub/
[ "$(unzip -p site.zip site/link)" = "../outside.txt" ] # the link, not what it points to

# A free name each time, never the old zip.
cp site.zip before.zip
/bin/bash "$RUN" "$here/site"
/bin/bash "$RUN" "$here/site"
[ -e 'site 2.zip' ]
[ -e 'site 3.zip' ]
cmp before.zip site.zip

# Several items, with awkward names. The brackets must not act as a pattern.
line_break=$'two\nlines'
touch -- "-café \$(id) 100% \"it's\".txt" 'a[bc]*.txt' ab.txt "$line_break" @
/bin/bash "$RUN" "$here/-café \$(id) 100% \"it's\".txt" "$here/a[bc]*.txt" "$here/@" "$here/$line_break"
mkdir out
ditto -x -k Archive.zip out
[ -e "out/-café \$(id) 100% \"it's\".txt" ]
[ -e 'out/a[bc]*.txt' ]
[ -e out/@ ]
[ -e "out/$line_break" ]
[ ! -e out/ab.txt ]
[ ! -e "$STUB/alert" ]

# Directly selected, they are still left out.
touch .env .env.production
mkdir node_modules
touch node_modules/a
fails 'no zip was made' "$here/.env" "$here/.env.production" "$here/node_modules"
[ ! -e 'Archive 2.zip' ]
/bin/bash "$RUN" "$here/.env" "$here/ab.txt"
holds 'Archive 2.zip' ab.txt

fails 'one folder' "$here/ab.txt" "$here/site/index.html"

# Capitals don't get them in.
mkdir -p capitals/.GIT
touch capitals/.ENV capitals/.Env.local capitals/.GIT/config capitals/.envrc
/bin/bash "$RUN" "$here/capitals"
holds capitals.zip capitals/ capitals/.envrc

# A zip that would be missing something isn't made.
mkdir partly
touch partly/ok partly/secret
chmod 000 partly/secret
fails 'could not be read' "$here/partly"
[ ! -e partly.zip ]
mkdir -p shut/inner shut-inside/node_modules/inner
chmod 000 shut/inner shut-inside/node_modules/inner
fails 'could not be read' "$here/shut"
fails 'could not be read' "$here/shut/inner"
[ ! -e shut.zip ]
/bin/bash "$RUN" "$here/shut-inside" # it would be left out anyway
holds shut-inside.zip shut-inside/
chmod 700 shut/inner shut-inside/node_modules/inner
fails 'could not be read' "$here/ab.txt" "$here/gone.txt"

mkdir read-only
touch read-only/a
chmod 500 read-only
fails "can't be written" "$here/read-only/a"
chmod 700 read-only

[ -z "$(find . -name '.zip-for-client*')" ]
/bin/bash "$RUN"

# If our message can't be shown, it fails, so that macOS says something.
mv "$STUB/bin/osascript" "$STUB/bin/working"
cat > "$STUB/bin/osascript" <<'STUB'
#!/bin/bash
if [ "$1" = "-l" ] || [ "$#" -gt 2 ]; then exec "$STUB/bin/working" "$@"; fi
exit 1
STUB
chmod +x "$STUB/bin/osascript"
if /bin/bash "$RUN" "$here/gone.txt"; then exit 1; fi
