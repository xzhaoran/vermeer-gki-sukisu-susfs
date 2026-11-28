#!/usr/bin/env bash
#
# Integrate NoMount (builtin) into the kernel tree prepared by build/build.sh.
#
#   ./build/nomount.sh
#
# It clones upstream NoMount into $WORK/NoMount, copies kernel/src into fs/nomount,
# wires fs/Kconfig + fs/Makefile, and (when $OUT/.config exists) enables CONFIG_NOMOUNT.
# It does NOT use upstream's setup.sh, because that one creates a symlink to a git
# checkout and runs git commands from the kernel makefile (which needs network).
#
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
WORK=${WORK:-"$ROOT/.work"}
KC=${KC:-"$WORK/kernel"}
OUT=${OUT:-"$WORK/out"}
NM_REF=${NM_REF:-main}
NM_URL=${NM_URL:-https://github.com/maxsteeel/nomount}
CLANG=${CLANG:-"$WORK/toolchains/clang-r450784e"}
LOCALVERSION=${LOCALVERSION:--android13-8-00019-gf4321180a397-ab15212794}

log() { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
die() { printf '\033[1;31merror: %s\033[0m\n' "$*" >&2; exit 1; }

[ -f "$KC/Makefile" ] || die "kernel tree not found at $KC (run build/build.sh first)"
mkdir -p "$WORK"

log "fetch NoMount ($NM_REF)"
if [ ! -d "$WORK/NoMount/.git" ]; then
  git clone --quiet --depth 1 --branch "$NM_REF" "$NM_URL" "$WORK/NoMount"
else
  git -C "$WORK/NoMount" fetch --quiet --depth 1 origin "$NM_REF" || true
  git -C "$WORK/NoMount" checkout -q -f FETCH_HEAD 2>/dev/null || true
fi

SRC="$WORK/NoMount/kernel/src"
[ -d "$SRC" ] || die "$SRC not found (upstream layout changed?)"

log "copy fs/nomount"
rm -rf "$KC/fs/nomount"
mkdir -p "$KC/fs/nomount"
cp -f "$SRC"/* "$KC/fs/nomount/"

log "patch fs/Makefile + fs/Kconfig"
grep -q 'nomount' "$KC/fs/Makefile" || printf '\nobj-$(CONFIG_NOMOUNT) += nomount/\n' >> "$KC/fs/Makefile"
if ! grep -q 'fs/nomount/Kconfig' "$KC/fs/Kconfig"; then
  awk '
    /^endmenu[[:space:]]*$/ { last = NR }
    { lines[NR] = $0 }
    END { for (i = 1; i <= NR; i++) { if (i == last) print "source \"fs/nomount/Kconfig\""; print lines[i] } }
  ' "$KC/fs/Kconfig" > "$KC/fs/Kconfig.tmp" && mv "$KC/fs/Kconfig.tmp" "$KC/fs/Kconfig"
fi
grep -q 'obj-$(CONFIG_NOMOUNT) += nomount/' "$KC/fs/Makefile" || die "fs/Makefile not patched"
grep -q 'fs/nomount/Kconfig' "$KC/fs/Kconfig" || die "fs/Kconfig not patched"

if [ -f "$OUT/.config" ]; then
  log "enable CONFIG_NOMOUNT in $OUT/.config"
  "$KC/scripts/config" --file "$OUT/.config" -e NOMOUNT
  PATH="$CLANG/bin:$PATH" make -C "$KC" O="$OUT" ARCH=arm64 LLVM=1 \
      LOCALVERSION="$LOCALVERSION" olddefconfig >/dev/null
  grep -q '^CONFIG_NOMOUNT=y$' "$OUT/.config" || die "CONFIG_NOMOUNT did not survive olddefconfig"
else
  log "no $OUT/.config yet; add these to build/fragment.config: -e NOMOUNT"
fi

log "done. Built-in NoMount does not need the LKM; do NOT install upstream's metamodule."
