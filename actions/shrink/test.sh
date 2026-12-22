#!/bin/bash
# Runs with $RUN set to run.sh, inside an empty temporary folder.
# A stand-in osascript picks from the list and records the message instead of showing it.
# sips and PDFKit are the real ones.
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
bytes() { stat -f %z "$1"; }
sides() { sips -g pixelWidth -g pixelHeight "$1" | awk '/pixel/ { printf "%s ", $2 }'; }
fails() { # the message expected, then the selection
  local message="$1"
  shift
  /bin/bash "$RUN" "$@"
  printf '%s\n' "$message" | diff - "$STUB/alert"
  rm "$STUB/alert"
}
make_bmp() { # file, width, height, noisy or plain: noise is hard to compress
  /usr/bin/perl -e '
    my ($file, $w, $h, $kind) = @ARGV;
    srand(1);
    my $row = int(($w * 3 + 3) / 4) * 4;
    my $noise = join "", map { pack "N", int rand 4294967296 } 1 .. $row;
    open my $out, ">:raw", $file or die;
    print $out "BM", pack("VvvV", 54 + $row * $h, 0, 0, 54), pack("VVVvvVVVVVV", 40, $w, $h, 1, 24, 0, $row * $h, 11811, 11811, 0, 0);
    print $out $kind eq "noisy" ? substr($noise, int rand 3 * $row, $row) : "\x80" x $row for 1 .. $h;
  ' "$@"
}
make_pdf() { # file, then an image for each page: text and a link go on the first page
  osascript -l JavaScript - "$@" > /dev/null <<'JS'
ObjC.import('Quartz');
ObjC.import('AppKit');
function run([file, ...images]) {
  const view = $.NSTextView.alloc.initWithFrame($.NSMakeRect(0, 0, 500, 700));
  view.setString('Searchable words');
  const pdf = $.PDFDocument.alloc.initWithData(view.dataWithPDFInsideRect(view.bounds));
  const link = $.PDFAnnotation.alloc.initWithBoundsForTypeWithProperties($.NSMakeRect(10, 10, 90, 20), '/Link', $());
  link.setURL($.NSURL.URLWithString('https://example.com'));
  pdf.pageAtIndex(0).addAnnotation(link);
  images.forEach((image, i) =>
    pdf.insertPageAtIndex($.PDFPage.alloc.initWithImage($.NSImage.alloc.initWithContentsOfFile(image)), i + 1));
  if (!pdf.writeToFile(file)) throw new Error('not written');
}
JS
}
describe_pdf() {
  osascript -l JavaScript - "$1" <<'JS'
ObjC.import('Quartz');
function run(args) {
  const pdf = $.PDFDocument.alloc.initWithURL($.NSURL.fileURLWithPath(args[0]));
  return `${pdf.pageCount} pages, ${pdf.pageAtIndex(0).annotations.count} link, ${pdf.string.js.trim()}`;
}
JS
}

make_bmp big.bmp 2400 1600 noisy # 11.5 MB
make_bmp small.bmp 300 200 plain
cp big.bmp before.bmp
odd="-café \$(id) 100% \"it's\""
line_break=$'two\nlines'

pick 'Below 10 MB'
cp big.bmp "$odd.bmp"
cp big.bmp "$line_break.bmp"
/bin/bash "$RUN" "$here/big.bmp" "$here/$odd.bmp" "$here/$line_break.bmp"
for name in big "$odd" "$line_break"; do [ "$(bytes "./$name-under-10MB.jpg")" -lt 10000000 ]; done
[ "$(sides "$here/big-under-10MB.jpg")" = '2400 1600 ' ] # quality comes down before size
cmp big.bmp before.bmp

# A free name each time.
cp big-under-10MB.jpg first.jpg
/bin/bash "$RUN" "$here/big.bmp"
[ -e big-under-10MB-2.jpg ]
cmp first.jpg big-under-10MB.jpg

fails 'small.bmp: is already below 10 MB' "$here/small.bmp"

