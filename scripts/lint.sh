#!/bin/bash
# Every check that needs no Mac: rules, shell, workflows and secrets.
# Run scripts/install-tools.sh once first.
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$PWD/.tools:$PATH"

for tool in shellcheck actionlint zizmor gitleaks; do
  command -v "$tool" >/dev/null || { echo "error: $tool is missing; run scripts/install-tools.sh" >&2; exit 1; }
done

python3 scripts/qa.py validate
shellcheck scripts/*.sh .githooks/* actions/*/*.sh
actionlint
zizmor --offline --quiet .github/workflows
gitleaks git --no-banner --redact --log-level warn .
gitleaks dir --no-banner --redact --log-level warn .
echo "All checks passed."
