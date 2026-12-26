# v1.1.0 内核配置项与取舍

本文件记录 #12 / #13 相对 v1.0.0 新增的配置项、为什么加，以及踩过的坑。

> **版本说明（v2.1.1）**：第 5 节的 `CONFIG_NOMOUNT=y` 是 v1.1.0–v2.1.0 的内置方案；v2.1.1 起内核不再内置 NoMount，当前集成方式见 [`NOMOUNT.md`](NOMOUNT.md)。

## 1. 网络

| 配置 | 值 | 说明 |
|---|---|---|
| `CONFIG_TCP_CONG_ADVANCED` | y | **前提**：不开它，BBR 选项不会出现，`olddefconfig` 会把 `TCP_CONG_BBR` 清掉 |
| `CONFIG_TCP_CONG_BBR` | y | BBRv1（5.15 树内只有 v1；BBRv3 需要移植补丁） |
| `CONFIG_DEFAULT_BBR` | y | 默认拥塞控制改成 bbr（`CONFIG_DEFAULT_TCP_CONG` 是派生字符串，改它没用） |
| `CONFIG_NET_SCH_CAKE` | y | 抗 bufferbloat，热点/共享网络时有用 |
| `CONFIG_IP_SET` | y | 去广告/防火墙类模块依赖（`IP_SET_MAX=256`） |

验证：

```sh
cat /proc/sys/net/ipv4/tcp_congestion_control          # bbr
cat /proc/sys/net/ipv4/tcp_available_congestion_control # reno bbr cubic
tc qdisc add dev lo root cake && tc qdisc del dev lo root
```

> 5.15 没有 `/proc/net/ip_set`，别拿它判断 IPSet 是否生效；看 `ip_set` 符号或直接给防火墙模块用。

## 2. 内存 / 观测

| 配置 | 值 | 说明 |
|---|---|---|
| `CONFIG_DAMON` | y | 之前就有，但只有 core |
| `CONFIG_DAMON_VADDR` | y | 虚拟地址空间监控，缺它 DAMON 基本不可用 |
| `CONFIG_DAMON_DBGFS` | y | debugfs 接口（`/sys/kernel/debug/damon`） |

MGLRU（`CONFIG_LRU_GEN`）、PSI、zram(zstd) 在 v1.0.0 就有，无需改动。

## 3. 文件系统

| 配置 | 值 | 说明 |
|---|---|---|
| `CONFIG_CIFS` | y | SMB/CIFS 客户端（内置，无需额外 .ko） |
| `CONFIG_CIFS_XATTR` / `CONFIG_CIFS_POSIX` | y | 扩展属性 / POSIX 语义 |
| `CONFIG_NLS_UTF8` / `CONFIG_NLS_CODEPAGE_437` | y | 中文/默认代码页 |

`/proc/filesystems` 里应出现 `nodev cifs`，`/proc/fs/cifs/` 有 `Stats`、`SecurityFlags` 等。

## 4. Baseband Guard（LSM）

| 配置 | 值 | 说明 |
|---|---|---|
| `CONFIG_BBG` | y | `security/baseband-guard/` 编进内核 |
| `CONFIG_BBG_BLOCK_BOOT` | n | 保持 n，否则系统内刷 boot 会被自己拦 |
| `CONFIG_BBG_BLOCK_RECOVERY` | n | 同上 |

**关键**：`CONFIG_LSM` 必须包含 `baseband_guard`，本项目放在 `selinux` 之后：

```
CONFIG_LSM="landlock,lockdown,yama,loadpin,safesetid,integrity,selinux,baseband_guard,smack,tomoyo,apparmor,bpf"
```

BBG 的 Makefile 在 `CONFIG_BBG=y` 但 `CONFIG_LSM` 里没有它时会直接 `$(error)` 中断编译。

行为：**默认拒绝**——非信任进程（su 派生的进程会被标 untrusted）对**任何**块设备的写入/危险 ioctl
返回 `EPERM`，dmesg 打印 `baseband_guard: deny ...`。fastboot 刷机不经过这段代码，不受影响。

想放行某个分区：编辑 `security/baseband-guard/baseband_guard.h` 的 `allowlist_names[]` 后重编。

## 5. NoMount（详见 docs/NOMOUNT.md）

| 配置 | 值 |
|---|---|
| `CONFIG_NOMOUNT` | v1.1.0–v2.1.0：y；**v2.1.1 起：不启用**（改为外置匹配 LKM） |
| `CONFIG_KEYS` | y（NoMount 通过 keyring 通信，内核 key 管理仍启用） |

## 6. 不要加的

- `CONFIG_ZSWAP`：和 zram 抢活，本机 zram 已 8 GiB；
- `CONFIG_CRYPTO_LZ4HC`：收益很小，zram 的 vendor 模块也未必带这个后端；
- 任何会改动 `task_struct` / `tcp_sock` 等结构体、或新增 `EXPORT_SYMBOL` 的改动：
  会让 406 个原厂 `vendor_dlkm` 模块的 CRC 失效；
- 调度器相关补丁（EAS / uclamp / PELT / sched_ext）：高通已调过，且会破坏 ABI。