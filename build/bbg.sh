#!/usr/bin/env bash
#
# Integrate Baseband Guard (BBG, an LSM) into the kernel tree prepared by build/build.sh.
#
#   ./build/bbg.sh
#
# It copies the upstream sources into security/baseband-guard, patches security/Kconfig
# and security/Makefile, enables CONFIG_BBG and appends baseband_guard to CONFIG_LSM
# (right after selinux).  Upstream's setup.sh is not used on purpose: it may fetch a
# shallow git repo during the kernel build.
#
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
WORK=${WORK:-"$ROOT/.work"}
KC=${KC:-"$WORK/kernel"}
OUT=${OUT:-"$WORK/out"}
BBG_REF=${BBG_REF:-main}
BBG_URL=${BBG_URL:-https://github.com/vc-teahouse/Baseband-guard}
CLANG=${CLANG:-"$WORK/toolchains/clang-r450784e"}
LOCALVERSION=${LOCALVERSION:--android13-8-00019-gf4321180a397-ab15212794}

log() { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
die() { printf '\033[1;31merror: %s\033[0m\n' "$*" >&2; exit 1; }

[ -f "$KC/Makefile" ] || die "kernel tree not found at $KC (run build/build.sh first)"
mkdir -p "$WORK"

log "fetch Baseband-guard ($BBG_REF)"
if [ ! -d "$WORK/Baseband-guard/.git" ]; then
  git clone --quiet --depth 1 --branch "$BBG_REF" "$BBG_URL" "$WORK/Baseband-guard"
else
  git -C "$WORK/Baseband-guard" fetch --quiet --depth 1 origin "$BBG_REF" || true
  git -C "$WORK/Baseband-guard" checkout -q -f FETCH_HEAD 2>/dev/null || true
fi

SRC="$WORK/Baseband-guard"
[ -f "$SRC/baseband_guard.c" ] || die "$SRC/baseband_guard.c not found"

log "copy security/baseband-guard"
rm -rf "$KC/security/baseband-guard"
mkdir -p "$KC/security/baseband-guard"
tar -C "$SRC" --exclude=.git -cf - . | tar -C "$KC/security/baseband-guard" -xf -

log "patch security/Makefile + security/Kconfig"
grep -q 'baseband-guard' "$KC/security/Makefile" || echo 'obj-$(CONFIG_BBG) += baseband-guard/' >> "$KC/security/Makefile"
if ! grep -q 'security/baseband-guard/Kconfig' "$KC/security/Kconfig"; then
  awk '
    /^endmenu[[:space:]]*$/ { last = NR }
    { lines[NR] = $0 }
    END { for (i = 1; i <= NR; i++) { if (i == last) print "source \"security/baseband-guard/Kconfig\""; print lines[i] } }
  ' "$KC/security/Kconfig" > "$KC/security/Kconfig.tmp" && mv "$KC/security/Kconfig.tmp" "$KC/security/Kconfig"
fi

if [ -f "$OUT/.config" ]; then
  log "enable CONFIG_BBG and append baseband_guard to CONFIG_LSM"
  cur=$(grep -oP '^CONFIG_LSM="\K[^"]*' "$OUT/.config" || true)
  [ -n "$cur" ] || die "CONFIG_LSM not found in $OUT/.config"
  case ",$cur," in
    *",baseband_guard,"*) new="$cur" ;;
    *) new=$(printf '%s' "$cur" | sed 's/selinux,/selinux,baseband_guard,/') ;;
  esac
  "$KC/scripts/config" --file "$OUT/.config" -e BBG --set-str LSM "$new"
  PATH="$CLANG/bin:$PATH" make -C "$KC" O="$OUT" ARCH=arm64 LLVM=1 \
      LOCALVERSION="$LOCALVERSION" olddefconfig >/dev/null
  grep -q '^CONFIG_BBG=y$' "$OUT/.config" || die "CONFIG_BBG did not survive olddefconfig"
  grep -q 'baseband_guard' "$OUT/.config" || die "baseband_guard missing from CONFIG_LSM"
else
  log "no $OUT/.config yet; add these to build/fragment.config: -e BBG"
fi

log "done. Runtime check: cat /sys/kernel/security/lsm  -> should list baseband_guard"
