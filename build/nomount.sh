#!/usr/bin/env bash
#
# Build NoMount as an EXTERNAL LKM for the already-prepared vermeer kernel.
# v2.1.1: NoMount is no longer integrated into the kernel (CONFIG_NOMOUNT stays off).
#
# Prerequisite: a completed build of the no-NOMOUNT kernel that produced
#   $OUT/Module.symvers, $OUT/.config and generated headers.
# This script only builds the matching module; it does not modify the kernel tree.
#
#   ./build/nomount.sh
#   OUT=/path/to/out7-nonm ./build/nomount.sh
#
# Default upstream source is master commit cd1cc93 (v2.4.0 + five kernel fixes).
# Set NM_REF=v2.4.0 for the tagged driver. Output is installed into the addon tree;
# run ./addon/nomount/build.sh afterwards to create the installable zip.
#
set -euo pipefail
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
WORK=${WORK:-"$ROOT/.work"}
KC=${KC:-"$WORK/kernel"}
OUT=${OUT:-"$WORK/out"}
CLANG=${CLANG:-"$WORK/toolchains/clang-r450784e"}
NM_URL=${NM_URL:-https://github.com/maxsteeel/nomount}
NM_REF=${NM_REF:-cd1cc931bafe07aafa42a5836fcaef0175a9d05a}
NM_TREE=${NM_TREE:-"$WORK/nomount-src"}
BUILD_M=${BUILD_M:-"$WORK/nomount-lkm"}
DEST=${DEST:-"$ROOT/addon/nomount/lkm/nomount.ko"}
JOBS=${JOBS:-$(nproc)}
LOCALVERSION=${LOCALVERSION:--android13-8-00017-g6a42d5ffa908-ab15936251}
log() { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
die() { printf '\033[1;31merror: %s\033[0m\n' "$*" >&2; exit 1; }

[ -f "$KC/Makefile" ] || die "kernel tree not found at $KC"
[ -f "$OUT/.config" ] || die "kernel config not found at $OUT/.config"
[ -s "$OUT/Module.symvers" ] || die "$OUT/Module.symvers missing: build the kernel with 'Image modules' first"
if grep -q '^CONFIG_NOMOUNT=y' "$OUT/.config"; then
  die "$OUT/.config has CONFIG_NOMOUNT=y; rebuild a no-NOMOUNT kernel before building the external LKM"
fi
export PATH="$CLANG/bin:$PATH"

log "fetch NoMount ${NM_REF:0:12} into $NM_TREE"
if [ ! -d "$NM_TREE/.git" ]; then
  mkdir -p "$NM_TREE"
  git -C "$NM_TREE" init -q
  git -C "$NM_TREE" remote add origin "$NM_URL" 2>/dev/null || git -C "$NM_TREE" remote set-url origin "$NM_URL"
fi
git -C "$NM_TREE" fetch -q --depth 1 origin "$NM_REF" || die "cannot fetch NoMount $NM_REF"
git -C "$NM_TREE" checkout -q -f FETCH_HEAD
SRC="$NM_TREE/kernel/src"
[ -f "$SRC/nomount.c" ] || die "upstream kernel/src not found"

log "stage clean external module source at $BUILD_M"
rm -rf "$BUILD_M"
mkdir -p "$BUILD_M"
cp -a "$SRC"/. "$BUILD_M"/

log "compile matching LKM against $OUT"
make -C "$KC" O="$OUT" ARCH=arm64 LLVM=1 LOCALVERSION="$LOCALVERSION" \
  M="$BUILD_M" CONFIG_NOMOUNT=m -j"$JOBS" modules
[ -s "$BUILD_M/nomount.ko" ] || die "nomount.ko was not produced"

STRIP=$(command -v llvm-strip || true)
[ -n "$STRIP" ] || STRIP="$CLANG/bin/llvm-strip"
[ -x "$STRIP" ] || die "llvm-strip not found"
mkdir -p "$(dirname "$DEST")"
"$STRIP" --strip-unneeded -R .BTF "$BUILD_M/nomount.ko" -o "$DEST"
log "done: $DEST"
ls -lh "$DEST"
sha256sum "$DEST"
(command -v modinfo >/dev/null && modinfo "$DEST" | grep -E '^(version|vermagic|name|depends):') || true
echo "next: ./addon/nomount/build.sh"
