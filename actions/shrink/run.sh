#!/bin/bash
# Saves a smaller copy of each selected image or PDF, below the size picked from a list.
# Uses only macOS's own tools: sips for images, and a Quartz filter for PDFs.
set -euo pipefail
export LC_ALL=en_US.UTF-8

[ "$#" -gt 0 ] || exit 0

choice=$(osascript - "Below 10 MB" "Below 5 MB" "Web size (images only)" <<'APPLESCRIPT'
on run choices
  tell current application to activate
  set picked to choose from list choices with title "Shrink" with prompt "How small should the copy be?" default items {item 1 of choices} OK button name "Shrink"
  if picked is false then return ""
  return item 1 of picked
end run
APPLESCRIPT
)
case "$choice" in
  "") exit 0 ;;
  "Below 10 MB") megabytes=10 ;;
  "Below 5 MB") megabytes=5 ;;
  "Web size"*) megabytes=0 ;;
  *) exit 1 ;;
esac
limit=$((megabytes * 1000000)) # 1 MB is 1,000,000 bytes, as Finder shows it

exists() { [ -e "$1" ] || [ -L "$1" ]; }
bytes() { stat -L -f %z "$1"; }

longest_side() {
  # The last two lines only: the first is the path, which could hold anything.
  sips -g pixelWidth -g pixelHeight "$1" 2>/dev/null | tail -n 2 |
    awk '/^ +pixel/ { if ($2 + 0 > most) most = $2 + 0 } END { print most + 0 }'
}

# A JPEG holds one picture, so the other pages or frames would be lost.
picture_count() {
  osascript -l JavaScript - "$1" 2>/dev/null <<'JS'
ObjC.import('ImageIO');
function run(args) {
  return $.CGImageSourceGetCount($.CGImageSourceCreateWithURL($.NSURL.fileURLWithPath(args[0]), null));
}
JS
}

save_jpeg() { # image, new file, quality, longest side allowed (0 for any), longest side now
  local options=(-s format jpeg -s formatOptions "$3")
  if [ "$4" -gt 0 ] && [ "$5" -gt "$4" ]; then options+=(-Z "$4"); fi
  sips "${options[@]}" "$1" --out "$2" >/dev/null 2>&1 && [ -s "$2" ]
}

# These print nothing if they worked, or what went wrong.
shrink_image() { # image, new file
  local longest step enough
  longest=$(longest_side "$1")
  if [ "$longest" -eq 0 ]; then printf 'could not be read as an image'; return; fi
  if [ "$(picture_count "$1" || echo 0)" -gt 1 ]; then
    printf 'has several pages or frames, and a JPEG can only hold one'
    return
  fi
  if [ "$megabytes" -eq 0 ]; then
    if ! save_jpeg "$1" "$2" 75 2000 "$longest"; then
      printf 'could not be saved as a smaller image'
      return
    fi
    # Saving again loses some quality, so without fewer pixels it has to save at least a tenth.
    enough=$(bytes "$1")
    [ "$longest" -gt 2000 ] || enough=$((enough * 9 / 10))
    [ "$(bytes "$2")" -lt "$enough" ] || printf 'is already small enough for the web'
    return
  fi
  # Quality first, then size. The first that fits is the best one.
  for step in 85:0 70:0 75:4000 70:3000 65:2000 60:1400; do
    if ! save_jpeg "$1" "$2" "${step%:*}" "${step#*:}" "$longest"; then
      printf 'could not be saved as a smaller image'
      return
    fi
    if [ "$(bytes "$2")" -lt "$limit" ]; then return; fi
  done
  printf 'could not get below %s MB' "$megabytes"
}

