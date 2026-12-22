#!/bin/bash
# Runs with $RUN set to run.sh, inside an empty temporary folder.
# A stand-in pbcopy keeps the real clipboard untouched.
set -euo pipefail

mkdir bin
printf '#!/bin/bash\ncat > "%s/clipboard"\n' "$PWD" > bin/pbcopy
chmod +x bin/pbcopy
export PATH="$PWD/bin:$PATH"

/bin/bash "$RUN" "/tmp/a file.txt" "/tmp/-café \$(id).txt"
printf '%s' "/tmp/a file.txt
/tmp/-café \$(id).txt" > expected
cmp expected clipboard

rm clipboard
/bin/bash "$RUN"
[ ! -e clipboard ]
