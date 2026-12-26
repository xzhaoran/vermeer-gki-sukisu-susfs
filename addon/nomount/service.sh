#!/system/bin/sh
# NoMount v2.4.0 (vermeer LKM) —— 开机加载匹配的外部驱动并下发注入规则
# 内核不再内置 NoMount；本模块只在 service 阶段装载自己的 nomount.ko，
# 不设置 metamodule=true、不接管 KernelSU 的模块挂载，避免旧版实测的 post-fs-data 死锁。
MODDIR=${0%/*}
NM="$MODDIR/bin/nm"
KO="$MODDIR/lkm/nomount.ko"
LOADER="$MODDIR/lkm/lkmloader"
LOG=/data/adb/nomount_service.log
PUB=/data/local/tmp/nomount_service.log
mkdir -p /data/adb
: > "$LOG"
: > "$PUB"
chmod 0644 "$PUB" 2>/dev/null

say() { echo "$*" >> "$LOG"; echo "$*" >> "$PUB"; }
mirror_log() { cp -f "$LOG" "$PUB" 2>/dev/null; chmod 0644 "$PUB" 2>/dev/null; }
driver_ok() { [ -x "$NM" ] && "$NM" version >/dev/null 2>&1; }

if [ ! -x "$NM" ]; then
  say "ERROR: nm missing at $NM"
  mirror_log; exit 0
fi

# 冷启动：内核无内置驱动，加载随包编译、vermagic/CRC 与本机内核匹配的 LKM。
# 热更新或仍在使用已内置驱动时，version 已成功，不会重复装载。
if ! driver_ok; then
  say "driver not running; loading bundled LKM $KO"
  if [ ! -f "$KO" ]; then say "ERROR: bundled LKM missing"; mirror_log; exit 0; fi
  KSUD=""
  if [ -x /data/adb/ksu/bin/ksud ]; then KSUD=/data/adb/ksu/bin/ksud; else KSUD=$(command -v ksud 2>/dev/null); fi
  if [ -n "$KSUD" ] && [ -x "$KSUD" ]; then
    "$KSUD" insmod "$KO" >> "$LOG" 2>&1
    say "ksud insmod rc=$?"
  else
    say "ksud not found"
  fi
  if ! driver_ok && [ -x "$LOADER" ]; then
    "$LOADER" "$KO" >> "$LOG" 2>&1
    say "lkmloader rc=$?"
  fi
fi
if ! driver_ok; then
  say "ERROR: NoMount driver unavailable; bundled LKM failed to load"
  mirror_log; exit 0
fi
say "driver ready: $("$NM" version 2>&1 | head -1)"

# 注意：不要 chmod /proc/config.gz。Android 16+ system_server 读取失败会原生 CHECK abort。
# 恢复 WebUI 里设置的 UID 隔离
EXCL=/data/adb/nomount/.exclusion_list.json
FLAG=/data/adb/nomount/.block_isolated_uids
if [ -f "$EXCL" ]; then
  uids=$(grep -o '"uid":"[0-9]*"' "$EXCL" 2>/dev/null | cut -d'"' -f4)
  if [ -n "$uids" ]; then
    "$NM" uid add $uids >/dev/null 2>&1 && say "uid add: $(echo $uids | tr '\n' ' ')"
  fi
fi
[ -f "$FLAG" ] && "$NM" uid block_isolated on >/dev/null 2>&1 && say "block_isolated: on"

add() {
  v=$1; r=$2
  if [ ! -e "$r" ]; then say "skip $v (missing: $r)"; return; fi
  if "$NM" rule add "$v" "$r" >/dev/null 2>&1; then say "ok   $v"; else say "FAIL $v -> $r"; fi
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
# scene_systemless
if on scene_systemless; then
  add /system/etc/hosts /data/adb/modules/scene_systemless/system/etc/hosts
fi
# uperf
if on uperf; then
  add /vendor/etc/powercontable.xml /data/adb/modules/uperf/vendor/etc/powercontable.xml
  add /vendor/etc/power_app_cfg.xml /data/adb/modules/uperf/vendor/etc/power_app_cfg.xml
  add /vendor/etc/powerscntbl.xml   /data/adb/modules/uperf/vendor/etc/powerscntbl.xml
fi
# WorkSettingPro
if on WorkSettingPro; then
  add /system/bin/adb     /data/adb/modules/WorkSettingPro/system/bin/adb
  add /system/bin/fastboot /data/adb/modules/WorkSettingPro/system/bin/fastboot
  add /system/bin/imgbox  /data/adb/modules/WorkSettingPro/system/bin/imgbox
fi
# reqable-magisk
for f in /data/adb/modules/reqable-magisk/system/etc/security/cacerts/*; do
  [ -f "$f" ] || continue
  add "/system/etc/security/cacerts/$(basename "$f")" "$f"
done

say "done, rules: $("$NM" rule list 2>/dev/null | wc -l | tr -d ' ')"
mirror_log
exit 0
