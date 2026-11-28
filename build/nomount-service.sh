#!/usr/bin/env bash
#
# Boot-time NoMount rule loader (install as /data/adb/service.d/zz_nomount_service.sh).
#
# Why service.d and not post-fs-data.d:
#   running `nm module load` (or heavy VFS hijacking) during post-fs-data deadlocks the
#   kernel on this SukiSU-Nova + SUSFS combination (boot hangs at the logo, adbd never
#   starts).  The same rules applied at the service stage are safe and survive reboots.
#
# Why explicit `nm rule add` and not `nm module load`:
#   `nm rule add` is exactly what long-standing modules (e.g. VibratSet) already do every
#   boot; it is the proven-safe operation.  Explicit paths also make it obvious what gets
#   injected, at the cost of regenerating the list when a module changes its layout.
#
set -u

NM=/data/adb/nm-engine/nm
LOG=/data/adb/nomount_service.log
: > "$LOG"

[ -x "$NM" ] || { echo 'nm not found' >> "$LOG"; exit 0; }
"$NM" version >/dev/null 2>&1 || { echo 'nm unavailable (kernel without NoMount?)' >> "$LOG"; exit 0; }

# Kernel config is 0444 by default: any app could read CONFIG_NOMOUNT=y / CONFIG_BBG=y.
chmod 0400 /proc/config.gz 2>/dev/null && echo 'config.gz -> 0400' >> "$LOG"

# Restore UID exclusions written by the NoMount WebUI.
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

# scene_systemless (only /system/etc/hosts; it blocks update.miui.com)
if on scene_systemless; then
  add /system/etc/hosts /data/adb/modules/scene_systemless/system/etc/hosts
fi

# uperf
if on uperf; then
  add /vendor/etc/powercontable.xml /data/adb/modules/uperf/vendor/etc/powercontable.xml
  add /vendor/etc/power_app_cfg.xml /data/adb/modules/uperf/vendor/etc/power_app_cfg.xml
  add /vendor/etc/powerscntbl.xml   /data/adb/modules/uperf/vendor/etc/powerscntbl.xml
fi

# WorkSettingPro (keep its skip_mount so KSU does not bind-mount it)
if on WorkSettingPro; then
  add /system/bin/adb     /data/adb/modules/WorkSettingPro/system/bin/adb
  add /system/bin/fastboot /data/adb/modules/WorkSettingPro/system/bin/fastboot
  add /system/bin/imgbox  /data/adb/modules/WorkSettingPro/system/bin/imgbox
fi

# reqable-magisk: its own post-fs-data.sh already redirects the APEX CA dir;
# inject the Magisk-style /system CA path too so the module counts as active.
for f in /data/adb/modules/reqable-magisk/system/etc/security/cacerts/*; do
  [ -f "$f" ] || continue
  add "/system/etc/security/cacerts/$(basename "$f")" "$f"
 done

echo "done, rules: $("$NM" rule list | wc -l)" >> "$LOG"