# Lowers the resolution of the pictures in a PDF. Text, links and bookmarks stay as they are.
shrink_pdf() { # PDF, new file
  if [ "$megabytes" -eq 0 ]; then printf 'is a PDF, and web size is for images only'; return; fi
  osascript -l JavaScript - "$1" "$2" "$limit" "could not get below $megabytes MB" 2>/dev/null <<'JS' ||
ObjC.import('Quartz');
function run([source, output, limit, tooBig]) {
  const open = path => $.PDFDocument.alloc.initWithURL($.NSURL.fileURLWithPath(path));
  const pdf = open(source);
  if (pdf.isNil() || Number(pdf.pageCount) < 1) return 'could not be read as a PDF';
  if (pdf.isLocked || pdf.isEncrypted) return 'is protected with a password';
  // Dots per inch and JPEG quality, from best to smallest.
  for (const [dpi, quality] of [[200, 0.6], [150, 0.5], [110, 0.4], [72, 0.3]]) {
    const filter = $.QuartzFilter.quartzFilterWithProperties($({
      Domains: {Applications: true, Printing: true},
      FilterType: 1,
      Name: 'Shrink',
      FilterData: {ColorSettings: {ImageSettings: {
        'Compression Quality': quality,
        ImageCompression: 'ImageJPEGCompress',
        ImageScaleSettings: {ImageResolution: dpi, ImageScaleInterpolate: true},
      }}},
    }));
    const options = $.NSMutableDictionary.alloc.init;
    options.setObjectForKey(filter, 'QuartzFilter');
    const data = pdf.dataRepresentationWithOptions(options);
    if (data.isNil() || Number(data.length) === 0) return 'could not be made into a smaller PDF';
    if (Number(data.length) >= Number(limit)) continue;
    // PDFKit's own way to write a file reports success on a full disk, so save the data ourselves.
    if (!data.writeToFileAtomically(output, true)) return 'could not be saved. Check that the disk has enough space';
    const small = open(output);
    if (small.isNil() || Number(small.pageCount) !== Number(pdf.pageCount)) return 'could not be made into a smaller PDF';
    return '';
  }
  return tooBig;
}
JS
    printf 'could not be saved as a smaller PDF'
}

problems=()
work=""
trap 'rm -f "$work"' EXIT
for file in "$@"; do
  name="${file##*/}"
  if [ ! -f "$file" ] || [ ! -r "$file" ]; then
    problems+=("$name: could not be read")
    continue
  fi
  if [ "$megabytes" -gt 0 ] && [ "$(bytes "$file")" -lt "$limit" ]; then
    problems+=("$name: is already below $megabytes MB")
    continue
  fi
  kind=image
  ext=jpg
  case "$name" in *.[Pp][Dd][Ff]) kind=pdf ext=pdf ;; esac

  # Work under a temporary name, so the final name only ever holds a finished copy.
  work="${file%/*}/.shrink-$$-$RANDOM.$ext"
  while exists "$work"; do work="${file%/*}/.shrink-$$-$RANDOM.$ext"; done
  problem=$("shrink_$kind" "$file" "$work")
  if [ -z "$problem" ]; then
    base="$name"
    case "$name" in ?*.*) base="${name%.*}" ;; esac
    label="under-${megabytes}MB"
    [ "$megabytes" -gt 0 ] || label="small"
    output="${file%/*}/$base-$label.$ext"
    number=2
    while exists "$output"; do
      output="${file%/*}/$base-$label-$number.$ext"
      number=$((number + 1))
    done
    mv -n "$work" "$output" 2>/dev/null || true
    if ! exists "$work"; then continue; fi
    problem="the smaller copy could not be saved"
  fi
  rm -f "$work"
  problems+=("$name: $problem")
done

# Tell the person, then finish normally: after an error, macOS would add a second message that says nothing useful.
if [ "${#problems[@]}" -gt 0 ]; then
  message=$(printf '%s\n' "${problems[@]:0:10}")
  [ "${#problems[@]}" -le 10 ] || message+=$'\n'"and $((${#problems[@]} - 10)) more"
  osascript - "$message" >/dev/null <<'APPLESCRIPT' || exit 1
on run argv
  tell current application to activate
  display alert "Shrink" message (item 1 of argv)
end run
APPLESCRIPT
fi
