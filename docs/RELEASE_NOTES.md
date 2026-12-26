# v2.1.1 — NoMount 修复

解决了 NoMount 无法正常运行的问题，已经不再内置。

---

# v2.1.0 — SukiSU-Nova UAPI 7 + 原生 AVC audit spoof（HyperOS 4 / Android 17）

面向 **Redmi K70（vermeer / SM8550）**。内核基线仍是 5.15.197（官方 `OS4.0.2.0.XNKCNXM` / Android 17），
本次升级的是 KernelSU 用户态协议与 AVC 审计伪装实现，用于兼容要求 **KernelSU UAPI 7 或更高**的模块。
实测模块：**Zygisk Next `1.5.3 (903-ee759c9-release)` + LSPosed**。

## 关键变化

- **KernelSU UAPI 7**：SukiSU-Nova 从旧 `builtin 4bec532d`（UAPI 6）升级到官方 `shirkneko/SukiSU` 的 `builtin c776d8ab`（2026-12-17）。内核 `kernel/include/uapi/supercall.h` 中 `KERNEL_SU_UAPI_VERSION = 7`；运行时内核回报 `kernel=7`，旧 `ksud uapi: 6` 被拒绝。
- **原生 AVC audit spoof 默认启用**：使用新版自带的 `kernel/feature/avc_spoof.c`，`ksu_avc_spoof_enabled` 恢复为上游默认 `true`，由 `ksu_avc_spoof_init()` 注册原生 `KSU_FEATURE_AVC_SPOOF`。它只改写审计渲染的目标 SID，不改变 AVC allow/deny 或 SELinux policy。
- **不再套旧 AVC 兼容补丁**：`build/patch_avc_compat.py` 针对旧 `policy/feature.c` / SUSFS AVC 路径，v2.1.0 未应用、也不需要它；`build/build.sh` 已改为校验 UAPI 宏、原生默认值以及旧 marker 不存在。旧脚本只作历史 UAPI 6 构建参考。
- 其余能力保留：SUSFS v2.4.0、SUSFS ptrace leak fix、NoMount、Baseband Guard、BBR/CAKE/IPSet/DAMON/CIFS、KPM `3584 (19:40:23 Oct 26 2026)`、Android clang 14.0.7 (r450784e)。

## 文件

| 文件 | 说明 | 大小 | SHA256 |
|---|---|---:|---|
| `boot-vermeer-uapi7-avc-kpm.img` | **推荐**，UAPI 7 + 原生 AVC spoof，保留 KPM 注入 | 100,741,120 B | `c9ad6abfc60ea05b25e0c599cc3989e62c0251d60e262e8bc7cd57509fdff54b` |
| `boot-vermeer-uapi7-avc.img` | 不含 KPM 的干净 boot | 100,741,120 B | `47b12a8e3c28bbcf92d497e118d0bc5a9b0f9f0bac00921762199a14a52d08e8` |
| `Image-uapi7-avc.img` | 裸 arm64 Image（无 kpimg） | 42,400,256 B | `88947bbd844e5b92a565cbbb4721af7e8a04920a469bf53049a5749816116832` |

KPM 镜像用与 v2.0.0 相同的 `kptools -p -s 123` 和原始 `kpimg` 注入。先对旧 `Image-402` 重放该注入流程，产物与当前在用的 `boot-vermeer-402-kpm.img` **逐字节相同**，再用同一流程处理新 plain boot。

## 升级顺序（重要）

1. 安装官方 **SukiSU Nova 管理器 v3.0.1**（`versionCode=35203`），其内嵌 `ksud 3.0.1 (uapi: 7)`。
2. 确认 `fastboot getvar current-slot` 后，把 `boot-vermeer-uapi7-avc-kpm.img` 刷入当前槽的 boot；本机为 `boot_b`：

   ```bat
   fastboot flash boot_b boot-vermeer-uapi7-avc-kpm.img
   fastboot reboot
   ```

