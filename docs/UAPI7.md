# v2.1.0：SukiSU-Nova UAPI 7 与原生 AVC audit spoof

本文记录 `vermeer-uapi7-avc` 内核的来源、构建/打包校验和升级时的用户态匹配要求。适用于 Redmi K70（vermeer）、HyperOS 4 / Android 17、GKI 5.15.197。

## 1. 为什么必须升级

Zygisk Next 的 `1.5.3 (903-ee759c9-release)` 安装脚本要求 `KernelSU UAPI >= 7`。旧内核是 builtin `4bec532d`，其 UAPI 宏和运行值均为 6；旧 `ksud` 版本输出为 `manager-ci-2-gfa770b1f (uapi: 6)`。只更换模块名前缀/改安装脚本不能补足内核 ABI。

v2.1.0 的实测成功链路是：**UAPI 7 内核 → 官方管理器 v3.0.1 部署匹配的 `ksud uapi: 7` → 模块正常安装并开机加载**。

## 2. 源码与改动

| 项目 | v2.0.0 | v2.1.0 |
|---|---|---|
| SukiSU-Nova 源码 | 旧 builtin `4bec532d`（UAPI 6） | 官方 `shirkneko/SukiSU` builtin `c776d8abddc2e67a4cfed5f2b6acff0f6869ada1`（2026-12-17） |
| `KERNEL_SU_UAPI_VERSION` | 6 | **7**（`kernel/include/uapi/supercall.h`、`uapi/supercall.h`） |
| 构建布局 | 旧多文件 / 旧 `policy/feature.c` | unity build（`core/unity.h` 折叠到 `core/init.o`） |
| AVC audit spoof | 旧 SUSFS/兼容 handler | **原生** `kernel/feature/avc_spoof.c`、`avc_audit.h`、`avc_audit_port.h`、feature `KSU_FEATURE_AVC_SPOOF` |
| 旧 `build/patch_avc_compat.py` | v3.0.0/UAPI 6 时代使用 | **不调用、不移植**，仅历史参考 |

构建源码保持官方干净状态：`git status --short` 为空，HEAD 为 `c776d8ab`。旧的兼容 marker `KSU_FEATURE_AVC_SPOOF_COMPAT` 只存在于独立的旧 `KernelSU/` 实验树，不在本版源码或最终产物中。

## 3. 原生 AVC audit spoof 默认启用

- `kernel/feature/avc_spoof.c`：`static bool ksu_avc_spoof_enabled = true;`（上游默认值，没有本地强制 false）。
- `kernel/core/boot.c` 调用 `ksu_avc_spoof_init()`；该函数注册原生 feature handler。启动尾段 `ksu_avc_spoof_late_init()` 在 `boot_completed` 后根据默认值安装/开启审计钩子；运行时 `KSU_FEATURE_AVC_SPOOF` 可查询/设置。
- 功能边界来自代码注释：只改 AVC 审计记录渲染用的目标 SID（避免 ksu/su 域被直接暴露为合成标签），**不改 AVC allow/deny 决策，不改 SELinux policy**。
- 编译后核对：最终 `out7/vmlinux` 的 `ksu_avc_spoof_enabled` 是 1 字节对象，实测其值为 **`0x01`**。`System.map` 含 `ksu_avc_spoof_init/enable/disable/late_init/rewrite_tsid`、`ksu_slow_avc_audit` 等符号。
- 管理器启动后日志可读到 `Feature { command: Check { id: "avc_spoof" } }` 与 `Feature { command: Get { id: "avc_spoof", config: true } }`。

## 4. 构建记录

本次不是从零下载，而是在已有完成内核适配的 WSL `~/kbuild/ack402`（5.15.197 + SUSFS v2.4.0 + NoMount/BBG 等）上，把 `drivers/kernelsu` 指向官方 `~/kbuild/KernelSU-uapi7/kernel`，使用全新 `~/kbuild/out7` 和 Android clang 14.0.7 (r450784e) 全量编译。

```sh
export PATH="$HOME/toolchains/clang-r450784e/bin:$PATH"
export KBUILD_BUILD_USER=build-user KBUILD_BUILD_HOST=build-host
export KBUILD_BUILD_VERSION=1
export KBUILD_BUILD_TIMESTAMP="Fri Jul 24 09:15:28 UTC 2026"
make -C "$HOME/kbuild/ack402" O="$HOME/kbuild/out7" ARCH=arm64 LLVM=1 \
  LOCALVERSION="-android13-8-00017-g6a42d5ffa908-ab15936251" -j12 Image
```

- 实际构建用包装器仅阻止浅克隆源码的 `version.mk` 在解析阶段联网 `git fetch --unshallow` / 查询发布计数。
- 日志版本行为 `SukiSU version: 30000 [v3.0.0-c776d8ab@builtin]`；`30000` 是上游 `VERSION_BASE` 在无法取得提交计数时的回退显示值，**不等于 UAPI**，也不代表发布标签是 v3.0.0。实际 UAPI 由宏、产物和运行时 `kernel=7` 三层确认。
- 日志结尾 `SORTTAB vmlinux`、`SYSMAP System.map`、`OBJCOPY arch/arm64/boot/Image`，退出码 0。
- 仓库 `build/build.sh` 已同步固定官方源和 `SUKISU_REF`，并断言 UAPI 7、原生 AVC 默认 true、旧 marker 不存在。**本轮没有用仓库通用脚本从空工作目录端到端重建**；发布产物来自上述已验证的增量工作树，不能把脚本语法检查当作完整重建测试。

