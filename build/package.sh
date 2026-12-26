#!/usr/bin/env bash
#
# Repack a verified vermeer boot image with the freshly built no-NOMOUNT Image
# (v2.1.1 workflow) and, optionally, produce a local AnyKernel3 flashable zip.
#
#   ./build/package.sh /path/to/verified-template-boot.img
#
# See docs/UAPI7.md: the release plain image was rebuilt from a boot image
# already verified on this device, not from an arbitrary stock boot.img.
# These local outputs do NOT contain KPM and are not published Release assets.
#
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
WORK=${WORK:-"$ROOT/.work"}
STOCK_BOOT=${1:-}
[ -n "$STOCK_BOOT" ] || { echo "usage: $0 <verified-template boot.img>" >&2; exit 1; }
[ -f "$STOCK_BOOT" ] || { echo "no such file: $STOCK_BOOT" >&2; exit 1; }
[ -f "$WORK/Image" ] || { echo "build first: ./build/build.sh" >&2; exit 1; }

OUT_DIR=${OUT_DIR:-"$ROOT/release"}
mkdir -p "$OUT_DIR"

echo "==> repacking boot.img (plain, no KPM, kernel 5.15.197)"
BOOT_NAME=${BOOT_NAME:-boot-vermeer-uapi7-avc-nomount.img}
OUT_BOOT="$OUT_DIR/$BOOT_NAME"
rm -f "$OUT_BOOT"   # repack_boot.py refuses to overwrite; regenerate this output only
python3 "$ROOT/tools/repack_boot.py" "$STOCK_BOOT" "$WORK/Image" "$OUT_BOOT"

echo "==> staging AnyKernel3"
AK="$WORK/AnyKernel3"
if [ ! -d "$AK" ]; then
  git clone --depth 1 --quiet https://github.com/osm0sis/AnyKernel3 "$AK"
fi
rm -rf "$AK/.git" "$AK/.github" "$AK/README.md"
cp -f "$ROOT/anykernel3/anykernel.sh" "$AK/anykernel.sh"
cp -f "$WORK/Image" "$AK/Image"
chmod 755 "$AK/META-INF/com/google/android/update-binary" "$AK/tools/"*

ZIP="$OUT_DIR/${ZIP_NAME:-AnyKernel3-vermeer-uapi7-avc-nomount.zip}"
rm -f "$ZIP"
( cd "$AK" && zip -r9 "$ZIP" . -x '.git*' >/dev/null )

echo
sha256sum "$OUT_BOOT" "$ZIP"
echo
echo "note: neither artifact contains the KPM (kpimg) patch."
echo "      For the v2.1.1 release KPM image the verified toolchain was WSL x86-64"
echo "      kptools e00 + original kpimg; see docs/KPM.md before using inject-kpm.sh."