3. **首次开机若仍是旧 `/data/adb/ksud (uapi: 6)`**：Android 系统可以启动，但 `ksud` 会记录
   `UAPI version mismatch: kernel=7, ksud=6. Please update KernelSU!, skip on_boot_completed`，
   此时 Zygisk/LSPosed 等模块不会在本次开机加载。打开一次已安装的新版管理器，让它部署内嵌的 UAPI 7 `ksud`。
4. 部署完成后再重启一次；预期新 `ksud` 正常触发 `on_boot_completed triggered!`，Zygisk Next 903 与 LSPosed 启动。
   UAPI 7 内核不能继续由旧 v3.0.0 管理器/旧 `ksud` 维护。

## 已验证（2026-12-26，vermeer，活动槽 `_b`）

- 在全新的 `out7` 目录全量构建：Android clang 14.0.7 `-j12 Image`，退出码 **0**，日志无编译/链接错误；固件身份保持 `build-user@build-host`、`#1`、`Fri Jul 24 09:15:28 UTC 2026`。
- `vmlinux` 符号包含 `ksu_avc_spoof_init`、`ksu_avc_spoof_enable/disable/late_init`、`ksu_avc_spoof_rewrite_tsid`、`ksu_avc_spoof_enabled`；该布尔对象首字节为 **`0x01`**，确认默认启用进了最终镜像。
- 管理器启动后日志出现 `Feature Check id: "avc_spoof"` / `Feature Get id: "avc_spoof", config: true`，以及 `ksud::kpm: KPM: version check ok: 3584 (19:40:23 Oct 26 2026)`。
- `fastboot flash boot_b`：`Sending ... OKAY`、`Writing ... OKAY`，退出码 0；`/proc/version` 为本次构建的 `#1 SMP PREEMPT ... clang 14.0.7`。
- 升级后的 UAPI 7 `ksud` 在首轮开机后成功将 Download 中的 `Zygisk-Next-1.5.3-903-ee759c9-release.zip` 安装到 `modules_update/zygisksu`，日志 `Module zygisksu installed successfully!`。
- 激活重启后的新启动周期：`ksud::init_event: on_boot_completed triggered!`、`safemode: false`；进程有 `ksud temporary-root watch`、`zn-nsdaemon-zygote(_secondary)`、`zn-zygisk-companion64 zygisk_lsposed`、`zygote_next`、`lspd`。
- LSPosed 框架日志大量 `LSPosedFramework` 注入记录，包含 `bootstrap=module_loaded_complete`、模块加载完成、SystemUI/系统服务/蓝牙 hook 安装。个别模块规则仍可能因 Android 17 字段访问限制单独报错，例如 HyperCeiler 的 `MoreVpnTypes` 私有 final 字段；这不是 LSPosed 守护进程未启动。

## 构建说明与边界

- 预编译镜像实际由已有验证过的 WSL `ack402` 工作树 + 全新 `out7` 构建，KernelSU 符号链接指向官方 `KernelSU-uapi7/kernel`；`SukiSU version: 30000 [v3.0.0-c776d8ab@builtin]` 中 `30000` 是上游在本地浅快照无提交计数时的版本戳回退值，**不是 UAPI**；协议值由 `KERNEL_SU_UAPI_VERSION=7` 与运行时 `kernel=7` 单独确认。
- 仓库 `build/build.sh` 已更新源码固定、官方远端、UAPI 7/原生 AVC 断言，并移除旧兼容补丁调用；本次发布产物不是用仓库通用脚本从零重跑得到的，通用脚本的联网拉取/端到端重建未在本轮重新验证。
- v2.0.0 是 UAPI 6；新管理器内嵌的 `ksud uapi: 7` 与回滚后的 UAPI 6 内核同样会版本失配。若需完整回滚到 v2.0.0，应同时恢复旧内核和匹配的旧管理器/`ksud` 用户态；本次刷机前已原样备份本机 `boot_b`（192 MiB，SHA256 `b13109d293084c49ca4f8a1d07bdead1dbb7fa99ca24c0e9b57f5411ed8404c7`），`boot_a` 未改动。
- AVB 必须保持关闭；OTA 会失败；升级内核后需重新注入 kpimg。

