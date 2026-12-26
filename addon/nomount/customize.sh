#!/system/bin/sh
# NoMount (vermeer LKM) —— 安装脚本
# 由 KernelSU 安装器 source；不要设置 set -e/-u 等会影响安装器的 shell 选项。
ui_print() { echo "$1"; }

ARCH_BIN="$ARCH"
[ "$ARCH_BIN" = "x64" ] && ARCH_BIN="x86_64"
if [ -f "$MODPATH/bin/nm-$ARCH_BIN" ]; then
  mv -f "$MODPATH/bin/nm-$ARCH_BIN" "$MODPATH/bin/nm"
  set_perm "$MODPATH/bin/nm" 0 0 0755
else
  ui_print "! bin/nm-$ARCH_BIN 不在包中；本包仅提供 arm64 的对应内核 LKM"
fi
rm -f "$MODPATH"/bin/nm-*
set_perm "$MODPATH/lkm/lkmloader" 0 0 0755
set_perm "$MODPATH/lkm/nomount.ko" 0 0 0644

mkdir -p /data/adb/nomount
mkdir -p /data/adb/nm-engine
NM_FINAL="/data/adb/modules/nomount/bin/nm"
ln -sf "$NM_FINAL" /data/adb/nm-engine/nm 2>/dev/null || true
mkdir -p /data/adb/ksu/bin
ln -sf "$NM_FINAL" /data/adb/ksu/bin/nm 2>/dev/null || true

if [ -x "$MODPATH/bin/nm" ] && "$MODPATH/bin/nm" version >/dev/null 2>&1; then
  ui_print "- 内核已有 NoMount 驱动（内置或已加载），本包不会重复加载 LKM"
else
  ui_print "- 当前内核没有运行中的 NoMount 驱动；将在开机 service 阶段加载随包的匹配 LKM"
fi
ui_print "- 完成：重启后生效；日志 /data/adb/nomount_service.log"
