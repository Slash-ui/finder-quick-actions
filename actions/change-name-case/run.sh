#!/bin/bash
# Renames each selected item in the style picked from a list. The extension stays as it is.
set -euo pipefail
export LC_ALL=en_US.UTF-8

[ "$#" -gt 0 ] || exit 0

exists() { [ -e "$1" ] || [ -L "$1" ]; }

# Finish normally after this: after an error, macOS would add a second message that says nothing useful.
show_message() {
  osascript - "$1" >/dev/null <<'APPLESCRIPT' || exit 1
on run argv
  tell current application to activate
  display alert "Change Name Case" message (item 1 of argv)
end run
APPLESCRIPT
}

# Some documents and every app are folders that Finder shows as one file.
is_plain_folder() {
  [ -d "$1" ] && [ ! -L "$1" ] || return 1
  [ "$(osascript -l JavaScript - "$1" <<'JS'
ObjC.import('AppKit');
function run(args) { return $.NSWorkspace.sharedWorkspace.isFilePackageAtPath(args[0]); }
JS
  )" = "false" ]
}

# Sets base and ext. A plain folder has no extension, whatever dots are in its name.
split_name() {
  base="${1##*/}"
  ext=""
  if is_plain_folder "$1"; then return; fi
  # In turn: .tar.gz, part numbers such as .7z.001, .sqlite-wal, then anything with a letter in it.
  if [[ "$base" =~ ^(.+)(\.[Tt][Aa][Rr]\.[A-Za-z0-9]+)$ ]] ||
    [[ "$base" =~ ^(.+)(\.[A-Za-z0-9]?[A-Za-z][A-Za-z0-9]*\.[0-9]{3})$ ]] ||
    [[ "$base" =~ ^(.+)(\.[A-Za-z][A-Za-z0-9]*(-[A-Za-z0-9]+)+)$ ]] ||
    { [[ "$base" =~ ^(.+)(\.[A-Za-z0-9]{1,15})$ ]] && [[ "${BASH_REMATCH[2]}" == *[A-Za-z]* ]]; }; then
    base="${BASH_REMATCH[1]}"
    ext="${BASH_REMATCH[2]}"
  fi
}

# Prints the name in the new style, or nothing if it has no letters or numbers.
convert() { # style, name
  perl -CSA -e '
    my ($style, $s) = @ARGV;
    exit unless $s =~ /[\p{L}\p{N}]/;
    if ($style eq "lowercase") { print lc $s; exit }
    if ($style eq "UPPERCASE") { print uc $s; exit }

    # Split into words: at capitals (myClient, PDFReport) and at anything that is not a
    # letter or number, but keep dates (2026-12-22) and versions (v1.2) whole.
    my $shouting = $s !~ /\p{Ll}/;
    $s =~ s/(\p{Ll}\p{M}*)(\p{Lu})/$1 $2/g;
    $s =~ s/(\p{Lu})(\p{Lu}\p{M}*\p{Ll})/$1 $2/g;
    my @w = $s =~ /\d{4}-\d{2}-\d{2}(?!\d)|[\p{L}\p{M}\p{N}\x27\x{2019}]+(?:(?<=\d)\.\d+)*/g;

    # Title Case and Sentence case keep words such as PDF, unless the whole name is in capitals.
    my $cap = sub { ucfirst lc $_[0] };
    my $keep = sub { !$shouting && $_[0] =~ /^\p{Lu}[\p{Lu}\p{N}]+$/ };
    if ($style eq "Title Case") {
      print join " ", map { $keep->($_) ? $_ : $cap->($_) } @w;
      exit;
    }
    if ($style eq "Sentence case") {
      my $first = 1;
      print join " ", map {
        my $word = $keep->($_) ? $_ : $first && /^\p{L}/ ? $cap->($_) : lc $_;
        $first = 0 if /^\p{L}/ && !/^[vV]\d/;
        $word;
      } @w;
      exit;
    }

    s/[\x27\x{2019}]//g for @w;
    @w = grep { length } @w;
    if    ($style eq "kebab-case")    { print join "-", map { lc } @w }
    elsif ($style eq "snake_case")    { print join "_", map { lc } @w }
    elsif ($style eq "dot.case")      { print join ".", map { lc } @w }
    elsif ($style eq "CONSTANT_CASE") { print join "_", map { uc } @w }
    elsif ($style eq "Train-Case")    { print join "-", map { $cap->($_) } @w }
    elsif ($style eq "PascalCase")    { print join "",  map { $cap->($_) } @w }
    elsif ($style eq "camelCase")     { my $i = 0; print join "", map { $i++ ? $cap->($_) : lc } @w }
  ' -- "$1" "$2"
}

if ! command -v perl >/dev/null; then
  show_message "This action needs perl, which this Mac doesn't have. Nothing was renamed."
  exit 0
fi

style=$(osascript - "kebab-case" "snake_case" "camelCase" "PascalCase" "Title Case" "Sentence case" \
  "lowercase" "UPPERCASE" "CONSTANT_CASE" "Train-Case" "dot.case" <<'APPLESCRIPT'
on run styles
  tell current application to activate
  set picked to choose from list styles with title "Change Name Case" with prompt "Choose a style:" default items {item 1 of styles} OK button name "Rename"
  if picked is false then return ""
  return item 1 of picked
end run
APPLESCRIPT
)
[ -n "$style" ] || exit 0

problems=()
trap '' HUP INT TERM # stopping between the two steps of a rename would leave a hidden file
# In reverse order, so something inside a selected folder is renamed before the folder is.
while IFS= read -r -d '' file; do
  folder="${file%/*}"
  name="${file##*/}"
  if [[ "$name" == .* ]]; then
    problems+=("$name: is a hidden file, so it was skipped")
    continue
  fi
  split_name "$file"
  new=$(convert "$style" "$base") || new=""
  if [ -z "$new" ]; then
    problems+=("$name: has no letters or numbers to work with")
    continue
  fi
  new="$new$ext"
  target="$folder/$new"
  [ "$new" != "$name" ] || continue
  if exists "$target" && [ ! "$target" -ef "$file" ]; then
    problems+=("$name: $new already exists")
    continue
  fi

  # Two steps, because Mac disks usually treat "File" and "file" as the same name.
  step="$folder/.change-name-case-$$-$RANDOM"
  mv -n "$file" "$step" 2>/dev/null || true
  if exists "$file"; then
    problems+=("$name: could not be renamed")
    continue
  fi
  exists "$target" || mv -n "$step" "$target" 2>/dev/null || true
  if exists "$step"; then
    mv -n "$step" "$file" 2>/dev/null || true
    if exists "$step"; then
      problems+=("$name: could not be renamed and is now called ${step##*/}")
    else
      problems+=("$name: could not be renamed")
    fi
  fi
done < <(printf '%s\0' "$@" | LC_ALL=C sort -rz)
trap - HUP INT TERM

if [ "${#problems[@]}" -gt 0 ]; then
  message=$(printf '%s\n' "${problems[@]:0:10}")
  [ "${#problems[@]}" -le 10 ] || message+=$'\n'"and $((${#problems[@]} - 10)) more"
  show_message "$message"
  exit 0
fi