---

# v2.0.0 — 适配 HyperOS 4 / Android 17（OS4.0.2.0.XNKCNXM）

面向 **Redmi K70（vermeer / SM8550）**。内核升级到 **5.15.197**，用于澎湃 4（Android 17）；
**与 v1.x（澎湃 3 / Android 16，5.15.194）不通用，不能混刷**。

## 内核

- 源码：AOSP ACK `android13-5.15`，提交 `6a42d5ffa908`（与官方 4.0.2.0 `boot.img` 内内核同一提交）
- 版本串：`5.15.197-android13-8-00017-g6a42d5ffa908-ab15936251`，vermagic 与原厂逐字一致
- 构建标识与原厂一致：`build-user@build-host`、`#1`、`Fri Jul 24 09:15:28 UTC 2026`（linux_banner 与官方 `boot.img` 305 字节完全相同）
- 配置：官方 4.0.2.0 `gki_defconfig` + 本仓库 `build/fragment.config`（KSU / SUSFS / KPM / NoMount / BBG / BBR / CAKE / IPSet / DAMON / CIFS / ThinLTO 等）
- 补丁与 v1.2.0 相同：SukiSU-Nova builtin `4bec532d`、SUSFS v2.4.0、NoMount、Baseband Guard、KPM（kpimg 注入）、AVC 兼容、ptrace leak fix
- 注意：v1.x 内核基于 5.15.194（Android 16 / 澎湃 3），**不能用于澎湃 4**；本版基于 5.15.197（Android 17 / 澎湃 4）。

## 文件

| 文件 | 说明 | SHA256 |
|---|---|---|
| `boot-vermeer-402-kpm.img` | **推荐**，含 KPM 注入 | `00f22ffc07bea495d6c13a8dae5747e1d9a5327f1ee1a4193e81dfdc03032837` |
| `boot-vermeer-402.img` | 不含 KPM 的干净镜像 | `a904090061ad5274135aaee47cb4594340eba93b4d85c14831e5e1416b2d28f1` |
| `Image-402` | 裸内核（无 kpimg） | `bca8f8fdf637843e8da9ca5d7ed25316b199763af441a9a9fc59c6c2f1872625` |

## 刷入

```bat
fastboot flash boot boot-vermeer-402-kpm.img
fastboot reboot
```

## 已验证

- 启动 `OS4.0.2.0.XNKCNXM` 正常，KSU builtin 可用（`su` 正常），KPM `3584`、SUSFS `v2.4.0`
- `uname -a` / `/proc/version` / `/proc/sys/kernel/version` 与官方 4.0.2.0 `boot.img` 一致

## 注意事项

- **与 v1.x 不通用**：v1.x 是澎湃 3（Android 16 / 5.15.194）的内核，本版是澎湃 4（Android 17 / 5.15.197），不要混刷。
- **Android 17 下旧版 KSU 模块可能不兼容**：部分依赖 Zygisk/ptrace 注入的模块会让 `zygote_next` 反复崩溃，
  导致 Chrome/Edge 等需要 app zygote 的应用卡启动页（`Failed to start a native process`）。
  排查时禁用全部模块后正常——这属于模块兼容问题，不是内核问题；更新系统后请更新或禁用不兼容模块。
- AVB 必须保持关闭；OTA 会失败；升级内核后需重新注入 kpimg。

---

# v1.2.0 — 构建串对齐原厂（一致性检测）

面向 **Redmi K70（vermeer / SM8550）**。内核代码与 v1.1.0 的 #16 相同，只改构建标识。

## 动机

部分检测（如「春秋检测」）读取 `uname` 的版本字符串/构建时间，与预设基线比对，
并做一致性交叉校验（`uname` ↔ `/proc/version` ↔ `/proc/sys/kernel/version`）。
SUSFS 的 `SPOOF_UNAME` 只钩 `newuname` 系统调用，`/proc/version` 与 `/proc/sys/kernel/version`
仍是真实构建串，于是出现「`uname` 已伪装、一致性判定仍失败」。本版把构建串直接编译成原厂值。

