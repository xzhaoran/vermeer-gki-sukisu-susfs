#!/usr/bin/env bash
#
# Build the installable NoMount add-on zip for the built-in (metamodule-free) setup.
#
#   ./addon/nomount/build.sh
#
# Fetches upstream NoMount, keeps only bin/nm-<arch> + webroot/, drops
# metamount.sh / post-fs-data.sh / lkm / updateJson, then zips the module.
#
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
WORK=${WORK:-"$ROOT/.work/nomount-addon"}
REL=${REL:-"$ROOT/release"}
API=${API:-https://api.github.com/repos/maxsteeel/nomount/releases/latest}

log() { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
die() { printf '\033[1;31merror: %s\033[0m\n' "$*" >&2; exit 1; }

for t in curl unzip zip python3; do command -v "$t" >/dev/null || die "missing host tool: $t"; done
mkdir -p "$WORK" "$REL"

log "query latest upstream release"
json=$(curl -fsSL "$API")
url=$(printf '%s' "$json" | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["assets"][0]["browser_download_url"])')
ver=$(printf '%s' "$json" | python3 -c 'import json,sys; print(json.load(sys.stdin)["tag_name"].lstrip("v"))')
[ -n "$url" ] || die "cannot resolve upstream asset url"
log "upstream: $ver -> $url"

zip_path="$WORK/NoMount-$ver.zip"
[ -s "$zip_path" ] || curl -fL --retry 3 -o "$zip_path" "$url"

log "stage module"
stage="$WORK/module"
rm -rf "$stage"; mkdir -p "$stage/bin" "$stage/webroot"
unzip -q -o "$zip_path" -d "$WORK/extract"
for a in arm64 x86_64 arm; do
  [ -f "$WORK/extract/bin/nm-$a" ] && cp -f "$WORK/extract/bin/nm-$a" "$stage/bin/nm-$a"
done
[ -d "$WORK/extract/webroot" ] && cp -a "$WORK/extract/webroot/." "$stage/webroot/"

cp -f "$HERE/module.prop"    "$stage/module.prop"
cp -f "$HERE/customize.sh"   "$stage/customize.sh"
cp -f "$HERE/service.sh"     "$stage/service.sh"
cp -f "$HERE/uninstall.sh"   "$stage/uninstall.sh"
printf 'vermeer builtin packaging of NoMount %s\n' "$ver" > "$stage/.packaging"

out="$REL/NoMount-vermeer-$ver.zip"
rm -f "$out"
( cd "$stage" && zip -qr "$out" . -x '.*' )
log "done: $out"
printf 'sha256: '; sha256sum "$out" | cut -d' ' -f1
