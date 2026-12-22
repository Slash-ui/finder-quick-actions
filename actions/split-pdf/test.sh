#!/bin/bash
# Runs with $RUN set to run.sh, inside an empty temporary folder.
# A stand-in osascript records the message instead of showing it. PDFKit is the real one.
set -euo pipefail

mkdir bin files
export STUB="$PWD"
cat > bin/osascript <<'STUB'
#!/bin/bash
if [ "$1" = "-l" ]; then exec /usr/bin/osascript "$@"; fi
cat > /dev/null
printf '%s\n' "${@:2}" > "$STUB/alert"
STUB
chmod +x bin/osascript
export PATH="$PWD/bin:$PATH"
cd files
here="$PWD"

make_pdf() { # file, pages, password: page 1 is 101 points wide, page 2 is 102 and so on
  osascript -l JavaScript - "$@" > /dev/null <<'JS'
ObjC.import('Quartz');
function run([file, pages, password]) {
  const pdf = $.PDFDocument.alloc.init;
  for (let i = 0; i < Number(pages); i++) {
    const page = $.PDFPage.alloc.init;
    page.setBoundsForBox($.NSMakeRect(0, 0, 101 + i, 200), $.kPDFDisplayBoxMediaBox);
    pdf.insertPageAtIndex(page, i);
  }
  const options = $.NSMutableDictionary.alloc.init;
  if (password) {
    options.setObjectForKey($(password), 'kCGPDFContextUserPassword');
    options.setObjectForKey($(password), 'kCGPDFContextOwnerPassword');
  }
  if (!pdf.writeToURLWithOptions($.NSURL.fileURLWithPath(file), options)) throw new Error('not written');
}
JS
}
widths() { # the page widths of each PDF
  osascript -l JavaScript - "$@" <<'JS'
ObjC.import('Quartz');
function run(files) {
  return files.map(file => {
    const pdf = $.PDFDocument.alloc.initWithURL($.NSURL.fileURLWithPath(file));
    return Array.from({length: Number(pdf.pageCount)}, (_, i) =>
      pdf.pageAtIndex(i).boundsForBox($.kPDFDisplayBoxMediaBox).size.width).join('+');
  }).join(' ');
}
JS
}

make_pdf Report.pdf 3
cp Report.pdf before.pdf
/bin/bash "$RUN" "$here/Report.pdf"
[ "$(ls Report-pages)" = $'Report-01.pdf\nReport-02.pdf\nReport-03.pdf' ]
[ "$(widths "$here"/Report-pages/*)" = "101 102 103" ]
cmp Report.pdf before.pdf

# A folder that exists is left alone.
/bin/bash "$RUN" "$here/Report.pdf"
[ "$(find Report-pages-2 -name "*.pdf" | wc -l)" -eq 3 ]
[ "$(find Report-pages -name "*.pdf" | wc -l)" -eq 3 ]

# Three digits from 100 pages, several files at once and awkward names.
line_break=$'two\nlines'
odd="-café \$(id) 100% \"it's\""
make_pdf "$here/Long.PDF" 100
make_pdf "$here/$odd.pdf" 2
make_pdf "$here/$line_break.pdf" 2
/bin/bash "$RUN" "$here/Long.PDF" "$here/$odd.pdf" "$here/$line_break.pdf"
[ -e Long-pages/Long-001.pdf ]
[ "$(widths "$here/Long-pages/Long-100.pdf")" = 200 ]
[ -e "./$odd-pages/$odd-02.pdf" ]
[ -e "$line_break-pages/$line_break-02.pdf" ]
[ ! -e "$STUB/alert" ]

# What it can't split is reported, and doesn't stop the rest.
make_pdf "$here/single.pdf" 1
make_pdf "$here/locked.pdf" 2 secret
echo 'not a PDF' > damaged.pdf
make_pdf "$here/last.pdf" 2
/bin/bash "$RUN" "$here/single.pdf" "$here/locked.pdf" "$here/damaged.pdf" "$here/last.pdf"
[ -e last-pages/last-02.pdf ]
printf '%s\n' 'single.pdf: has only one page' 'locked.pdf: is protected with a password' \
  'damaged.pdf: could not be read as a PDF' | diff - "$STUB/alert"
[ ! -e single-pages ]
[ ! -e locked-pages ]
[ ! -e damaged-pages ]

mkdir read-only
cp Report.pdf read-only
chmod 500 read-only
/bin/bash "$RUN" "$here/read-only/Report.pdf"
chmod 700 read-only
grep -q 'read-only' "$STUB/alert"

[ -z "$(find . -name '.split-pdf*')" ]
/bin/bash "$RUN"

# If our message can't be shown, it fails, so that macOS says something.
mv "$STUB/bin/osascript" "$STUB/bin/working"
cat > "$STUB/bin/osascript" <<'STUB'
#!/bin/bash
if [ "$1" = "-l" ] || [ "$#" -gt 2 ]; then exec "$STUB/bin/working" "$@"; fi
exit 1
STUB
chmod +x "$STUB/bin/osascript"
if /bin/bash "$RUN" "$here/single.pdf"; then exit 1; fi
