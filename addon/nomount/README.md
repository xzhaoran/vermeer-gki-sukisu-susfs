# NoMount（vermeer builtin 适配版）

本目录是**给已经内置 NoMount 的内核用的「工具模块」源码**，不是上游的 metamodule。

## 和上游官方模块的区别

| | 上游官方模块 | 本适配版 |
|---|---|---|
| `metamodule=true` | 有 | **没有**（不会在 `post-fs-data` 接管全部模块挂载） |
| `metamount.sh` / `post-fs-data.sh` | 有 | 已移除 |
| 自带 LKM (`lkm/nomount-*.ko`) | 有 | 已移除（内核已内置 `CONFIG_NOMOUNT=y`） |
| `updateJson` | 指向上游 | **已移除**（避免管理器把官方 metamodule 当更新装回来） |
| 开机注入 | metamodule 批量 `nm module load` | `service.sh` 在 **service 阶段**逐条 `nm rule add` |

> 上游 metamodule 在 SukiSU-Nova + SUSFS + HyperOS A16 上实测会在 `post-fs-data`
> 死锁导致卡开机（adbd 都起不来），所以本适配版把它拆掉了。

## 目录内容

```
module.prop     模块信息（无 metamodule / 无 updateJson）
customize.sh    安装时：选对 arch 的 nm 二进制、建 symlink、设权限
service.sh      开机（service 阶段）：下发注入规则 + 恢复 UID 隔离
uninstall.sh    卸载时清理 /data/adb/nomount 与 symlink
build.sh        PC 侧：从上游下载 nm + webroot，打包成可安装 zip
```

## 构建

```bash
./addon/nomount/build.sh
# 产物：release/NoMount-vermeer-<upstream-ver>.zip
```

`build.sh` 会：

1. 查上游最新 release，下载 zip；
2. 只取 `bin/nm-arm64` 和 `webroot/`，其余（metamount/post-fs-data/lkm）丢弃；
3. 复制本目录的 `module.prop` / `customize.sh` / `service.sh` / `uninstall.sh`；
4. 打成 `release/NoMount-vermeer-*.zip`，可直接在 KernelSU 管理器里安装。

## 安装

1. 先确认内核有 NoMount：`zcat /proc/config.gz | grep NOMOUNT` → `CONFIG_NOMOUNT=y`；
2. 用 KernelSU 管理器安装 `NoMount-vermeer-*.zip`，或 `ksud module install <zip>`；
3. 重启；
4. 验收：

```sh
/data/adb/modules/nomount/bin/nm version          # 23
/data/adb/nm-engine/nm rule list | wc -l          # 规则条数
tail -20 /data/adb/nomount_service.log            # 开机注入日志
grep -c '/odm/firmware' /proc/self/mountinfo      # 应为 0
```

## 注意

- 本模块只适用于**已经内置 NoMount 的内核**（如本仓库编出的 #13+）。原厂内核装了也没有用。
- 规则清单在 `service.sh` 里写死，模块更新后路径变了要同步改；也可用 WebUI 在运行时 `nm module load`。
- **不要**把本模块和上游官方模块同时安装（同 id 会互相覆盖）。

## 踩过的坑（都已修，打包时注意）

1. **`customize.sh` 里不能 `set -u`**
   KSU 会把 `customize.sh` source 进自己的安装器，`set -u` 会残留到安装器后续代码，
   报 `line 296: 5: parameter not set` → 安装失败。脚本里也不要改其它 shell 选项。
2. **symlink 要指向最终路径**
   安装时模块还在 `modules_update/<id>`，重启后才挪到 `modules/<id>`；
   `ln -sf "$MODPATH/bin/nm"` 会留下断链，必须写 `/data/adb/modules/nomount/bin/nm`。
3. **不要 `chmod /proc/config.gz`**（早期版本做过，已删）
   Android 16 的 system_server 读内核配置失败会触发原生 `CHECK` abort：
   `android_os_Debug.cpp:817 Check failed: result == OK Kernel configs could not be fetched`，
   表现为卡开机 logo、system_server 反复重启。要做指纹隐藏请在内核侧处理。
4. **shell 脚本必须 LF**
   Windows 上 `git checkout` 出来是 CRLF，打 zip 前要转 LF，否则安装时报
   `: not found` / `set: illegal option -`。
