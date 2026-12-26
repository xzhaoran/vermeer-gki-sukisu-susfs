# KPM（Kernel Patch Module）说明

## KPM 不是编译开关

内核里 `CONFIG_KPM=y` 只是让 SukiSU 的后端愿意受理 KPM 请求；真正提供 KPM 能力的是
**KernelPatch** —— 一份以二进制形式注入内核镜像的代码（`kpimg`）。

内核侧的判断逻辑（`kernel/extension/kpm/kpm.c`）：

```c
fn = find_kernel_symbol_exact("__arm64_sys_truncate");
...
if (fn(&regs) != SUKISU_KPM_ABI_VERSION) return -EOPNOTSUPP;   /* 没有 KP 就是"不支持" */
```

所以：**只开 `CONFIG_KPM` 编出来的内核，管理器仍然显示「内核不支持 KPM」，必须再注入 kpimg。**

## 注入原理

管理器 APK 自带两样东西：

| 文件 | APK 内路径 | 作用 |
|---|---|---|
| `libkptools.so` | `lib/arm64-v8a/` | KernelPatch 的镜像补丁工具（aarch64 可执行） |
| `kpimg` | `assets/kpm/kpimg` | 要注入的内核补丁负载 |

命令行（等价于管理器「KPM 补丁」按钮做的事）：

```sh
kptools -p -s <superkey> -i boot.img -k kpimg -o boot-kpm.img
```

- `-p` 打补丁（`-u` 撤销，`-r` 改 superkey）；
- `-s` 设置 superkey，KernelPatch 的超级调用凭据，默认 `123`；
- 输入是 Android boot 镜像（`ANDROID!` 魔数）时，kptools 会自动解包内核、打补丁、再打包。
- 补丁会给内核追加约 290 KB 的 KP 载荷，并把 `kernel_size` 更新到新的页对齐边界。

## 工具链和载荷不是跨版本通用的（v2.1.1 实测）

**`kptools` 和 `kpimg` 都有版本差异，换一个管理器 APK 或 kptools 构建，产物就可能不同。**
v2.1.1 发布镜像实际用的是下面这一组，而不是当前 v3.0.1 管理器 APK 里的新工具：

| 角色 | 来源 | 大小（字节） | SHA256 |
|---|---|---:|---|
| 注入用 `kptools` | WSL `~/kbuild/kp_patch/tools/kptools`，Linux x86-64 static，`version: e00` | 1,715,576 | `9db858d4ea3a3f687e686c276a01aaa35856024b0695ed8ab84057a6f3228cdd` |
| 注入用 `kpimg` | 原始 `kpimg`（v2.0.0/v2.1.0/v2.1.1 同一载荷，非 veneer 变体） | 294,384 | `ab020f31ca1c058603917e46d8a6691fbce0dd5cdc135a9cd8dc780e89472716` |

实际命令与校验：

```sh
# WSL；输入为 v2.1.1 的 plain boot（无 KPM）
~/kbuild/kp_patch/tools/kptools -p -s 123 \
  -i /mnt/d/nh/out/boot-vermeer-uapi7-avc-nomount.img \
  -k /mnt/d/nh/work/kpm/kpimg \
  -o /mnt/d/nh/out/boot-vermeer-uapi7-avc-nomount-kpm.img
```

- 日志：`~/kbuild/logs/nm240-kpm-inject.log`；开头 `detected Android boot image`，结尾 `Repack completed`。
- 产物：`boot-vermeer-uapi7-avc-nomount-kpm.img`，100,671,488 字节，
  SHA256 `4763bf57c3119be33971f75f7c693fe155106073e3f05c13451dc6536e6d1854`。
- 同一套 x86-64 `kptools e00` + 原始 `kpimg` 在 v2.1.0 也重放过旧 plain 模板，结果与当时在用的 KPM 镜像逐字节一致（见 `docs/RELEASE_NOTES.md`）。

对照：当前 SukiSU-Nova v3.0.1 管理器 APK（本机留存 `SukiSU_Nova_v3.0.1_35204-arm64-v8a-release.apk`，SHA256 `85a42c5e…f9415`）里是**另一套更新的资产**：

