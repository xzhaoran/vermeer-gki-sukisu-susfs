# NoMount 集成与使用（vermeer / GKI 5.15.197，v2.1.1 外置 LKM）

从 **v2.1.1** 起，本项目的内核**不再内置 NoMount**，`CONFIG_NOMOUNT` 关闭。
NoMount 驱动改为独立 `nomount.ko`，由 SukiSU 里的 vermeer 适配模块携带，在开机 `service` 阶段加载；
模块同时提供 `nm` 命令、WebUI 和显式规则注入，仍然不是 `metamodule`。

## 1. 当前方案

| 组件 | 位置 / 版本 |
|---|---|
| 内核 | v2.1.1 `boot-vermeer-uapi7-avc-nomount-kpm.img`：5.15.197，`# CONFIG_NOMOUNT is not set` |
| 外部驱动 | `addon/nomount/lkm/nomount.ko`，上游 `master cd1cc93`（v2.4.0 + 后续修复），协议 v24 |
| 加载器 | 模块 `service.sh` 优先 `/data/adb/ksu/bin/ksud insmod`，回退 `lkm/lkmloader` |
| 用户态 | 上游 v2.4.0 `bin/nm-arm64` 与 `webroot/` |
| 安装包 | `NoMount-v2.4.0-vermeer-lkm1.zip`（`addon/nomount/dist/`） |

历史：v2.1.0 及以前是 `fs/nomount` + `CONFIG_NOMOUNT=y` 的内置驱动（v2.3.1，协议 23），
`NoMount-vermeer-2.3.1.zip` 只是它的 WebUI/CLI/规则工具模块。那个内核镜像仍保留在 v2.1.0 Release，但不要把它和本版推荐镜像混用。

## 2. 为什么不再内置、也不直接使用官方预编译 LKM

官方 release 的 `lkm/nomount-android13-5.15.ko` 由上游 GKI DDK 环境构建，`modinfo` 为：

```text
vermagic: 5.15.202-android13-5.15.202_r00-dirty SMP preempt mod_unload modversions aarch64
```

本机是自编译定制内核，运行串为 `5.15.197-android13-8-00017-g6a42d5ffa908-ab15936251`，
且带 SUSFS、KSU、KPM、ThinLTO/CFI 等定制。Linux 模块加载器会因 vermagic 不匹配拒绝该预编译 `.ko`；
即使绕过版本串，也不能把为不同配置构建的 VFS 内部结构当成稳定 ABI。

因此 v2.1.1 的适配方式是：

1. 用同一份 UAPI7/SUSFS/AVC/KPM 源码和固定编译身份，只关闭 `CONFIG_NOMOUNT` 编译内核及模块符号表（`Image modules`）。
2. 从上游 `maxsteeel/nomount` 的 `master`（提交 `cd1cc93`）取 `kernel/src`，用该内核的源码、配置、clang r450784e 和 `Module.symvers` 编译外部 `nomount.ko`。
3. `llvm-strip --strip-unneeded -R .BTF` 精简为约 149 KiB，放进 vermeer 模块，由 `ksud insmod` 在开机时载入。

这样内核镜像无需再内置 NoMount，也不会和外部 LKM 争抢 VFS 钩子。以后上游发新版通常只需重编 `.ko`、重新打包模块，
不必重编/重刷内核；只有更换内核或上游依赖新的导出符号/API 时才需重编内核。

## 3. 复现构建

内核基线（详细参数见 `build/build.sh`；必须在输出目录生成 `Module.symvers`）：

```bash
make -C ~/kbuild/ack402 O=~/kbuild/out7-nonm ARCH=arm64 LLVM=1 \
  LOCALVERSION=-android13-8-00017-g6a42d5ffa908-ab15936251 \
  KBUILD_BUILD_USER=build-user KBUILD_BUILD_HOST=build-host \
  KBUILD_BUILD_VERSION=1 KBUILD_BUILD_TIMESTAMP='Fri Jul 24 09:15:28 UTC 2026' \
  -j12 Image modules
```

驱动（仓库通用脚本；本次在 WSL 工作树等价命令）：

```bash
./build/nomount.sh
# 默认固定提交 cd1cc93；也可 NM_REF=v2.4.0 指定标签
# 输出 addon/nomount/lkm/nomount.ko，上游源码缓存到 .work/nomount-src
```

本次实测的定制 LKM：

```text
vermagic: 5.15.197-android13-8-00017-g6a42d5ffa908-ab15936251 SMP preempt mod_unload modversions aarch64
name: nomount    version: 24    depends: （空）
undefined symbols: 90，全部在 out7-nonm/Module.symvers 中找到带 CRC 的导出
文件 SHA256: 见 addon/nomount/dist/SHA256SUMS 与 release 附件
```

