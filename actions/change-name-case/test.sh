#!/bin/bash
# Runs with $RUN set to run.sh, inside an empty temporary folder.
# A stand-in osascript picks from the list and records the message instead of showing it.
set -euo pipefail

mkdir bin files
export STUB="$PWD"
cat > bin/osascript <<'STUB'
#!/bin/bash
if [ "$1" = "-l" ]; then exec /usr/bin/osascript "$@"; fi
if [[ "$(cat)" == *"choose from list"* ]]; then
  cat "$STUB/choice"
else
  printf '%s\n' "${@:2}" > "$STUB/alert"
fi
STUB
chmod +x bin/osascript
export PATH="$PWD/bin:$PATH"
cd files
here="$PWD"

pick() { printf '%s' "$1" > "$STUB/choice"; }
has() { # the exact name, because -e ignores case on most Mac disks
  local item
  for item in * .[!.]*; do [ "$item" != "$1" ] || return 0; done
  echo "no $1; there is:" >&2
  ls -A >&2
  exit 1
}
renames() { # style, name, new name
  pick "$1"
  touch -- "$2"
  /bin/bash "$RUN" "$here/$2"
  has "$3"
  rm -- "$3"
  [ -z "$(ls -A)" ] || { ls -A >&2; exit 1; }
}

original='myClient PDF_report.docx'
renames 'kebab-case' "$original" 'my-client-pdf-report.docx'
renames 'snake_case' "$original" 'my_client_pdf_report.docx'
renames 'camelCase' "$original" 'myClientPdfReport.docx'
renames 'PascalCase' "$original" 'MyClientPdfReport.docx'
renames 'Title Case' "$original" 'My Client PDF Report.docx'
renames 'Sentence case' "$original" 'My client PDF report.docx'
renames 'lowercase' "$original" 'myclient pdf_report.docx'
renames 'UPPERCASE' "$original" 'MYCLIENT PDF_REPORT.docx'
renames 'CONSTANT_CASE' "$original" 'MY_CLIENT_PDF_REPORT.docx'
renames 'Train-Case' "$original" 'My-Client-Pdf-Report.docx'
renames 'dot.case' "$original" 'my.client.pdf.report.docx'

# Only the capitals differ, extensions stay, and dates and versions stay whole.
renames 'lowercase' 'README' 'readme'
renames 'UPPERCASE' 'site Backup.tar.gz' 'SITE BACKUP.tar.gz'
renames 'kebab-case' 'Holiday Photo.JPG' 'holiday-photo.JPG'
renames 'kebab-case' 'My Data.sqlite-wal' 'my-data.sqlite-wal'
renames 'kebab-case' 'My Work.code-workspace' 'my-work.code-workspace'
renames 'kebab-case' 'My Big.7z.001' 'my-big.7z.001'
renames 'kebab-case' 'My Quote v1.2' 'my-quote-v1.2'
renames 'snake_case' 'Quote 2026-12-22 v1.2.pdf' 'quote_2026-12-22_v1.2.pdf'
renames 'kebab-case' 'Report1.2 Final' 'report1.2-final'
renames 'Title Case' 'ANNUAL REPORT.pdf' 'Annual Report.pdf'

# Awkward names
renames 'kebab-case' "-Café \$(id) 100% \"it's\".txt" 'café-id-100-its.txt'
renames 'lowercase' $'Two\nLines.txt' $'two\nlines.txt'
renames 'UPPERCASE' $'e\xcc\x81t\xc3\xa9' $'E\xcc\x81T\xc3\x89' # both ways to write é

# Folders: the dot isn't an extension, unless Finder shows the folder as a file.
pick 'kebab-case'
mkdir -p 'My Site.Old Files' 'My Tool.app' 'Outer One/Inner Two'
touch 'Outer One/Inner Two/A File.txt'
/bin/bash "$RUN" "$here/My Site.Old Files" "$here/My Tool.app" \
  "$here/Outer One" "$here/Outer One/Inner Two" "$here/Outer One/Inner Two/A File.txt"
has my-site-old-files
has my-tool.app
[ -e outer-one/inner-two/a-file.txt ]
[ ! -e "$STUB/alert" ]

# Nothing is overwritten, and one bad file doesn't stop the rest.
echo old > a-b.txt
echo new > 'A B.txt'
touch .Hidden '---.txt' 'Last One.txt'
/bin/bash "$RUN" "$here/A B.txt" "$here/.Hidden" "$here/---.txt" "$here/Last One.txt"
has 'A B.txt'
has .Hidden
has ---.txt
has last-one.txt
[ "$(cat a-b.txt)" = old ]
sort "$STUB/alert" | diff <(printf '%s\n' '---.txt: has no letters or numbers to work with' \
  '.Hidden: is a hidden file, so it was skipped' 'A B.txt: a-b.txt already exists' | sort) -

# If the second step fails, the original name comes back.
cat > "$STUB/bin/mv" <<'STUB'
#!/bin/bash
case "$3" in */stay-put.txt) exit 1 ;; *) exec /bin/mv "$@" ;; esac
STUB
chmod +x "$STUB/bin/mv"
touch 'Stay Put.txt'
/bin/bash "$RUN" "$here/Stay Put.txt"
has 'Stay Put.txt'
rm "$STUB/bin/mv" "$STUB/alert"

# Being told to stop half-way through a rename doesn't leave a hidden file.
cat > "$STUB/bin/mv" <<'STUB'
#!/bin/bash
/bin/mv "$@"
kill -TERM "$PPID"
STUB
chmod +x "$STUB/bin/mv"
touch 'Stop Now.txt'
/bin/bash "$RUN" "$here/Stop Now.txt"
has stop-now.txt
rm "$STUB/bin/mv"

# Cancel changes nothing and says nothing.
pick ''
/bin/bash "$RUN" "$here/Stay Put.txt"
has 'Stay Put.txt'
/bin/bash "$RUN"
[ ! -e "$STUB/alert" ]
[ -z "$(find . -name '.change-name-case*')" ]

# If our message can't be shown, it fails, so that macOS says something.
pick 'kebab-case'
mv "$STUB/bin/osascript" "$STUB/bin/working"
cat > "$STUB/bin/osascript" <<'STUB'
#!/bin/bash
if [ "$1" = "-l" ] || [ "$#" -gt 2 ]; then exec "$STUB/bin/working" "$@"; fi
exit 1
STUB
chmod +x "$STUB/bin/osascript"
if /bin/bash "$RUN" "$here/.Hidden"; then exit 1; fi
