#!/bin/bash
# Runs with $RUN set to run.sh, inside an empty temporary folder.
# A stand-in osascript records the message instead of showing it, and keeps the real Bin out of it.
set -euo pipefail

mkdir bin files
export STUB="$PWD"
cat > bin/osascript <<'STUB'
#!/bin/bash
script=$(cat)
if [ "$1" != "-l" ]; then
  printf '%s\n' "${@:2}" > "$STUB/alert"
elif [[ "$script" == *trashItem* ]]; then
  [ ! -e "$STUB/no-bin" ] && mv "$4" "$STUB/binned"
else
  printf '%s' "$script" | /usr/bin/osascript "$@"
fi
STUB
chmod +x bin/osascript
export PATH="$PWD/bin:$PATH"
cd files
here="$PWD"

makes() { # new name, then the item to copy
  [ ! -e "$1" ]
  /bin/bash "$RUN" "$here/$2"
  [ -e "$1" ] || [ -L "$1" ] || { echo "no $1 from $2" >&2; exit 1; }
}

echo one > Quote.docx
makes Quote_v2.docx Quote.docx
cmp Quote.docx Quote_v2.docx
makes Quote_v3.docx Quote_v2.docx
makes Quote_v4.docx Quote.docx # 2 and 3 are taken

touch Plan_v09.txt Backup.tar.gz LICENCE 'Report v1.2' .env _v3 Song.MP3
makes Plan_v10.txt Plan_v09.txt
makes Backup_v2.tar.gz Backup.tar.gz
makes LICENCE_v2 LICENCE
touch Data.sqlite-wal Big.7z.001
makes Data_v2.sqlite-wal Data.sqlite-wal
makes Big_v2.7z.001 Big.7z.001
makes 'Report v1.2_v2' 'Report v1.2'
makes .env_v2 .env
makes _v3_v2 _v3
makes Song_v2.MP3 Song.MP3

# Folders: a dot in the name isn't an extension, unless Finder shows the folder as a file.
mkdir -p 'Site.old files/a' Site.old Tool.app
echo in > 'Site.old files/a/b'
makes 'Site.old files_v2' 'Site.old files'
cmp 'Site.old files/a/b' 'Site.old files_v2/a/b'
makes Site.old_v2 Site.old
makes Tool_v2.app Tool.app

# Awkward names
line_break=$'two\nlines'
odd="-café \$(id) 100% \"it's\""
touch -- "$odd.txt" "$line_break.txt"
makes "${odd}_v2.txt" "$odd.txt"
makes "${line_break}_v2.txt" "$line_break.txt"

# Modified dates, permissions and links are kept.
echo x > old.sh
chmod 750 old.sh
touch -t 202001020304 old.sh
ln -s nowhere link
makes old_v2.sh old.sh
[ "$(stat -f '%Lp %m' old.sh)" = "$(stat -f '%Lp %m' old_v2.sh)" ]
makes link_v2 link
[ "$(readlink link_v2)" = nowhere ]

# A locked file gives a copy that can be edited.
touch locked.txt
chflags uchg locked.txt
makes locked_v2.txt locked.txt
chflags nouchg locked.txt
echo editable > locked_v2.txt

# Nor does a rule against deleting the original get in the way.
mkdir kept
touch kept/a kept.txt
trap 'chmod -N "$here/kept" "$here/kept.txt"' EXIT # or the test folder couldn't be deleted
chmod +a 'everyone deny delete' kept kept.txt
makes kept_v2 kept
makes kept_v2.txt kept.txt
rm kept_v2.txt
[ -z "$(find . -name 'Unfinished*')" ]

# If another run takes the name at the last moment, the copy doesn't end up inside that one.
cat > "$STUB/bin/mv" <<'STUB'
#!/bin/bash
[ -e "$STUB/raced" ] || { touch "$STUB/raced"; mkdir "$3"; }
exec /bin/mv "$@"
STUB
chmod +x "$STUB/bin/mv"
mkdir Race
touch Race/a
makes Race_v3 Race
[ -e Race_v3/a ]
[ -z "$(ls -A Race_v2)" ]
rm "$STUB/bin/mv"

# Being told to stop leaves nothing unfinished.
cat > "$STUB/bin/cp" <<'STUB'
#!/bin/bash
/bin/cp "$@"
kill -TERM "$PPID"
STUB
chmod +x "$STUB/bin/cp"
touch Stop.txt
if /bin/bash "$RUN" "$here/Stop.txt"; then exit 1; fi
[ ! -e Stop_v2.txt ]
[ -z "$(find . -name 'Unfinished*')" ]
rm "$STUB/bin/cp"

# A name held by a broken link isn't free.
touch Memo.txt
ln -s nowhere Memo_v2.txt
makes Memo_v3.txt Memo.txt
[ ! -e "$STUB/alert" ]

# One bad file doesn't stop the rest, and nothing unfinished is left.
mkdir mixed
touch secret.txt last.txt mixed/fine mixed/secret
chmod 000 secret.txt mixed/secret
/bin/bash "$RUN" "$here/secret.txt" "$here/mixed" "$here/last.txt"
[ -e last_v2.txt ]
[ ! -e secret_v2.txt ]
[ ! -e mixed_v2 ]
[ -e "$STUB/binned/fine" ]
grep -q '^secret.txt: could not be copied$' "$STUB/alert"
grep -q '^mixed: .* is in the Bin$' "$STUB/alert"
[ -z "$(find . -name 'Unfinished*')" ]

# If the Bin can't be used, say where the unfinished copy is.
touch "$STUB/no-bin"
/bin/bash "$RUN" "$here/mixed"
grep -q '^mixed: .*Please delete "Unfinished copy' "$STUB/alert"
[ ! -e mixed_v2 ]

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
