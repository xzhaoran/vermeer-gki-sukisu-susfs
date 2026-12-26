#!/system/bin/sh
# NoMount (vermeer LKM) —— 卸载
# 已加载的 LKM 在内核中保留到下一次重启；本脚本只清模块文件、符号链接与状态。
rm -rf /data/adb/nomount /data/adb/nm-engine
rm -f /data/adb/ksu/bin/nm /data/adb/ap/bin/nm /data/adb/nomount_service.log /data/local/tmp/nomount_service.log