## 变更

`build/build.sh` 固定：

- `KBUILD_BUILD_USER=build-user`
- `KBUILD_BUILD_HOST=build-host`
- `KBUILD_BUILD_VERSION=1`
- `KBUILD_BUILD_TIMESTAMP="Wed Apr 15 01:39:41 UTC 2026"`

结果：`uname -v`、`/proc/version`、`/proc/sys/kernel/version` 与官方
`OS3.0.308.0.WNKCNXM` 的 `boot.img` 一致（linux_banner 305 字节完全相同，逐字节比对通过）。

其余不变：SukiSU-Nova builtin、SUSFS v2.4.0、KPM（kpimg 注入）、406 个 vendor_dlkm 模块。

## 文件

| 文件 | 说明 | SHA256 |
|---|---|---|
| `boot-vermeer-308-kpm.img` | **推荐**，含 KPM 注入 | `1a4b03b500c06c25a45e551735bc1b9ae3ddf767def70a59f5beab266fa7dcd5` |
| `boot-vermeer-308.img` | 不含 KPM 的干净镜像 | `f7855cab352e58ef66aa28ad15a6c0b0149c3e5c6a2c8d946e634d7a6464ab3b` |
| `Image-308` | 裸内核（无 kpimg） | `424358859f1ea49793d2e9adb885c34ff9449d782f26a23a2f6143d494730130` |

## 已验证

- `uname -a` → `... #1 SMP PREEMPT Wed Apr 15 01:39:41 UTC 2026`
- `/proc/version` 与官方 `boot.img` 的 linux_banner 逐字节相同（305 B）
- `/proc/sys/kernel/version` → `#1 SMP PREEMPT Wed Apr 15 01:39:41 UTC 2026`
- 406 个 `vendor_dlkm` 模块加载；KPM `3584 (19:40:23 Oct 26 2026)`；SUSFS `v2.4.0`

## 已知限制

- 字符串已与官方一致，但**解锁 BL** 的 `ro.boot.verifiedbootstate=orange`、KSU/SUSFS 痕迹等
  仍可能被其它判据检出。
- AVB 必须保持关闭；OTA 会失败；升级内核后需重新注入 kpimg。

---

# v1.1.0 — 内核 #13（NoMount 内置 + BBG + 网络/文件系统增强）

面向 **Redmi K70（vermeer / SM8550）**，在同一 ACK 提交、同一版本串上继续增量。

## 相比 v1.0.0 新增

### 内核（#12）

- **SUSFS Ptrace Leak Fix**：上游 `gki_ptrace.patch`，堵 `PTRACE_GETEVENTMSG` 返回过期 PID 的信息泄露
- **BBR**：`CONFIG_TCP_CONG_ADVANCED` + `CONFIG_TCP_CONG_BBR` + `CONFIG_DEFAULT_BBR`（默认拥塞控制）
- **CAKE**：`CONFIG_NET_SCH_CAKE`
- **IPSet**：`CONFIG_IP_SET`
- **DAMON**：`CONFIG_DAMON_VADDR` + `CONFIG_DAMON_DBGFS`（此前只有 core，等于没启用）

### 内核（#13）

- **NoMount v2.3.1（builtin）**：`fs/nomount` + `CONFIG_NOMOUNT=y`，纯 VFS 路径重定向，注入不产生任何挂载
- **Baseband Guard（LSM）**：`CONFIG_BBG=y`，`CONFIG_LSM` 追加 `baseband_guard`（放在 `selinux` 之后）
- **CIFS/SMB 客户端**：`CONFIG_CIFS=y` + XATTR/POSIX + `NLS_UTF8`

## 文件

