#!/usr/bin/env bash
# Offline packager for the vermeer LKM variant of NoMount.
# Inputs are vendored under addon/nomount/: upstream v2.4.0 nm/WebUI/loader,
# and the matching lkm/nomount.ko compiled for the v2.1.1 no-NOMOUNT kernel.
#   ./addon/nomount/build.sh
# Output: release/NoMount-v2.4.0-vermeer-lkm1.zip (deterministic, no network).
set -euo pipefail
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
REL=${REL:-"$ROOT/release"}
VERSION=v2.4.0-vermeer-lkm1
mkdir -p "$REL"
out="$REL/NoMount-$VERSION.zip"
rm -f "$out"
PY=${PYTHON:-python3}
[ -x "$(command -v "$PY" 2>/dev/null || true)" ] || { echo "missing python interpreter: $PY" >&2; exit 1; }
"$PY" - "$HERE" "$out" <<'PY'
import os, sys, zipfile
root, out = sys.argv[1:3]
files = []
for base, dirs, names in os.walk(root):
    relbase = os.path.relpath(base, root).replace(os.sep, '/')
    if relbase == 'dist':
        dirs[:] = []
        continue
    if relbase == '.git':
        dirs[:] = []
        continue
    dirs[:] = sorted(dirs)
    for n in sorted(names):
        rel = n if relbase == '.' else relbase + '/' + n
        if rel in ('README.md', 'build.sh'):
            continue
        files.append((os.path.join(base, n), rel))
with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as z:
    for p, rel in files:
        zi = zipfile.ZipInfo(rel, date_time=(2026, 12, 26, 0, 0, 0))
        exe = rel.endswith('.sh') or rel in ('bin/nm-arm64', 'lkm/lkmloader')
        zi.external_attr = (0o100755 if exe else 0o100644) << 16
        zi.compress_type = zipfile.ZIP_DEFLATED
        with open(p, 'rb') as fh:
            z.writestr(zi, fh.read())
with zipfile.ZipFile(out) as z:
    bad = z.testzip()
    if bad: raise SystemExit('CRC error: ' + bad)
    print('entries:', len(z.infolist()))
PY
sha256sum "$out"
echo "done: $out"