产物（`D:\nh\out\`）：

| 文件 | 说明 | SHA256 |
|---|---|---|
| `Image-uapi7-avc.img` | 原始 arm64 Image，42,400,256 B | `88947bbd844e5b92a565cbbb4721af7e8a04920a469bf53049a5749816116832` |
| `boot-vermeer-uapi7-avc.img` | 从已验证的 `boot-vermeer-402.img` 模板仅替换 kernel 区，100,741,120 B | `47b12a8e3c28bbcf92d497e118d0bc5a9b0f9f0bac00921762199a14a52d08e8` |
| `boot-vermeer-uapi7-avc-kpm.img` | **推荐刷入**，同一模板 + KPM 注入，100,741,120 B | `c9ad6abfc60ea05b25e0c599cc3989e62c0251d60e262e8bc7cd57509fdff54b` |

新 Image 比旧 Image 大 77,824 B（19 页），所以 boot 长度允许页对齐增长。重打包后自校验：header 除 `kernel_size` 外不变、payload 与 raw Image 哈希一致、tail 未改。KPM 注入后 header `kernel_size=42,696,304`。

## 5. KPM 保留方式

只替换 boot 的 kernel 区会丢失二进制注入的 KPM；本版使用与 v2.0.0 相同的 `kptools -p -s 123` 和原始 `kpimg` 对 plain boot 重新注入。

校验方法：用同一 `kptools`、同一原始 `kpimg`、同一 `-s 123` 对旧 `boot-vermeer-402.img` 重放，输出 SHA256 与在用 `boot-vermeer-402-kpm.img` 完全相同（`00f22ffc…2837`，逐字节无差异）。之后对新的 plain boot 执行同一注入，得到 `boot-vermeer-uapi7-avc-kpm.img`。不要误用不同版本的 `kpimg`（例如带 veneer 的变体）；其内核载荷哈希会不同。

运行时证据：管理器/ksud 日志多次出现 `ksud::kpm: KPM: version check ok: 3584 (19:40:23 Oct 26 2026)`，KPM 页能枚举，说明新内核 + 注入仍匹配。

## 6. 首次刷入后的 UAPI 用户态切换（关键）

官方管理器 v3.0.1（APK `versionCode=35203`）内嵌的 `ksud` 是 `ksud 3.0.1 (uapi: 7)`；刷机前设备 `/data/adb/ksud` 仍是旧 `uapi: 6`。内核在下次开机立即变成 UAPI 7，而管理器只有被启动后才会向 `/data/adb` 部署其内嵌用户态。

首次开机的真实日志：

```text
KernelSU: ksud::cli: command: BootCompleted
KernelSU: ksud::init_event: UAPI version mismatch: kernel=7, ksud=6. Please update KernelSU!, skip on_boot_completed
KernelSU: ksud::builtin_zygisk: Zygisk daemon check for 'zygisksu': false
```

此时系统能正常到桌面，但 `zygiskd` / `lspd` 不存在，Zygisk/LSPosed 模块没有加载。打开一次新版管理器后，它识别内核、部署新 `ksud` 并可成功安装 preview 903；**再正常重启一次**后，新 `ksud` 在启动早期接管模块，日志：

```text
KernelSU: ksud temporary-root watch                         # root 进程
KernelSU: ksud::cli: command: BootCompleted
KernelSU: ksud::init_event: on_boot_completed triggered!
KernelSU: ksud::utils: safemode: false
KernelSU: ksud::kpm: KPM: version check ok: 3584 (19:40:23 Oct 26 2026)
```

验证进程与框架：

```sh
adb shell ps -A | grep -E "ksud|zygote_next|zn-|lspd"
# 典型成功项：
#   ksud temporary-root watch
#   zn-nsdaemon-zygote_secondary / zn-nsdaemon-zygote
#   zn-zygisk-companion64 zygisk_lsposed
#   zygote_next --name zygote_next ...
#   lspd
#   zn-companion64 zygisk_lsposed:arm64-v8a.so

adb logcat -d -b main -b system | grep -E "LSPosedFramework|LSPosed :|UAPI version mismatch"
```

重启后实测 `LSPosedFramework` 超过 450 行，出现 `bootstrap=module_loaded_complete`、多个模块 hook 安装及系统服务初始化。个别应用规则可能独立失败（例如 HyperCeiler 的 `MoreVpnTypes` 在 Android 17 对 private static final 字段反射失败）；这是单个 Xposed 模块规则问题，不是 `lspd` 没启动。

注意：新内核首轮启动后，`adb shell` 可能仍为 `uid=2000(shell)`；管理器及其派生 `ksud` 仍以 root 正常运行。不要把开发机 adb shell 的 uid 当作 KPM/LSPosed 是否运行的唯一依据，应看上述日志与进程。

## 7. 回滚边界

刷机前从手机 `boot_b` 原样读出 192 MiB 备份（不是现有 96 MiB 镜像加零填充，分区尾有旧数据）；其 SHA256 `b13109d293084c49ca4f8a1d07bdead1dbb7fa99ca24c0e9b57f5411ed8404c7` 与设备分区实测一致。前 96 MiB 与 `boot-vermeer-402-kpm.img` 逐字节相同，后 96 MiB 为尾数据。`boot_a` 未改。

仅回刷旧 boot 会得到 UAPI 6 内核，而 `/data/adb/ksud` 已经被新版部署成 UAPI 7，同样可能失配。完整回滚须同时恢复旧管理器并让它部署匹配的旧 `ksud`；紧急卡开机可开机连按音量键 3 次进 KernelSU 安全模式，或切回未改动的稳定槽。