| 文件 | 说明 | SHA256 |
|---|---|---|
| `boot-vermeer-13-kpm.img` | **推荐**，含 KPM 注入，刷 b 槽 | `3df475e8588560f050379b1178d921c3cd0639188d7e437c163ca3ee6ed2cdac` |
| `boot-vermeer-13.img` | 不含 KPM 的干净镜像 | `902966f4048d08aa62a451d4a1e5b2c5095994c0b07d89215e51aec7118b389f` |
| `Image-13` | 裸内核（无 kpimg） | `f86ad6cf9a02b0e4e28ebaf2df17641a9da1216e695a786628accb275fb516ac` |

## 刷入

```bat
fastboot --disable-verity --disable-verification flash vbmeta_b vbmeta.img   :: 仅首次
fastboot flash boot_b boot-vermeer-13-kpm.img
fastboot --set-active=b
fastboot reboot
```

回滚：`fastboot --set-active=a`（a 槽保留旧镜像）或重刷 v1.0.0 的 `*-kpm.img`。

## 已验证

- 406 个原厂 `vendor_dlkm` 模块全部加载；KPM `3584 (19:40:23 Oct 26 2026)`
- `tcp_congestion_control` = `bbr`；`tc qdisc add dev lo root cake` 成功
- `/sys/kernel/debug/damon/` 有 `attrs / kdamond_pid / monitor_on / schemes` 等节点
- `/proc/filesystems` 含 `nodev cifs`
- BBG 拦截实测：非信任进程写块设备 → `EPERM`，dmesg 有 `baseband_guard: deny write to protected partition`
- NoMount：`/odm/firmware` 下 248 个振动音效文件、APEX 证书目录等全部走 VFS 注入，`/proc/self/mountinfo` 对应行数为 0

## 已知限制

- **不要安装 NoMount 官方 metamodule**：会在 `post-fs-data` 阶段死锁导致卡开机，详见 `docs/NOMOUNT.md`
- BBG 默认拒绝 su 派生进程写块设备：系统内 `dd` 备份/恢复会失败（fastboot 不受影响）
- AVB 校验必须保持关闭；OTA 会失败
- 升级本项目内核后需要重新注入 kpimg，否则 KPM 变回「不支持」

---

# v1.0.0 — vermeer GKI 5.15.194（SukiSU-Nova + SUSFS + KPM）

首个公开版本，面向 **Redmi K70（vermeer / SM8550）**，基于与官方同源的 GKI 内核构建。

## 内核

- 源码：AOSP ACK `android13-5.15`，提交 `f4321180a397`（与原厂 `boot.img` 内内核同一提交）
- 版本串：`5.15.194-android13-8-00019-gf4321180a397-ab15212794`，**vermagic 与原厂逐字一致**
- 工具链：Android clang 14.0.7（`r450784e`，与原厂相同）
- 配置：官方 `gki_defconfig` + `CONFIG_LTO_CLANG_THIN`（原厂 FullLTO，KMI/ABI 不变）
- 构建标识：`android@build`（中性）

## 功能

- **SukiSU-Nova**（`builtin` 分支 `4bec532`，GKI 内置模式）
- **SUSFS v2.4.0** 全功能
- **KPM**：已注入 `kpimg`（superkey `123`）
- **AVC 日志伪装**：默认开启，可自由开关
- 原厂 `vendor_dlkm` 模块无需替换（实测 406 个模块全部加载）

## 文件

| 文件 | 说明 | SHA256 |
|---|---|---|
| `boot-vermeer-sukisu-susfs-kpm.img` | **推荐**，含 KPM 注入 | `eb4827903d2452079e5a10ad8e9259f81bf79a5d9cb485eb7beb93cc79d57791` |
| `boot-vermeer-sukisu-susfs.img` | 不含 KPM 的干净镜像 | `53e934f18f99b7f44b468cf58641769569f29410c0ecf2d9255bc70de7df0a97` |
| `AnyKernel3-vermeer-sukisu-susfs.zip` | 卡刷包（**不含** kpimg） | `46ca81150cc74e49f62ba1ec45057eb06b5d3ae9147fe1b560f3e838fa528710` |
| `Image` | 裸内核 | `640f87a501adbf56de27d5539fc0d385396428ba21d03571beec2b37f4a6eea0` |