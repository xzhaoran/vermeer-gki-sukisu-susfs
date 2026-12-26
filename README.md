# vermeer-gki-sukisu-susfs

中文 | [English](README.en.md)

> ## ⚠️ NoMount：不要用上游原版，必须用本仓库的适配版
>
> - ❌ **不要**安装上游 [maxsteeel/nomount](https://github.com/maxsteeel/nomount) 的官方模块（metamodule）。
>   在本内核（SukiSU-Nova + SUSFS + HyperOS A16/A17）上它会在 `post-fs-data` 阶段卡死：**卡在开机 logo，adb 都起不来**。
> - ❌ **不要**用任何早期打包的 NoMount 包（`v2.3.1-vermeer1`、`r2` 旧包）。它们带
>   `chmod /proc/config.gz`，会让 Android 16 的 system_server 读不到内核配置而 `CHECK` abort，
>   **system_server 反复重启 → 卡开机**。
> - ✅ **只用** [`addon/nomount/dist/NoMount-vermeer-2.3.1.zip`](addon/nomount/dist/NoMount-vermeer-2.3.1.zip)
>   （SHA256 `d40d59f158e21ea78d15a53ef479e11a408083fe111a3fbc6f5c37c65d6e62de`）。
>   它移除了 metamodule、移除了 `chmod`、修好了安装脚本，并且注入过程有限时保护。
> - 安装：KernelSU 管理器安装该 zip → 重启；内核需已内置 `CONFIG_NOMOUNT=y`（本仓库 v2.1.0 内核满足）。
> - 出问题恢复：开机时连按音量键 **3 次** 进 KernelSU 安全模式。
>
> 详细说明：[`docs/NOMOUNT.md`](docs/NOMOUNT.md) · [`addon/nomount/README.md`](addon/nomount/README.md)

Redmi K70（`vermeer` / SM8550）的 **GKI 5.15.197** 自编译内核：
**SukiSU-Nova（内置 root）+ SUSFS + NoMount + Baseband Guard + KPM（KernelPatch）**，
只替换内核、保留原厂 `vendor_dlkm` 模块。

> 本项目基于 Google AOSP ACK：`kernel/common` 分支 `android13-5.15`，提交 `6a42d5ffa908`
> —— 与 Redmi K70 官方 `OS4.0.2.0.XNKCNXM` 的 `boot.img` 内内核是**同一个提交**。
> 内核版本字符串保持与官方一致：
> `5.15.197-android13-8-00017-g6a42d5ffa908-ab15936251`

> 当前版本 **v2.1.0**：内核基线仍是澎湃 4 / Android 17（`OS4.0.2.0.XNKCNXM`，5.15.197），
> SukiSU-Nova 升级到官方 `builtin c776d8ab`，内核 **UAPI 7**，原生 **AVC audit spoof 默认启用**；
> 面向要求 `KernelSU UAPI >= 7` 的模块，本项目已实测 Zygisk Next `1.5.3 (903-ee759c9-release)` + LSPosed。
> 构建标识固定为原厂值（`build-user@build-host`、`#1`、`Fri Jul 24 09:15:28 UTC 2026`），
> 因此 `uname -v`、`/proc/version`、`/proc/sys/kernel/version` 与官方
> `OS4.0.2.0.XNKCNXM` 的 `boot.img` 逐字节一致。
> ⚠️ **v2.x（澎湃 4 / 5.15.197）与 v1.x（澎湃 3 / 5.15.194）不通用，不要混刷。**
> ⚠️ **v2.1.0 必须搭配官方 SukiSU Nova 管理器 v3.0.1（内嵌 `ksud 3.0.1, uapi: 7`）。**
> 旧 `ksud uapi: 6` 仍可启动系统，但会报 `UAPI version mismatch: kernel=7, ksud=6` 并跳过开机模块事件；
> 首次刷入后请打开一次管理器部署新 `ksud` 并重启，Zygisk/LSPosed 等模块才会加载。详见 [`docs/UAPI7.md`](docs/UAPI7.md)。

---

## 特性

| 功能 | 说明 |
|---|---|
| 内核版本 | `5.15.197-android13-8-00017-g6a42d5ffa908-ab15936251`，vermagic 与原厂逐字一致 |
| SukiSU-Nova | 官方 `builtin c776d8ab`，`CONFIG_KSU=y`，**KernelSU UAPI 7**，管理器显示 **GKI 模式** |
| SUSFS v2.4.0 | `SUS_PATH` / `SUS_MOUNT` / `SUS_KSTAT` / `SUS_MAP` / `OPEN_REDIRECT` / `SPOOF_UNAME` / `SPOOF_CMDLINE_OR_BOOTCONFIG` / `HIDE_KSU_SUSFS_SYMBOLS` / `PRIORITY_UID_FILTER` / `ENABLE_LOG` 全开 |
| SUSFS Ptrace Leak Fix | 上游 `gki_ptrace.patch`：堵 `PTRACE_GETEVENTMSG` 返回过期（zygote）PID 的信息泄露 |
| NoMount v2.3.1（内置） | 纯 VFS 层路径重定向：注入模块文件**不产生任何挂载**，`/proc/mounts` 干净；只读 `erofs` 分区也能"写入" |
| Baseband Guard (BBG) | 轻量 LSM，默认拒绝非信任进程对块设备的写/危险 ioctl，降低误刷/恶意格式化关键分区的风险 |
| 网络 | **BBR**（默认拥塞控制）/ **CAKE** / **IPSet** / WireGuard / TUN / fq_codel |
| 内存/观测 | **DAMON**（`VADDR` + `DBGFS`）/ MGLRU / PSI / zram(zstd) |
| 文件系统 | **CIFS/SMB 客户端**（内置）/ F2FS 压缩 / EROFS / overlayfs / fs-verity |
| KPM | `CONFIG_KPM=y` + `kpimg` 注入（`kptools -p -s 123`） |
| AVC audit spoof | 新版原生 `feature/avc_spoof.c`，`ksu_avc_spoof_enabled = true` 编译默认开启，可在管理器开关；只改审计渲染 SID，不改 SELinux 决策 |
| 原厂模块兼容 | 只替换 boot 里的 kernel，原厂 `vendor_dlkm` 模块全部正常加载（4.0.2.0 实测 409 个） |

编译参数：官方 `gki_defconfig` + `CONFIG_LTO_CLANG_THIN`（原厂为 FullLTO，KMI/ABI 不变），
工具链为 **Android clang 14.0.7 (r450784e)**，与原厂内核相同。

---

## 快速开始

### 只刷（推荐）

```bat
:: 首次从原厂系统过来：关闭 AVB 校验（只需一次）
fastboot --disable-verity --disable-verification flash vbmeta vbmeta.img

:: 刷内核到 b 槽（先用 getvar current-slot 确认）
fastboot flash boot_b boot-vermeer-uapi7-avc-kpm.img
fastboot --set-active=b
fastboot reboot
```

> ⚠️ 必须刷 `*-kpm.img`：KPM 是二进制注入到 boot 镜像里的，普通内核镜像刷进去会让
> KPM 变回「内核不支持」。

### 从源码构建

需要 Linux 或 WSL2（Ubuntu 22.04+ 均可），约 30 GB 磁盘、12 GB 内存、联网。

```bash
git clone https://github.com/xzhaoran/vermeer-gki-sukisu-susfs.git
cd vermeer-gki-sukisu-susfs

./build/build.sh                                  # 拉源码/工具链 → 打补丁 → 编译 Image
./build/package.sh /path/to/stock/boot.img        # 重打包 boot.img + AnyKernel3 zip
./build/inject-kpm.sh release/boot-vermeer-uapi7-avc.img /path/to/SukiSU-Nova-v3.0.1.apk
```

可选增量：

```bash
./build/nomount.sh    # 把 NoMount 内置进内核（fs/nomount + CONFIG_NOMOUNT=y）
./build/bbg.sh        # 集成 Baseband Guard（security/baseband-guard + CONFIG_LSM）
```

产物在 `.work/` 与 `release/`。

### 发布产物（v2.1.0）

| 文件 | 说明 | SHA256 |
|---|---|---|
| `boot-vermeer-uapi7-avc-kpm.img` | **推荐**，UAPI 7 + 原生 AVC spoof，含 KPM 注入 | `c9ad6abfc60ea05b25e0c599cc3989e62c0251d60e262e8bc7cd57509fdff54b` |
| `boot-vermeer-uapi7-avc.img` | 不含 KPM 的干净镜像 | `47b12a8e3c28bbcf92d497e118d0bc5a9b0f9f0bac00921762199a14a52d08e8` |
| `Image-uapi7-avc.img` | 裸内核（无 kpimg，42,400,256 字节） | `88947bbd844e5b92a565cbbb4721af7e8a04920a469bf53049a5749816116832` |

> v2.0.0 的 UAPI 6 镜像 `boot-vermeer-402-kpm.img` 保留用于回滚（与匹配的旧管理器/ksud 一起使用）；它不能满足要求 UAPI 7 的模块。


发布镜像按原厂构建标识编译：`KBUILD_BUILD_USER=build-user`、`KBUILD_BUILD_HOST=build-host`、`KBUILD_BUILD_VERSION=1`、`KBUILD_BUILD_TIMESTAMP="Fri Jul 24 09:15:28 UTC 2026"`，因此 `uname -v`、`/proc/version`、`/proc/sys/kernel/version` 与官方 `OS4.0.2.0.XNKCNXM` 的 `boot.img` 逐字一致，同时仍不含构建者个人信息。历史版本见 [`docs/RELEASE_NOTES.md`](docs/RELEASE_NOTES.md)。

---

## 仓库结构

```
build/build.sh              一键编译（下载 → 打补丁 → 配置 → 编译）
build/package.sh            重打包 boot.img、生成 AnyKernel3 zip
build/inject-kpm.sh         通过 adb 在手机上用 kptools 注入 kpimg
build/nomount.sh            把 NoMount 集成进内核源码树并开启 CONFIG_NOMOUNT
build/bbg.sh                集成 Baseband Guard LSM（含 CONFIG_LSM 顺序）
build/nomount-service.sh    开机用 NoMount 规则注入模块文件（service 阶段）
build/fragment.config       在 gki_defconfig 之上追加的配置项
build/patch_avc_compat.py   历史 v3.0.0/UAPI 6 的兼容补丁；v2.1.0 不调用（见「设计说明」）
tools/repack_boot.py        boot.img 重打包（内置自校验）
tools/extract_kpm.py        从 SukiSU 管理器 APK 提取 kptools / kpimg
anykernel3/anykernel.sh     AnyKernel3 配置（vermeer 适配）
docs/FLASH.md               刷机步骤与回滚
docs/TROUBLESHOOTING.md     踩过的坑与排查方法
docs/KPM.md                 KPM 的注入原理与重打流程
docs/NOMOUNT.md             NoMount 集成、开机规则注入与 UID 隔离
docs/FEATURES.md            v1.1.0 新增内核配置项一览与取舍
```

---

## 设计说明（为什么这么做）

### 1. 为什么固定 `builtin c776d8ab`（UAPI 7）

SUSFS 的原生集成在 SukiSU-Nova 的 `builtin` 分支。v2.0.0 及以前固定旧提交 `4bec532d`（UAPI 6），
只能靠 `build/patch_avc_compat.py` 给旧 `policy/feature.c` 补 AVC 兼容 handler；旧补丁不适用于新版。
v2.1.0 的 `build/build.sh` 固定官方仓库 `shirkneko/SukiSU` 的 `builtin c776d8ab`，
校验 `KERNEL_SU_UAPI_VERSION == 7`，**不调用也不移植旧兼容补丁**；该脚本仅为历史 UAPI 6 构建保留。

### 2. 为什么原生 AVC audit spoof 默认是开的

新版在 `kernel/feature/avc_spoof.c` 自带实现，`ksu_avc_spoof_enabled` 编译默认 `true`，
`core/boot.c` 调用 `ksu_avc_spoof_init()`，并由内核 feature `KSU_FEATURE_AVC_SPOOF` 提供运行时开关；
不需要旧仓库的 SUSFS AVC compat。它只在审计渲染时重写目标 SID，不改变 AVC 允许/拒绝或 SELinux policy。
本次产物的 `vmlinux` 中该布尔对象首字节为 `0x01`，管理器也成功枚举到 `avc_spoof` feature。

> 历史说明：v2.0.0/UAPI 6 的兼容实现依赖 SUSFS 的 `static_key_enabled(&...key)` 读法；
> 排查旧镜像时仍可参考该结论，但不要把旧 handler 或 AVC 强制开启补丁套到 v2.1.0 上。

### 3. 为什么只换 kernel

GKI 2.0 的 ABI 是稳定的：同 `gki_defconfig` + 同编译器 + 同版本字符串编译出的内核，
导出的符号 CRC 与原厂一致，`vendor_dlkm` 里的原厂模块可以直接继续用（本项目实测 406 个模块全部加载）。

### 4. KPM 不是编译开关

`CONFIG_KPM=y` 只是让内核愿意受理 KPM 请求；真正干活的是 **KernelPatch（kpimg）**，
由管理器把 `kpimg` 以二进制形式注入 boot 镜像。所以每次重编内核都要重打一次补丁，
详见 [docs/KPM.md](docs/KPM.md)。

### 5. NoMount 不要用官方 metamodule

NoMount 的**metamodule** 会在 `post-fs-data` 阶段接管全部模块挂载，在本机
SukiSU-Nova + SUSFS + HyperOS A16/A17 组合上会**卡死开机**（`nm module load` 在该阶段死锁，
连 adbd 都起不来）。本项目改用「内核内置 + `service.d` 里逐条 `nm rule add`」，
实测重启不失效且不卡开机。详见 [docs/NOMOUNT.md](docs/NOMOUNT.md)。

---

## 已知限制

- `boot.img` 里的 AVB boot-signature 是旧的（自编译内核无厂商签名），**必须保持 AVB 校验关闭**；
  系统 OTA 会失败，升级前先刷回原厂 boot。
- **BBG 是默认拒绝**：su 派生的进程对块设备的写入会被 `EPERM`（系统内 `dd` 备份/恢复会失败；
  fastboot 刷机不受影响）。需要时见 `security/baseband-guard/baseband_guard.h` 的 `allowlist_names[]`。
- 只替换内核，未替换 `vendor_dlkm` 模块；若某机型的原厂模块对 CRC 敏感，需要一并替换。
- KPM 的 superkey 使用 KernelPatch 默认值 `123`（见 `docs/KPM.md`，可自行修改）。
- **必须使用与 UAPI 7 匹配的管理器/ksud**：官方 SukiSU Nova v3.0.1（APK versionCode 35203）内嵌 `ksud 3.0.1 (uapi: 7)`。
  只刷内核、仍让旧 `ksud uapi: 6` 处理开机事件时，系统能启动但 Zygisk/LSPosed 不会加载；
  打开一次新管理器部署 `ksud` 后重启即可。不要用旧管理器修补/覆盖本内核。
- Zygisk Next `1.5.3 (903-ee759c9-release)` 与 LSPosed 已在本版本实测；其它 Android 17 旧模块仍可能不兼容，需逐个排查。

---

## 致谢与许可

- [Google AOSP common kernel](https://android.googlesource.com/kernel/common)（GPL-2.0）
- [SukiSU-Nova](https://github.com/SukiSU-Nova/SukiSU-Nova)（GPL-3.0）
- [SUSFS / susfs4ksu](https://gitlab.com/simonpunk/susfs4ksu)（GPL-2.0）
- [NoMount](https://github.com/maxsteeel/nomount)（GPL-2.0）
- [Baseband-guard](https://github.com/vc-teahouse/Baseband-guard)（GPL-2.0）
- [WildKernels/kernel_patches](https://github.com/WildKernels/kernel_patches)（ptrace leak fix）
- [KernelPatch](https://github.com/bmax121/KernelPatch)（GPL-2.0）
- [AnyKernel3](https://github.com/osm0sis/AnyKernel3)（GPL-2.0）

本仓库的脚本与补丁以 **GPL-2.0** 发布，见 [LICENSE](LICENSE)。

> 刷机有风险，变砖自行负责。
