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