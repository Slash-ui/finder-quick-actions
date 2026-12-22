#!/bin/bash
# Downloads the scanners into .tools/, each pinned by version and SHA-256.
# To update one, change its version and both checksums in the same commit.
set -euo pipefail
cd "$(dirname "$0")/.."

case "$(uname -s)-$(uname -m)" in
  Darwin-arm64) platform=mac ;;
  Linux-x86_64) platform=linux ;;
  *) echo "error: no pinned tools for $(uname -s) $(uname -m)" >&2; exit 1 ;;
esac

mkdir -p .tools
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# fetch <tool> <url for mac> <sha256> <url for linux> <sha256>
fetch() {
  local tool=$1 url=$2 sum=$3
  if [ "$platform" = linux ]; then url=$4 sum=$5; fi
  mkdir "$work/$tool"
  curl --proto '=https' --tlsv1.2 -fsSL --retry 3 -o "$work/$tool.tar.gz" "https://github.com/$url"
  echo "$sum  $work/$tool.tar.gz" | shasum -a 256 -c - >/dev/null
  tar -xzf "$work/$tool.tar.gz" -C "$work/$tool"
  find "$work/$tool" -type f -name "$tool" -exec install -m 755 {} ".tools/$tool" \;
  test -x ".tools/$tool"
  echo "installed .tools/$tool"
}

base=koalaman/shellcheck/releases/download/v0.12.0/shellcheck-v0.12.0
fetch shellcheck \
  "$base.darwin.aarch64.tar.gz" c014f7e5f766d68c9ce6f2cd322f8c2b7e531dc7ad7f008b30ec76b6d606a307 \
  "$base.linux.x86_64.tar.gz" 11b3672390576d2dc9d7172d52d51a90f917100b07e0f840a1a96bcc6bc9294e

base=gitleaks/gitleaks/releases/download/v8.30.1/gitleaks_8.30.1
fetch gitleaks \
  "${base}_darwin_arm64.tar.gz" b40ab0ae55c505963e365f271a8d3846efbc170aa17f2607f13df610a9aeb6a5 \
  "${base}_linux_x64.tar.gz" 551f6fc83ea457d62a0d98237cbad105af8d557003051f41f3e7ca7b3f2470eb

base=rhysd/actionlint/releases/download/v1.7.12/actionlint_1.7.12
fetch actionlint \
  "${base}_darwin_arm64.tar.gz" aba9ced2dee8d27fecca3dc7feb1a7f9a52caefa1eb46f3271ea66b6e0e6953f \
  "${base}_linux_amd64.tar.gz" 8aca8db96f1b94770f1b0d72b6dddcb1ebb8123cb3712530b08cc387b349a3d8

base=zizmorcore/zizmor/releases/download/v1.33.1/zizmor
fetch zizmor \
  "$base-aarch64-apple-darwin.tar.gz" 68516d45723aac36e9c87c47d56e8418009fcb919c6ceb44514d85b9d0c1c011 \
  "$base-x86_64-unknown-linux-gnu.tar.gz" 3e6a301c7a820a2501915f5a9de8c0486da82bdec7965f068477538a98743d43
