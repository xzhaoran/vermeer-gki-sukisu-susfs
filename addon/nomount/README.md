# NoMount（vermeer LKM 适配版）

本目录是给 **Redmi K70（vermeer）v2.1.1+ 无内置 NoMount 的定制内核** 使用的配套模块源码。
它仍然**不是**上游的 `metamodule`：不接管 KernelSU 的其他模块挂载，只在开机 `service` 阶段加载随包的 `nomount.ko` 并下发明确列出的注入规则。

## 为什么改成 LKM

- v2.1.0 及以前把 NoMount 直接编进内核；旧方案下每次上游更新都要重新移植、重编并重刷整个内核。
- 官方 release 的通用 `lkm/nomount-android13-5.15.ko` 是按 GKI `5.15.202-android13-5.15.202_r00-dirty` 编译的，本机自定义内核是 `5.15.197-android13-8-00017-g6a42d5ffa908-ab15936251`，vermagic/符号 CRC 不匹配，不能直接加载。
- v2.1.1 内核默认 **不再内置 NoMount**（`# CONFIG_NOMOUNT is not set`）。本模块携带用当前内核源码、配置、编译器和 `Module.symvers` 编译的匹配 LKM；驱动与 `nm`/WebUI 一起升级。
- 驱动源码为上游 `master` 提交 `cd1cc93`（v2.4.0 标签后包含 overlayfs/zram、tmpfs、旧内核兼容等 5 个修复），接口协议 v24。

## 与旧内置版模块的区别

| | 旧 `NoMount-vermeer-2.3.1.zip` | 本版 `NoMount-v2.4.0-vermeer-lkm1.zip` |
|---|---|---|
| 驱动 | 依赖内核内置旧驱动 | 随包携带本次编译的 `lkm/nomount.ko`，开机 `ksud insmod` |
| `nm` / WebUI | v2.3.1 | 上游 v2.4.0 二进制与 WebUI |
| `metamodule=true` | 无 | **仍然无** |
| 开机加载 | 无驱动加载 | `service.sh`：`version` 失败才加载 LKM，再逐条 `nm rule add` |
| 兼容旧内核 | 仅内置驱动 | 若检测到已有驱动（包括旧内置）则跳过 LKM，不重复加载 |

## 目录内容

```text
module.prop      id=nomount，version=v2.4.0+master.cd1cc93-vermeer1，无 metamodule / updateJson
customize.sh     安装时选 nm-arm64、建 /data/adb/ksu/bin/nm 等符号链接
service.sh       开机：加载匹配 LKM → 恢复 UID 隔离 → 逐条 rule add → 写日志
uninstall.sh     清理 /data/adb/nomount、/data/adb/nm-engine 与符号链接
bin/nm-arm64     上游 v2.4.0 nm 命令行
lkm/nomount.ko   针对本仓库 v2.1.1 内核编译并 strip 的驱动（GPL-2.0）
lkm/lkmloader    上游 arm64 加载器；ksud insmod 不可用时回退
webroot/         上游 v2.4.0 WebUI（中文等语言）
build.sh         离线复现打包（需要 python3 与 sha256sum）
dist/            可直接安装的 zip 与 SHA256SUMS
```

## 安装与验证

1. 先刷本仓库 v2.1.1 的 `boot-vermeer-uapi7-avc-nomount-kpm.img`（或至少无内置 NoMount 的对应内核）；旧的 v2.1.0 内核保留内置驱动，不要用来验证本版外部 LKM。
2. SukiSU 管理器安装 `dist/NoMount-v2.4.0-vermeer-lkm1.zip`，重启。
3. 验收：

```sh
zcat /proc/config.gz | grep NOMOUNT      # # CONFIG_NOMOUNT is not set
grep '^nomount ' /proc/modules            # nomount ... Live
cat /data/local/tmp/nomount_service.log   # ksud insmod rc=0 / driver ready: 24 / done, rules: N
grep -ic nomount /proc/self/mountinfo     # 0
```

主日志在 `/data/adb/nomount_service.log`（root），本版同时镜像一份到 `/data/local/tmp/nomount_service.log` 方便验证。

## 重新打包 / 上游更新

```bash
./addon/nomount/build.sh
# 产物：release/NoMount-v2.4.0-vermeer-lkm1.zip
```

`build.sh` 只打包本目录已有文件，不联网。上游更新流程：替换上游的 `bin/nm-arm64` 与 `webroot/`；用新版 `kernel/src` 对着现有无 NoMount 内核的 `OUT`（含 `Module.symvers`）重编 `nomount.ko`：

```bash
make -C <kernel-src> O=<out-no-nomount> ARCH=arm64 LLVM=1 \
  LOCALVERSION=-android13-8-00017-g6a42d5ffa908-ab15936251 \
  M=<upstream>/kernel/src CONFIG_NOMOUNT=m modules
llvm-strip --strip-unneeded -R .BTF <upstream>/kernel/src/nomount.ko -o addon/nomount/lkm/nomount.ko
```

更新 `module.prop` 版本号后运行 `build.sh` 并安装新模块；通常**不需要重编/重刷内核**。只有更换内核构建或上游依赖新导出符号时才需重编内核。

## 注意

- 不要在本内核安装上游官方 `metamodule=true` 的 zip，也不要再安装旧 `NoMount-vermeer-2.3.1.zip`；本包 id 同为 `nomount`，会更新/替换旧模块。
- 仍是 `service` 阶段逐条注入、不用 `nm module load --all` 接管挂载；旧版在 `post-fs-data` 的卡开机问题不重新引入。
- 不要 `chmod /proc/config.gz`；本版已移除旧脚本中的危险行为。
- 内置内核的 GPL 义务与上游 GPL-3.0 许可见本目录 `LICENSE` 与仓库根 `LICENSE`。
