# vermeer-gki-sukisu-susfs

中文 | [English](README.en.md)

> ## NoMount：v2.1.1 起改为外置匹配 LKM，内核不再内置
>
> - ✅ **推荐组合**：刷本版 `boot-vermeer-uapi7-avc-nomount-kpm.img`（`# CONFIG_NOMOUNT is not set`），再安装 [`addon/nomount/dist/NoMount-v2.4.0-vermeer-lkm1.zip`](addon/nomount/dist/NoMount-v2.4.0-vermeer-lkm1.zip)（SHA256 `293c0b6aba71d7cb1ece18fde09a76fbc6b9b34d2b334f3475617101ccfe9d52`）。
> - 驱动改为独立 `nomount.ko`（上游 `master cd1cc93`，含 v2.4.0 与后续修复，协议 v24），由该模块在 `service` 阶段用 `ksud insmod` 加载；内核镜像不再编入 NoMount。
> - 官方发布包的通用 LKM 按 GKI `5.15.202-android13-5.15.202_r00-dirty` 构建，与本机 `5.15.197-android13-8-…` 的 vermagic 不匹配，不能直接替代随包 `.ko`；本仓库对当前定制内核单独编译、实测了匹配驱动。
> - 仍**不使用**上游 `metamodule=true` 的模块（旧实测在 SukiSU-Nova + SUSFS + HyperOS 上可能 `post-fs-data` 卡开机）；本版模块不接管其他模块挂载，按 `service` 阶段显式规则注入。
> - v2.1.0 及更早是内置驱动，继续使用各自 Release 的镜像与旧模块；v2.1.1 新镜像不要配旧的内置工具包。出问题恢复：开机连按音量键 **3 次** 进 KernelSU 安全模式。
>
> 详细说明：[`docs/NOMOUNT.md`](docs/NOMOUNT.md) · [`addon/nomount/README.md`](addon/nomount/README.md)

Redmi K70（`vermeer` / SM8550）的 **GKI 5.15.197** 自编译内核：
**SukiSU-Nova（内置 root）+ SUSFS + NoMount + Baseband Guard + KPM（KernelPatch）**，
只替换内核、保留原厂 `vendor_dlkm` 模块。

> 本项目基于 Google AOSP ACK：`kernel/common` 分支 `android13-5.15`，提交 `6a42d5ffa908`
> —— 与 Redmi K70 官方 `OS4.0.2.0.XNKCNXM` 的 `boot.img` 内内核是**同一个提交**。
> 内核版本字符串保持与官方一致：
> `5.15.197-android13-8-00017-g6a42d5ffa908-ab15936251`

