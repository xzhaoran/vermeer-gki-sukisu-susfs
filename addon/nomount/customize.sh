#!/system/bin/sh
# NoMount (vermeer builtin) —— 安装脚本
# 由 KernelSU/Magisk 在安装时以 root 执行，$MODPATH 是解压后的模块目录。
# 注意：这个脚本会被 KernelSU 的安装器 source 进来，因此**不能**改 shell 选项
# （例如 set -u），否则会把安装器自己的代码搞崩（表现为 line 296: 5: parameter not set）。

ui_print() { echo "$1"; }

ARCH_BIN="$ARCH"
[ "$ARCH_BIN" = "x64" ] && ARCH_BIN="x86_64"

if [ -f "$MODPATH/bin/nm-$ARCH_BIN" ]; then
  mv -f "$MODPATH/bin/nm-$ARCH_BIN" "$MODPATH/bin/nm"
  set_perm "$MODPATH/bin/nm" 0 0 0755
else
  ui_print "! bin/nm-$ARCH_BIN 不在包里，跳过（请在 PC 侧用 build.sh 重新打包）"
fi

# 只保留当前架构的二进制，删掉其它
rm -f "$MODPATH"/bin/nm-*

# 内核必须已内置 NoMount
if [ -x "$MODPATH/bin/nm" ] && "$MODPATH/bin/nm" version >/dev/null 2>&1; then
  ui_print "- 内核 NoMount 已就绪：$("$MODPATH/bin/nm" version)"
else
  ui_print "! 内核未内置 NoMount（CONFIG_NOMOUNT=y），本模块无法工作"
  ui_print "! 但仍会安装，方便你以后刷入对应内核"
fi

mkdir -p /data/adb/nomount
mkdir -p /data/adb/nm-engine
# 注意：安装时模块还在 modules_update/<id>，重启后才会挪到 modules/<id>，
# 所以 symlink 必须指向最终路径，不能指 $MODPATH（否则重启后是断链）。
NM_FINAL="/data/adb/modules/nomount/bin/nm"
ln -sf "$NM_FINAL" /data/adb/nm-engine/nm 2>/dev/null || true
mkdir -p /data/adb/ksu/bin
ln -sf "$NM_FINAL" /data/adb/ksu/bin/nm 2>/dev/null || true

ui_print "- 完成：service 阶段会自动下发注入规则"
ui_print "- 日志：/data/adb/nomount_service.log"
