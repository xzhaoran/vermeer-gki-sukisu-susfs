#!/system/bin/sh
# NoMount (vermeer builtin) —— 开机注入
#
# 在 service 阶段（非阻塞、晚于 post-fs-data）逐条 nm rule add。
# 千万不要改成 nm module load 或挪到 post-fs-data.d：那样会死锁卡开机。

MODDIR=${0%/*}
NM="$MODDIR/bin/nm"
LOG=/data/adb/nomount_service.log
: > "$LOG"

[ -x "$NM" ] || { echo 'nm not found' >> "$LOG"; exit 0; }
"$NM" version >/dev/null 2>&1 || { echo 'nm unavailable (kernel without NoMount?)' >> "$LOG"; exit 0; }

# 注意：这里**不能** chmod /proc/config.gz。
# 之前 chmod 0400 后，system_server 里的 android.os.Debug 读内核配置失败，
# 触发原生 CHECK 直接 abort：
#   F android.os.Debug: android_os_Debug.cpp:817]
#     Check failed: result == OK Kernel configs could not be fetched. b/151092221
# 结果就是 system_server 反复重启、卡在开机 logo。
# 正确做法是让内核侧（SUSFS 的 kconfig 隐藏）处理，不要动 /proc/config.gz 的权限。

# 恢复 WebUI 里设置的 UID 隔离
EXCL=/data/adb/nomount/.exclusion_list.json
FLAG=/data/adb/nomount/.block_isolated_uids
if [ -f "$EXCL" ]; then
  uids=$(grep -o '"uid":"[0-9]*"' "$EXCL" 2>/dev/null | cut -d'"' -f4)
  if [ -n "$uids" ]; then
    "$NM" uid add $uids >/dev/null 2>&1 && echo "uid add: $(echo $uids | tr '\n' ' ')" >> "$LOG"
  fi
fi
[ -f "$FLAG" ] && "$NM" uid block_isolated on >/dev/null 2>&1 && echo 'block_isolated: on' >> "$LOG"

add() {
  v=$1; r=$2
  if [ ! -e "$r" ]; then echo "skip $v (missing: $r)" >> "$LOG"; return; fi
  if "$NM" rule add "$v" "$r" >/dev/null 2>&1; then echo "ok   $v" >> "$LOG"; else echo "FAIL $v -> $r" >> "$LOG"; fi
}

on() { [ -e "/data/adb/modules/$1/disable" ] && return 1; [ -d "/data/adb/modules/$1" ]; }

# universal-gms-doze
if on universal-gms-doze; then
  add /system/bin/gmsc /data/adb/modules/universal-gms-doze/system/bin/gmsc
  add /product/etc/sysconfig/google.xml /data/adb/modules/universal-gms-doze/product/etc/sysconfig/google.xml
fi

# scene_cgroup
if on scene_cgroup; then
  add /system/bin/scene_cgroup.sh  /data/adb/modules/scene_cgroup/system/bin/scene_cgroup.sh
  add /system/bin/scene_cpuset.sh  /data/adb/modules/scene_cgroup/system/bin/scene_cpuset.sh
  add /system/bin/scene_memcg.sh   /data/adb/modules/scene_cgroup/system/bin/scene_memcg.sh
  add /system/etc/mcd_default.conf /data/adb/modules/scene_cgroup/system/etc/mcd_default.conf
  add /system/etc/task_profiles.json /data/adb/modules/scene_cgroup/system/etc/task_profiles.json
fi

# scene_swap_controller
if on scene_swap_controller; then
  add /vendor/etc/perf/perfconfigstore.xml /data/adb/modules/scene_swap_controller/vendor/etc/perf/perfconfigstore.xml
fi

# scene_systemless（只有 hosts，会屏蔽 update.miui.com）
if on scene_systemless; then
  add /system/etc/hosts /data/adb/modules/scene_systemless/system/etc/hosts
fi

# uperf
if on uperf; then
  add /vendor/etc/powercontable.xml /data/adb/modules/uperf/vendor/etc/powercontable.xml
  add /vendor/etc/power_app_cfg.xml /data/adb/modules/uperf/vendor/etc/power_app_cfg.xml
  add /vendor/etc/powerscntbl.xml   /data/adb/modules/uperf/vendor/etc/powerscntbl.xml
fi

# WorkSettingPro（保留它的 skip_mount，KSU 就不会再 bind 挂载）
if on WorkSettingPro; then
  add /system/bin/adb     /data/adb/modules/WorkSettingPro/system/bin/adb
  add /system/bin/fastboot /data/adb/modules/WorkSettingPro/system/bin/fastboot
  add /system/bin/imgbox  /data/adb/modules/WorkSettingPro/system/bin/imgbox
fi

# reqable-magisk：它自己的 post-fs-data.sh 已用目录规则接管 APEX；
# 这里再把 Magisk 风格的 /system CA 路径补上，让它在 WebUI 里显示为已注入。
for f in /data/adb/modules/reqable-magisk/system/etc/security/cacerts/*; do
  [ -f "$f" ] || continue
  add "/system/etc/security/cacerts/$(basename "$f")" "$f"
done

echo "done, rules: $("$NM" rule list | wc -l)" >> "$LOG"