# Web size: at most 2,000 pixels, and never enlarged.
pick 'Web size (images only)'
/bin/bash "$RUN" "$here/big.bmp" "$here/small.bmp"
[ "$(sides "$here/big-small.jpg")" = '2000 1333 ' ]
[ "$(sides "$here/small-small.jpg")" = '300 200 ' ]
fails 'small-small.jpg: is already small enough for the web' "$here/small-small.jpg"
[ ! -e small-small-small.jpg ]
sips -s format jpeg -s formatOptions 5 big.bmp --out tight.jpg > /dev/null
fails 'tight.jpg: is already small enough for the web' "$here/tight.jpg" # the copy would be bigger
[ ! -e tight-small.jpg ]
posing=$'posing\n  pixelWidth: 99999 .bmp' # sips prints the name, which mustn't be read as a size
cp small.bmp "$posing"
/bin/bash "$RUN" "$here/$posing"
[ "$(sips -g pixelWidth "$here/${posing%.bmp}-small.jpg" | tail -n 1)" = '  pixelWidth: 300' ]

# PDFs keep their pages, text and links.
sips -s format jpeg -s formatOptions 100 big.bmp --out page.jpg > /dev/null
make_pdf "$here/scan.pdf" page.jpg page.jpg big.bmp
[ "$(bytes scan.pdf)" -gt 5000000 ]
fails 'scan.pdf: is a PDF, and web size is for images only' "$here/scan.pdf"
pick 'Below 5 MB'
cp scan.pdf before.pdf
/bin/bash "$RUN" "$here/scan.pdf"
[ "$(bytes scan-under-5MB.pdf)" -lt 5000000 ]
[ "$(describe_pdf "$here/scan-under-5MB.pdf")" = '4 pages, 1 link, Searchable words' ]
cmp scan.pdf before.pdf

# What it can't do is reported, leaves nothing behind and doesn't stop the rest.
cp scan.pdf last.pdf
/usr/bin/perl -e 'print "not real\n" x 700000' > broken.pdf
cp broken.pdf broken.png
fails $'broken.pdf: could not be read as a PDF\nbroken.png: could not be read as an image' \
  "$here/broken.pdf" "$here/broken.png" "$here/last.pdf"
[ -e last-under-5MB.pdf ]

# If no setting is small enough, there is no file. A stand-in sips always makes a big one.
cat > "$STUB/bin/sips" <<'STUB'
#!/bin/bash
if [ "$1" = -g ]; then exec /usr/bin/sips "$@"; fi
echo "$*" >> "$STUB/sips-calls"
while [ "$1" != --out ]; do shift; done
/usr/bin/perl -e 'print "x" x 6000000' > "$2"
STUB
chmod +x "$STUB/bin/sips"
fails 'big.bmp: could not get below 5 MB' "$here/big.bmp"
[ ! -e big-under-5MB.jpg ]
[ "$(grep -c . "$STUB/sips-calls")" -eq 6 ]
[ "$(grep -c -e '-Z' "$STUB/sips-calls")" -eq 2 ] # only the sizes smaller than the image
rm "$STUB/bin/sips"

# Several pages in one image would be lost.
osascript -l JavaScript - "$here/pages.tiff" big.bmp small.bmp > /dev/null <<'JS'
ObjC.import('AppKit');
function run([file, ...images]) {
  const reps = $(images.map(image => $.NSBitmapImageRep.imageRepWithContentsOfFile(image)));
  $.NSBitmapImageRep.TIFFRepresentationOfImageRepsInArray(reps).writeToFileAtomically(file, true);
}
JS
cp pages.tiff disguised.heic
fails 'disguised.heic: has several pages or frames, and a JPEG can only hold one' "$here/disguised.heic"
fails 'pages.tiff: has several pages or frames, and a JPEG can only hold one' "$here/pages.tiff"

# Cancel changes nothing and says nothing.
find . > "$STUB/list"
pick ''
/bin/bash "$RUN" "$here/big.bmp"
/bin/bash "$RUN"
find . | diff "$STUB/list" -
[ ! -e "$STUB/alert" ]
[ -z "$(find . -name '.shrink*')" ]

# If our message can't be shown, it fails, so that macOS says something.
pick 'Below 5 MB'
mv "$STUB/bin/osascript" "$STUB/bin/working"
cat > "$STUB/bin/osascript" <<'STUB'
#!/bin/bash
if [ "$1" = "-l" ] || [ "$#" -gt 2 ]; then exec "$STUB/bin/working" "$@"; fi
exit 1
STUB
chmod +x "$STUB/bin/osascript"
if /bin/bash "$RUN" "$here/broken.pdf"; then exit 1; fi
