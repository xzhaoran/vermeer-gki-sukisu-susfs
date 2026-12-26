#!/usr/bin/env bash
#
# Inject the KernelPatch image (kpimg) into a plain boot image on-device through
# adb. This is a convenience path: it uses the ARM64 kptools and kpimg bundled
# in a manager APK, which are NOT the exact toolchain used for the published
# v2.1.1 KPM image. That image was patched on the host with Linux x86-64
# kptools e00 (sha256 9db858d4...) and original kpimg sha256 ab020f31...
# See docs/KPM.md. The kpimg payload must match the verified v2.1.1 hash unless
# KPM_ALLOW_UNTESTED=1 is set explicitly for an experiment.
#
#   ./build/inject-kpm.sh release/boot-vermeer-uapi7-avc-nomount.img [manager.apk]
#
# The APK is extracted whenever supplied (default output: $WORK/kpm-tools).
# Without an APK argument, previously extracted tools in $KPM_TOOLS are reused.
#
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
WORK=${WORK:-"$ROOT/.work"}
ADB=${ADB:-adb}
BOOT=${1:-}
APK=${2:-}
SUPERKEY=${SUPERKEY:-123}
TOOLS=${KPM_TOOLS:-"$WORK/kpm-tools"}
KPM_ALLOW_UNTESTED=${KPM_ALLOW_UNTESTED:-0}
VERIFIED_KPIMG_SHA256=ab020f31ca1c058603917e46d8a6691fbce0dd5cdc135a9cd8dc780e89472716

[ -n "$BOOT" ] || { echo "usage: $0 <boot.img> [manager.apk]" >&2; exit 1; }
[ -f "$BOOT" ] || { echo "no such file: $BOOT" >&2; exit 1; }

if [ -n "$APK" ]; then
  [ -f "$APK" ] || { echo "no such file: $APK" >&2; exit 1; }
  python3 "$ROOT/tools/extract_kpm.py" "$APK" "$TOOLS"
elif [ ! -x "$TOOLS/kptools" ] || [ ! -f "$TOOLS/kpimg" ]; then
  echo "kptools/kpimg not found in $TOOLS; pass a manager APK as the 2nd argument or set KPM_TOOLS" >&2
  exit 1
fi

KPIMG_SHA=$(sha256sum "$TOOLS/kpimg" | awk '{print $1}')
KPTOOLS_SHA=$(sha256sum "$TOOLS/kptools" | awk '{print $1}')
if [ "$KPIMG_SHA" != "$VERIFIED_KPIMG_SHA256" ]; then
  if [ "$KPM_ALLOW_UNTESTED" != "1" ]; then
    echo "error: kpimg sha256 $KPIMG_SHA is not the payload used for the published v2.1.1 KPM image." >&2
    echo "       Supply an APK that bundles kpimg $VERIFIED_KPIMG_SHA256 (e.g. the older manager APK)," >&2
    echo "       or set KPM_ALLOW_UNTESTED=1 to deliberately test a different KPM payload." >&2
    exit 1
  fi
  echo "warning: using untested kpimg $KPIMG_SHA (not the v2.1.1 release payload)" >&2
fi
echo "note: on-device ARM64 kptools sha256=$KPTOOLS_SHA"
echo "      v2.1.1 was patched on the host with x86-64 kptools e00 (9db858d4...);"
echo "      output SHA256 is not expected to reproduce the published KPM image byte-for-byte."

command -v "$ADB" >/dev/null || { echo "adb not found (set ADB=/path/to/adb)" >&2; exit 1; }
"$ADB" get-state >/dev/null 2>&1 || { echo "no adb device" >&2; exit 1; }

TMP=/data/local/tmp/kpm
"$ADB" shell "mkdir -p $TMP"
"$ADB" push "$TOOLS/kptools" "$TMP/kptools" >/dev/null
"$ADB" push "$TOOLS/kpimg"   "$TMP/kpimg"   >/dev/null
"$ADB" push "$BOOT"          "$TMP/boot.img" >/dev/null

echo "==> kptools -p -s $SUPERKEY (on device)"
"$ADB" shell "chmod 755 $TMP/kptools && cd $TMP && rm -f boot-kpm.img && \
  ./kptools -p -s $SUPERKEY -i boot.img -k kpimg -o boot-kpm.img"

OUT="${BOOT%.img}-kpm.img"
[ "$OUT" = "$BOOT" ] && OUT="$BOOT.kpm.img"
"$ADB" pull "$TMP/boot-kpm.img" "$OUT" >/dev/null
"$ADB" shell "rm -rf $TMP"

echo
echo "patched image: $OUT"
sha256sum "$OUT"
echo "flash it with: fastboot flash boot_b $OUT"
