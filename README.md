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
> - 安装：KernelSU 管理器安装该 zip → 重启；内核需已内置 `CONFIG_NOMOUNT=y`（本仓库 v2.0.0 内核满足）。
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

> 当前版本 **v2.0.0**：适配澎湃 4 / Android 17（`OS4.0.2.0.XNKCNXM`，内核 5.15.197），
> 构建标识固定为原厂值（`build-user@build-host`、`#1`、`Fri Jul 24 09:15:28 UTC 2026`），
> 因此 `uname -v`、`/proc/version`、`/proc/sys/kernel/version` 与官方
> `OS4.0.2.0.XNKCNXM` 的 `boot.img` 逐字节一致。
> ⚠️ **v2.x（澎湃 4 / 5.15.197）与 v1.x（澎湃 3 / 5.15.194）不通用，不要混刷。**

---

## 特性

| 功能 | 说明 |
|---|---|
| 内核版本 | `5.15.197-android13-8-00017-g6a42d5ffa908-ab15936251`，vermagic 与原厂逐字一致 |
| SukiSU-Nova | `builtin` 分支，`CONFIG_KSU=y`，管理器显示 **GKI 模式** |
| SUSFS v2.4.0 | `SUS_PATH` / `SUS_MOUNT` / `SUS_KSTAT` / `SUS_MAP` / `OPEN_REDIRECT` / `SPOOF_UNAME` / `SPOOF_CMDLINE_OR_BOOTCONFIG` / `HIDE_KSU_SUSFS_SYMBOLS` / `PRIORITY_UID_FILTER` / `ENABLE_LOG` 全开 |
| SUSFS Ptrace Leak Fix | 上游 `gki_ptrace.patch`：堵 `PTRACE_GETEVENTMSG` 返回过期（zygote）PID 的信息泄露 |
| NoMount v2.3.1（内置） | 纯 VFS 层路径重定向：注入模块文件**不产生任何挂载**，`/proc/mounts` 干净；只读 `erofs` 分区也能"写入" |
| Baseband Guard (BBG) | 轻量 LSM，默认拒绝非信任进程对块设备的写/危险 ioctl，降低误刷/恶意格式化关键分区的风险 |
| 网络 | **BBR**（默认拥塞控制）/ **CAKE** / **IPSet** / WireGuard / TUN / fq_codel |
| 内存/观测 | **DAMON**（`VADDR` + `DBGFS`）/ MGLRU / PSI / zram(zstd) |
| 文件系统 | **CIFS/SMB 客户端**（内置）/ F2FS 压缩 / EROFS / overlayfs / fs-verity |
| KPM | `CONFIG_KPM=y` + `kpimg` 注入（`kptools -p -s 123`） |
| AVC 日志伪装 | 默认开启，且可在管理器「设置 → AVC 日志伪装」自由开关 |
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
fastboot flash boot_b boot-vermeer-402-kpm.img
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
./build/inject-kpm.sh release/boot-vermeer-sukisu-susfs.img /path/to/SukiSU-Nova.apk
```

可选增量：

```bash
./build/nomount.sh    # 把 NoMount 内置进内核（fs/nomount + CONFIG_NOMOUNT=y）
./build/bbg.sh        # 集成 Baseband Guard（security/baseband-guard + CONFIG_LSM）
```

产物在 `.work/` 与 `release/`。

### 发布产物（v2.0.0）

| 文件 | 说明 | SHA256 |
|---|---|---|
| `boot-vermeer-402-kpm.img` | **推荐**，含 KPM 注入 | `00f22ffc07bea495d6c13a8dae5747e1d9a5327f1ee1a4193e81dfdc03032837` |
| `boot-vermeer-402.img` | 不含 KPM 的干净镜像 | `a904090061ad5274135aaee47cb4594340eba93b4d85c14831e5e1416b2d28f1` |
| `Image-402` | 裸内核（无 kpimg） | `bca8f8fdf637843e8da9ca5d7ed25316b199763af441a9a9fc59c6c2f1872625` |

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
build/patch_avc_compat.py   AVC 日志伪装的 feature 兼容补丁（见「设计说明」）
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

### 1. 为什么用 `builtin` 分支而不是 `main`

SukiSU-Nova 的 **`main` 分支没有 `CONFIG_KSU_SUSFS`**，SUSFS 的原生集成只存在于
`builtin` 分支。用 `main`（含 v3.0.0 发布标签）编出来的内核会丢掉 SUSFS。

代价是 `builtin` 分支没有管理器 v3.0.0 使用的 `KSU_FEATURE_AVC_SPOOF = 10003`，
所以 `build/patch_avc_compat.py` 在 `kernel/policy/feature.c` 里补了一个兼容 handler。

### 2. AVC 日志伪装的读法（重要坑）

`fs/susfs.c` 里 `susfs_is_avc_log_spoofing_enabled` 用 `DEFINE_STATIC_KEY_TRUE` 定义，
**必须用 `static_key_enabled(&key.key)` 直接读标志位**：

```c
/* 正确 */
*value = static_key_enabled(&susfs_is_avc_log_spoofing_enabled.key) ? 1 : 0;

/* 错误：static_branch_unlikely() 是跳转标签站点，
   在极性与定义不一致时永远读到 0，表现为"能显示、点不动" */
*value = static_branch_unlikely(&susfs_is_avc_log_spoofing_enabled) ? 1 : 0;
```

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
- **Android 17 下旧版 KSU 模块可能不兼容**：部分依赖 Zygisk/ptrace 注入的模块会让 `zygote_next` 反复崩溃，
  导致 Chrome/Edge 等需要 app zygote 的应用卡启动页（`Failed to start a native process`）；
  排查时禁用全部模块后正常——这属于模块兼容问题，不是内核问题。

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
