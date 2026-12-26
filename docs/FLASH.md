# 刷机说明（v2.1.1 / KernelSU UAPI 7 / NoMount 外置 LKM）

## 前置条件

- Redmi K70（`vermeer` / SM8550），已验证的基线为 HyperOS 4 / Android 17（`OS4.0.2.0.XNKCNXM`，5.15.197）；
- 已解锁 bootloader、Android platform-tools（`adb` / `fastboot`）；
- 匹配当前系统的原厂 `vbmeta.img`，以及在维护时的旧 boot / 旧管理器备份；
- **官方 SukiSU Nova 管理器 v3.0.1（`versionCode=35203`）**，内嵌 `ksud 3.0.1 (uapi: 7)`；旧 v3.0.0 / `ksud uapi: 6` 只适合旧 UAPI 6 内核。

> ⚠️ v2.x（Android 17 / 5.15.197）与 v1.x（Android 16 / 5.15.194）不通用，不要混刷。
> 本仓库 v2.1.1 推荐文件为 `boot-vermeer-uapi7-avc-nomount-kpm.img`（保留 KPM、**不再内置 NoMount**），配套模块为 `NoMount-v2.4.0-vermeer-lkm1.zip`；裸内核及 plain boot 不用于直接推荐刷入。

## 一、从旧版升级（保留 KPM）

v2.0.0 / v2.1.0 用户请先安装官方管理器 v3.0.1，再刷入 v2.1.1 新内核。已经关闭 AVB 的机器无需重复刷 `vbmeta`。

> **v2.1.1 关键变化**：新内核关闭 `CONFIG_NOMOUNT`，旧 `NoMount-vermeer-2.3.1.zip` 只有内置驱动的 WebUI/CLI/规则，无法自行加载新驱动。刷机后在 SukiSU 管理器安装 `NoMount-v2.4.0-vermeer-lkm1.zip` 并重启；模块会在 `service` 阶段用 `ksud insmod` 加载随包编译的匹配 LKM，详见 [NOMOUNT.md](NOMOUNT.md)。

```bat
fastboot devices
fastboot getvar current-slot
fastboot flash boot_b boot-vermeer-uapi7-avc-nomount-kpm.img   :: 仅当活动槽为 b；其它槽先替换目标分区
fastboot reboot
```

本次实测设备活动槽为 `_b`，只写 `boot_b`，没有修改 `boot_a`、`vbmeta` 或用户数据。

### 首次开机的必要收尾

新内核从开机起即为 UAPI 7，但已经运行过旧版管理器的 `/data/adb/ksud` 可能仍是 `uapi: 6`。
此时系统仍可启动，日志却会显示：

```text
KernelSU: ksud::init_event: UAPI version mismatch: kernel=7, ksud=6. Please update KernelSU!, skip on_boot_completed
```

因此第一次开机后：

1. 打开一次新安装的官方管理器 v3.0.1，让它识别内核并向 `/data/adb` 部署内嵌的新 `ksud`；
2. 正常重启手机；
3. 确认日志 `ksud::init_event: on_boot_completed triggered!`，再检查模块。新 `ksud` 部署前，Zygisk Next / LSPosed 等模块没有加载是预期现象。

要求 UAPI 7 的模块可在管理器部署新 `ksud` 后安装；本次实测 `Zygisk-Next-1.5.3-903-ee759c9-release.zip` 安装成功，激活重启后 Zygisk Next 903 与 LSPosed 正常启动。

## 二、首次从原厂系统过来

1. 确认 `fastboot devices`、`fastboot getvar current-slot`；
2. 仅在尚未关闭 AVB 时刷匹配的原厂 vbmeta（命令按槽位/机型调整，不要用错版本）：

   ```bat
   fastboot --disable-verity --disable-verification flash vbmeta_b vbmeta.img
   ```

3. 刷当前槽 boot，例如 `fastboot flash boot_b boot-vermeer-uapi7-avc-nomount-kpm.img`，再 `fastboot reboot`；
   在 SukiSU 管理器安装 `NoMount-v2.4.0-vermeer-lkm1.zip` 并重启，NoMount 由模块加载外置匹配 LKM。