模块自身用 `./addon/nomount/build.sh` 离线打包（固定时间戳与权限）：

```bash
./addon/nomount/build.sh
# release/NoMount-v2.4.0-vermeer-lkm1.zip
```

## 4. 安装与开机流程

1. 先刷 v2.1.1 推荐镜像 `boot-vermeer-uapi7-avc-nomount-kpm.img`（已运行验证的内核；活动槽 `boot_b`）。
2. SukiSU Nova 管理器 → 模块 → 安装 `NoMount-v2.4.0-vermeer-lkm1.zip` → 重启。
3. `service.sh` 行为：
   - `bin/nm version` 若已成功，说明内置/已加载驱动在运行，跳过 LKM；
   - 否则 `ksud insmod /data/adb/modules/nomount/lkm/nomount.ko`，失败再回退 `lkm/lkmloader`；
   - 驱动就绪后恢复 WebUI 的 UID 排除项，再用逐条 `nm rule add` 注入所列模块文件；
   - 日志写到 `/data/adb/nomount_service.log`，并镜像到 `/data/local/tmp/nomount_service.log` 方便 ADB 验证。

## 5. 实测证据（2026-12-27，Redmi K70 vermeer，活动槽 `_b`）

```text
$ uname -r
5.15.197-android13-8-00017-g6a42d5ffa908-ab15936251
$ zcat /proc/config.gz | grep NOMOUNT
# CONFIG_NOMOUNT is not set
$ grep '^nomount ' /proc/modules
nomount 106496 0 - Live 0x0000000000000000 (OE)
$ cat /data/local/tmp/nomount_service.log
driver not running; loading bundled LKM /data/adb/modules/nomount/lkm/nomount.ko
Loaded kernel module: /data/adb/modules/nomount/lkm/nomount.ko
ksud insmod rc=0
driver ready: 24
ok   /system/bin/gmsc
ok   /product/etc/sysconfig/google.xml
ok   /vendor/etc/perf/perfconfigstore.xml
ok   /vendor/etc/powercontable.xml
ok   /vendor/etc/power_app_cfg.xml
ok   /vendor/etc/powerscntbl.xml
ok   /system/bin/adb
ok   /system/bin/fastboot
ok   /system/bin/imgbox
ok   /system/etc/security/cacerts/29ec27a1.0
done, rules: 10
```

- `grep -ic nomount /proc/self/mountinfo` = `0`，仍是无挂载注入。
- 内核 `# CONFIG_NOMOUNT is not set`，驱动由外部 `nomount.ko` 提供；说明不存在内置旧驱动与 LKM 冲突。
- 刷机只写 `boot_b`；原 v2.1.0 KPM 镜像仍可作完整回滚。

## 6. 使用与排障

- **WebUI**：SukiSU 模块页进入 NoMount 卡片；依赖驱动在线，因此如果日志显示 LKM 未加载，先修驱动再看 WebUI。
- **命令行**：模块安装后 `nm` 被链接到 `/data/adb/nm-engine/nm`、`/data/adb/ksu/bin/nm`；普通 shell 无 root 时可能无法穿越 `/data/adb`，使用 root shell 或管理器。
- **UID 隔离**：`nm uid add <uid>` 让指定 UID 看到原厂文件系统；WebUI 的设置保存在 `/data/adb/nomount/`，`service.sh` 开机重放。
- **为什么仍是非 metamodule**：旧实测里上游 metamodule 的 `nm module load --all` 在 `post-fs-data` 会死锁卡开机（SukiSU-Nova + SUSFS + HyperOS）。本版继续用 `service` 阶段 `ksud insmod` + 逐条 `nm rule add`，不接管其他模块挂载。
- **不要 `chmod /proc/config.gz`**：Android 16+ 的 system_server 读内核配置失败会原生 `CHECK` abort，导致卡开机；早期脚本已删除该行为。
- **LKM 加载失败**：看 `/data/local/tmp/nomount_service.log`（ksud insmod 的输出会先在 `/data/adb/nomount_service.log`，脚本结束镜像）。确认内核是 v2.1.1 的无内置版（`uname -r` 的 vermagic 与模块匹配），并确认 `/data/adb/modules/nomount/lkm/nomount.ko` 未被替换成官方通用版。
- **后续升级驱动**：对当前相同 `out7-nonm` 重编 `.ko` 并替换模块即可，不必重刷 boot；若内核重编过，需用同样的编译配置/密钥重新生成匹配模块。
- **回滚**：刷回 v2.1.0 的 `boot-vermeer-uapi7-avc-kpm.img` 即恢复旧内置驱动；新模块兼容已就绪的旧内置驱动（不会重复 insmod），也可同时重装旧 `NoMount-vermeer-2.3.1.zip`。