| APK 内文件 | 大小（字节） | SHA256 | 与发布镜像的关系 |
|---|---:|---|---|
| `lib/arm64-v8a/libkptools.so` | 620,616 | `9d9731a90b85b496b1d1211df72251c3c80602283510c4d4d8d54e24a7c072ed` | ARM64、非发布注入所用 x86-64 e00 |
| `assets/kpm/kpimg` | 378,096 | `4faebcc9292df29c0795fef0f6ddf77baa95e13273a902b6633b90fc5a360f7e` | **不是**发布用的 294,384 B 原始载荷 |

当时留存的旧管理器 `nova.apk`（12,016,450 字节，SHA256 `1202adb8…1ac85`）中则是 ARM64 `kptools`
248,616 字节（`f5264c91…e7e162`）+ 同一份原始 `kpimg` 294,384 字节（`ab020f31…472716`）。
也就是说，从旧 APK 能取回同一 `kpimg`，但发布镜像是用宿主 x86-64 `kptools e00` 打出来的；
本仓库不内置这两个 KPM 二进制，发布镜像本身已提供并附 SHA256。

## 仓库里的两个辅助脚本

### `tools/extract_kpm.py`：只提取并报告指纹

```sh
python3 tools/extract_kpm.py <SukiSU-Nova.apk> <output-dir>
```

- 输出 `<output-dir>/kptools`（APK 里的 ARM64 `libkptools.so` 改名）和 `<output-dir>/kpimg`；
- 打印两者的大小、SHA256；`kpimg` 若等于发布载荷 `ab020f31…472716` 会明确提示，否则提示 `DIFFERS`；
- 它不会把新版 APK 的资产变成 v2.1.1 发布工具链，也不做跨版本兼容性承诺。

### `build/inject-kpm.sh`：经 adb 在手机上注入的便利脚本（非逐字节复现路径）

```sh
# 使用能取出原始 kpimg（ab020f31…）的旧管理器 APK；默认 superkey=123
./build/inject-kpm.sh release/boot-vermeer-uapi7-avc-nomount.img /path/to/older-manager.apk

# 只重跑、不再传 APK：复用 KPM_TOOLS（默认 .work/kpm-tools）里已提取的文件
./build/inject-kpm.sh release/boot-vermeer-uapi7-avc-nomount.img

# 明确要试验新版 APK 里的不同 kpimg 时才显式放开（结果不属于 v2.1.1 已验证镜像）
KPM_ALLOW_UNTESTED=1 ./build/inject-kpm.sh release/boot-vermeer-uapi7-avc-nomount.img /path/to/SukiSU_Nova_v3.0.1.apk
```

- 每次传入 APK 都会重新提取到 `$KPM_TOOLS`（默认 `$WORK/kpm-tools`）并打印/校验哈希；
- 默认只允许发布同款 `kpimg`（SHA256 `ab020f31…472716`），新版 v3.0.1 的 `kpimg` 会被拒绝，除非显式设置 `KPM_ALLOW_UNTESTED=1`；
- 即使 `kpimg` 相同，adb 路径用的是 APK 自带 ARM64 `kptools`，和发布注入所用的 x86-64 `kptools e00` 版本不同，**不保证得到与发布镜像逐字节相同的 SHA256**；
- `SUPERKEY=你的密钥` 可改 superkey。它最终还是在手机上调用 kptools，并把 `*-kpm.img` 拉回 `BOOT` 同目录。
- 要得到与 Release 完全一致的结果，请直接使用并校验发布的 `boot-vermeer-uapi7-avc-nomount-kpm.img`。

## 为什么每次重编内核都要重打

kpimg 是**写在 boot 镜像的内核代码里**的，不是独立分区。换了内核镜像（重新编译、
或者换成没打补丁的版本），kpimg 就没了，KPM 也随之失效。

## 换 superkey

已注入的镜像可以只改 key（具体行为以所用 kptools 版本为准）：

```sh
kptools -r -s <新key> -i boot-kpm.img -o boot-kpm-new.img
```

## 不需要 KPM 的情况

日常 root、SUSFS 隐藏、模块挂载都不依赖 KPM，只有用到 `.kpm` 模块时才需要。
