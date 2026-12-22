#!/bin/bash
# Saves each page of the selected PDFs as its own file: Report-pages/Report-01.pdf and so on.
set -euo pipefail
export LC_ALL=en_US.UTF-8

exists() { [ -e "$1" ] || [ -L "$1" ]; }

# Writes the pages with macOS's own PDFKit, which copies them without recompressing.
# Prints "done", or why it couldn't. If it fails it removes the pages it wrote.
write_pages() { # PDF, folder, start of each name
  osascript -l JavaScript - "$@" 2>/dev/null <<'JS'
ObjC.import('Quartz');
function run([source, folder, base]) {
  const pdf = $.PDFDocument.alloc.initWithURL($.NSURL.fileURLWithPath(source));
  if (pdf.isNil()) return 'could not be read as a PDF';
  if (pdf.isLocked || pdf.isEncrypted) return 'is protected with a password';
  const total = Number(pdf.pageCount);
  if (total < 1) return 'could not be read as a PDF';
  if (total === 1) return 'has only one page';
  const width = Math.max(2, String(total).length);
  const written = [];
  for (let i = 0; i < total; i++) {
    const file = `${folder}/${base}-${String(i + 1).padStart(width, '0')}.pdf`;
    written.push(file);
    const page = pdf.pageAtIndex(i);
    const single = $.PDFDocument.alloc.init;
    if (!page.isNil()) single.insertPageAtIndex(page.copy, 0);
    // PDFKit's own writeToFile reports success on a full disk, so save the data ourselves.
    const data = Number(single.pageCount) === 1 ? single.dataRepresentation : $();
    if (data.isNil() || Number(data.length) === 0 || !data.writeToFileAtomically(file, true)) {
      written.forEach(path => $.NSFileManager.defaultManager.removeItemAtPathError(path, null));
      return `could not be split at page ${i + 1}. Check that the disk has enough space`;
    }
  }
  return 'done';
}
JS
}

split() { # prints nothing if it worked, or what went wrong
  local file="$1" folder="${1%/*}" base="${1##*/}" work output result number=2
  case "$base" in ?*.[Pp][Dd][Ff]) base="${base%.*}" ;; esac

  # Work under a temporary name, so a folder with the final name always has every page.
  work="$folder/.split-pdf-$$-$RANDOM"
  mkdir "$work" 2>/dev/null || { printf 'could not be split, because its folder is read-only'; return; }
  result=$(write_pages "$file" "$work" "$base") || result="could not be split"
  if [ "$result" = "done" ]; then
    output="$folder/$base-pages"
    while exists "$output"; do
      output="$folder/$base-pages-$number"
      number=$((number + 1))
    done
    mv -n "$work" "$output" 2>/dev/null || true
    if ! exists "$work"; then return; fi
    result="was split, but the new folder could not be named. The pages are in the hidden folder ${work##*/}"
  else
    rmdir "$work" 2>/dev/null || result="$result. Unfinished pages are in the hidden folder ${work##*/}"
  fi
  printf '%s' "$result"
}

problems=()
for file in "$@"; do
  problem=$(split "$file")
  [ -z "$problem" ] || problems+=("${file##*/}: $problem")
done

# Tell the person, then finish normally: after an error, macOS would add a second message that says nothing useful.
if [ "${#problems[@]}" -gt 0 ]; then
  message=$(printf '%s\n' "${problems[@]:0:10}")
  [ "${#problems[@]}" -le 10 ] || message+=$'\n'"and $((${#problems[@]} - 10)) more"
  osascript - "$message" >/dev/null <<'APPLESCRIPT' || exit 1
on run argv
  tell current application to activate
  display alert "Split PDF" message (item 1 of argv)
end run
APPLESCRIPT
fi