4. 首次开机可能比平时慢；如果此时旧 `ksud` 还在，按上一节打开新版管理器并重启。

## 三、验收

1. 系统设置 → 关于手机 → 内核版本应显示 `5.15.197-android13-8-00017-g6a42d5ffa908-ab15936251`；该版本串与 v2.0.0 相同，UAPI 版本不能靠 `uname -r` 区分。
2. 用日志确认新内核与用户态：

   ```sh
   adb logcat -d -b main -b system | grep -E "KernelSU|ksud::|UAPI version mismatch"
   ```

   - 新内核 + 旧 `ksud`：`kernel=7, ksud=6` 的 mismatch（先打开新版管理器）；
   - 新内核 + 新 `ksud`：`BootCompleted` → `on_boot_completed triggered!`、`safemode: false`，没有 mismatch；
   - KPM 可用时可见 `ksud::kpm: KPM: version check ok: 3584 (19:40:23 Oct 26 2026)`。
3. 管理器应显示已安装、GKI 模式、KPM 可用；v2.1.1 自带原生 AVC audit spoof，默认启用，可在「设置 → AVC 日志伪装」查看/切换。
4. 核对 NoMount 为外置 LKM 且工作正常：

   ```sh
   adb shell 'zcat /proc/config.gz | grep NOMOUNT'        # # CONFIG_NOMOUNT is not set
   adb shell 'grep "^nomount " /proc/modules'             # nomount ... Live
   adb shell cat /data/local/tmp/nomount_service.log       # driver ready: 24 / done, rules: 10
   ```

   旧 v2.1.0 镜像仍显示 `CONFIG_NOMOUNT=y` 且 /proc/modules 没有 nomount；那是内置方案，不属于 v2.1.1。
5. 检查 LSPosed 实际进程与框架记录（不是只看管理器里的启用开关）：

   ```sh
   adb shell ps -A | grep -E "zygote_next|zn-|lspd|ksud"
   adb logcat -d -b main -b system | grep -E "LSPosedFramework|LSPosed :"
   ```

   本次成功样例包括 `ksud temporary-root watch`、`zn-nsdaemon-zygote`、`zn-zygisk-companion64 zygisk_lsposed`、`zygote_next`、`lspd`，以及 `bootstrap=module_loaded_complete`。

⚠️ **不要**使用旧管理器的「安装 / 修补镜像」覆盖本内核；它属于 LKM 流程，且旧版不匹配 UAPI 7。

## 四、回滚

- 卡开机且需禁用模块：开机连按音量键 **3 次** 进入 KernelSU 安全模式；
- 内核/NoMount 回滚：把刷机前原样备份的当前槽 boot 写回同一槽，或刷回 v2.1.0 的 `boot-vermeer-uapi7-avc-kpm.img`（恢复内置驱动）；本版配套模块检测到旧内置驱动已就绪时会跳过 LKM，不会重复加载；
- **用户态也要匹配**：新管理器已经部署了 `ksud uapi: 7`；仅回滚 UAPI 6 内核会反向失配。完整回滚到 v2.0.0 需要同时恢复旧 APK 并让它部署旧的 `ksud uapi: 6`，再重启确认模块；
- 恢复原厂 AVB：`fastboot flash boot_<slot> boot.img`、`fastboot flash vbmeta_<slot> vbmeta.img`（使用与当前系统完全匹配的原厂文件）。

## 五、注意事项

- **OTA 会失败**：系统升级前先刷回原厂 boot + vbmeta；升级后原厂 boot 被覆盖，需要重新评估移植。
- 只替换内核，`vendor_dlkm` 原厂模块保持不动，依赖 GKI ABI 稳定。
- 刷 plain 内核（不带 kpimg）会让 KPM 回到「内核不支持」；需要 KPM 时刷 `*-kpm.img` 或按 [KPM.md](KPM.md) 重新注入。
- AVB 必须保持关闭；`ro.boot.verifiedbootstate` 等解锁状态不是内核可修改项。
- 个别 LSPosed 模块的 hook 可能因 Android 17 变化单独失败，应与「LSPosed 守护进程未启动」区分；结合应用内模块日志逐项排查。