> 当前版本 **v2.1.1**：在 v2.1.0 的澎湃 4 / Android 17（`OS4.0.2.0.XNKCNXM`，5.15.197）UAPI 7 基线之上，**NoMount 改为外置匹配 LKM、内核不再内置**；
> SukiSU-Nova 升级到官方 `builtin c776d8ab`，内核 **UAPI 7**，原生 **AVC audit spoof 默认启用**；
> 面向要求 `KernelSU UAPI >= 7` 的模块，本项目已实测 Zygisk Next `1.5.3 (903-ee759c9-release)` + LSPosed。
> 构建标识固定为原厂值（`build-user@build-host`、`#1`、`Fri Jul 24 09:15:28 UTC 2026`），
> 因此 `uname -v`、`/proc/version`、`/proc/sys/kernel/version` 与官方
> `OS4.0.2.0.XNKCNXM` 的 `boot.img` 逐字节一致。
> ⚠️ **v2.x（澎湃 4 / 5.15.197）与 v1.x（澎湃 3 / 5.15.194）不通用，不要混刷。**
> ⚠️ **v2.1.1 必须搭配官方 SukiSU Nova 管理器 v3.0.1（内嵌 `ksud 3.0.1, uapi: 7`）。**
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
| NoMount v2.4.0（外置 LKM） | 纯 VFS 层路径重定向：注入模块文件**不产生任何挂载**，`/proc/mounts` 干净；内核 `# CONFIG_NOMOUNT is not set`，由 vermeer 模块携带匹配的 `nomount.ko`（master `cd1cc93`，协议 v24）并在 `service` 阶段加载 |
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
fastboot flash boot_b boot-vermeer-uapi7-avc-nomount-kpm.img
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
./build/package.sh /path/to/verified-template-boot.img  # 无 KPM plain boot + 本地 AnyKernel3 zip
# 可选：经 adb 用管理器 APK 自带工具注入 KPM（不是发布镜像的逐字节复现路径，见 docs/KPM.md）
./build/inject-kpm.sh release/boot-vermeer-uapi7-avc-nomount.img /path/to/apk-with-verified-kpimg.apk
```

可选增量：

```bash
./build/nomount.sh    # 不再改内核；为已生成 Module.symvers 的无内置内核编译匹配的外部 nomount.ko
./build/bbg.sh        # 集成 Baseband Guard（security/baseband-guard + CONFIG_LSM）
```

产物在 `.work/` 与 `release/`。

> `build/package.sh` 默认生成无 KPM 的 `boot-vermeer-uapi7-avc-nomount.img` 和本地 `AnyKernel3-vermeer-uapi7-avc-nomount.zip`，二者都不是 v2.1.1 Release 附件。`build/inject-kpm.sh` 是实验/自用便利脚本：它使用 APK 自带的 ARM64 `kptools`，而发布 KPM 镜像是用宿主 x86-64 `kptools e00` + 原始 `kpimg` 打的；脚本默认只接受发布同款 `kpimg`（SHA256 `ab020f31…`），细节和校验值见 [`docs/KPM.md`](docs/KPM.md)。

### 发布产物（v2.1.1）

| 文件 | 说明 | SHA256 |
|---|---|---|
| `boot-vermeer-uapi7-avc-nomount-kpm.img` | **推荐**，UAPI 7 + 原生 AVC spoof + KPM 注入；**内核不内置 NoMount** | `4763bf57c3119be33971f75f7c693fe155106073e3f05c13451dc6536e6d1854` |
| `boot-vermeer-uapi7-avc-nomount.img` | 不含 KPM 的干净镜像；同样不内置 NoMount | `6bd05fd2f447681f17ca236c6c686ceb691f82ba6418cd9be2e6afa74b18a8f0` |
| `Image-uapi7-avc-nomount.bin` | 裸内核（无 kpimg，42,330,624 字节） | `6e5e976dde2cc81b1046523db729be4f58dc55a9cd1b5eded5bf78ab15d67948` |
| `NoMount-v2.4.0-vermeer-lkm1.zip` | vermeer LKM 配套模块（nm/WebUI v2.4.0 + 匹配驱动 + 开源规则脚本） | `293c0b6aba71d7cb1ece18fde09a76fbc6b9b34d2b334f3475617101ccfe9d52` |

> v2.1.0 的 `boot-vermeer-uapi7-avc-kpm.img` 是仍带内置 NoMount v2.3.1 的最后版本，保留用于回滚；v2.0.0 的 UAPI 6 镜像需与旧管理器/ksud 一起使用。


发布镜像按原厂构建标识编译：`KBUILD_BUILD_USER=build-user`、`KBUILD_BUILD_HOST=build-host`、`KBUILD_BUILD_VERSION=1`、`KBUILD_BUILD_TIMESTAMP="Fri Jul 24 09:15:28 UTC 2026"`，因此 `uname -v`、`/proc/version`、`/proc/sys/kernel/version` 与官方 `OS4.0.2.0.XNKCNXM` 的 `boot.img` 逐字一致，同时仍不含构建者个人信息。历史版本见 [`docs/RELEASE_NOTES.md`](docs/RELEASE_NOTES.md)。

---

## 仓库结构

```
build/build.sh              一键编译（下载 → 打补丁 → 配置 → 编译）
build/package.sh            重打包 boot.img、生成 AnyKernel3 zip
build/inject-kpm.sh         通过 adb 在手机上用 kptools 注入 kpimg
build/nomount.sh            使用无内置内核的 out/Module.symvers 编译上游匹配的外部 nomount.ko
build/bbg.sh                集成 Baseband Guard LSM（含 CONFIG_LSM 顺序）
addon/nomount/              vermeer LKM 模块源码（service 加载驱动 + 规则 + WebUI 打包）
build/fragment.config       在 gki_defconfig 之上追加的配置项
build/patch_avc_compat.py   历史 v3.0.0/UAPI 6 的兼容补丁；v2.1.0 不调用（见「设计说明」）
tools/repack_boot.py        boot v4 仅替换内核区并自校验（header/payload/tail/padding）
tools/extract_kpm.py        提取管理器 APK 自带的 kptools / kpimg 并打印大小与 SHA256
anykernel3/anykernel.sh     AnyKernel3 配置（vermeer，GKI 5.15.197）
docs/FLASH.md               刷机步骤与回滚
docs/TROUBLESHOOTING.md     踩过的坑与排查方法
docs/KPM.md                 KPM 的注入原理与重打流程
docs/NOMOUNT.md             NoMount 外置 LKM 架构、构建、验证与 UID 隔离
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

### 5. NoMount：外置匹配 LKM，仍不使用官方 metamodule

v2.1.0 及以前把 NoMount 直接编进内核，每次上游更新都要重新移植并重刷内核；v2.1.1 起内核默认不内置（`# CONFIG_NOMOUNT is not set`）。
官方通用 LKM 的 vermagic 为 GKI `5.15.202` 系，不能直接用于本机定制 `5.15.197`，所以发布镜像配套的 `nomount.ko` 是用本仓库内核源码、配置、clang 与 `Module.symvers` 编译的匹配模块，由 vermeer 模块在开机 `service` 阶段 `ksud insmod` 加载。
以后升级上游通常只需对同一无内置内核重编 `.ko` 并重打包模块，不必重刷内核。
NoMount 的 **metamodule** 仍不采用：它会在 `post-fs-data` 阶段接管全部模块挂载，在本机旧实测会卡开机；本模块不接管其他模块挂载，只加载自己的驱动并按显式规则注入。详见 [docs/NOMOUNT.md](docs/NOMOUNT.md)。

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
- **NoMount LKM 与内核构建绑定**：`addon/nomount/lkm/nomount.ko` 的 vermagic/符号 CRC 对应本仓库 v2.1.1 内核；重编内核或换用其它内核后需按 `docs/NOMOUNT.md` 重编匹配 LKM，不能直接套用官方通用 `.ko`。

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
