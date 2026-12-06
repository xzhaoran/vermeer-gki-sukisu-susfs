# NoMount 集成与使用（vermeer / GKI 5.15.194）

NoMount 是一个**纯 VFS 层**的路径重定向框架：它按需劫持目标目录所在 superblock 的
`s_op`、目录的 `i_op`/`f_op`、dentry 的 `d_op`，把虚拟文件/白洞/opaque 目录做进 RAM。

因此：

- **不产生任何挂载**，`/proc/self/mountinfo` 干净；
- 只读的 `erofs`（`/system`、`/vendor`、`/odm`）也可以「写入」；
- 用户态通过 **Linux keyring（`add_key`）** 下发规则，不需要 `/dev` 节点或 ioctl。

上游：<https://github.com/maxsteeel/nomount>（本项目验证版本 v2.3.1 / 驱动版本号 23）。

---

## 1. 内核侧集成（已经内置，编译时可复现）

```bash
./build/nomount.sh      # 把 upstream kernel/src 拷进 fs/nomount 并开 CONFIG_NOMOUNT
```

手工等价于三处改动：

1. `fs/nomount/` ← `nomount/kernel/src/*`；
2. `fs/Makefile` 追加 `obj-$(CONFIG_NOMOUNT) += nomount/`；
3. `fs/Kconfig` 在末尾 `endmenu` 前加 `source "fs/nomount/Kconfig"`，并 `CONFIG_NOMOUNT=y`。

NoMount 不需要改 `fs/namei.c` / `d_path.c` / `readdir.c` 等核心文件，所以**与 SUSFS 的 inline hook 零冲突**。

验证：

```sh
zcat /proc/config.gz | grep NOMOUNT      # CONFIG_NOMOUNT=y
dmesg | grep -i nomount                  # Key type nomount registered / NoMount: Loaded successfully
```

---

## 2. 用户态 `nm` 工具

从 NoMount 发布包里取 `bin/nm-arm64`（v2.3.1 为 23 版），放到设备上：

```sh
mkdir -p /data/adb/nm-engine
cp nm-arm64 /data/adb/nm-engine/nm
chmod 755 /data/adb/nm-engine/nm
/data/adb/nm-engine/nm version        # 输出 23
```

常用命令：

```sh
nm rule add <虚拟路径> <真实路径>       # 注入/替换单个文件或目录
nm rule add --whiteout <虚拟路径>       # 白洞：隐藏
nm rule add --opaque <虚拟目录> <真实目录>
nm rule list | nm rule del <虚拟路径> | nm rule clear
nm uid add <uid> | nm uid list | nm uid block_isolated on|off
```

---

## 3. 开机自动注入（本项目的做法）

**不要用 NoMount 官方 metamodule**（见第 5 节）。本项目用 `service.d` 脚本 + 显式 `nm rule add`：

```bash
adb push build/nomount-service.sh /data/local/tmp/
adb shell su -c 'cp /data/local/tmp/nomount-service.sh /data/adb/service.d/zz_nomount_service.sh'
adb shell su -c 'chmod 755 /data/adb/service.d/zz_nomount_service.sh'
```

脚本做的事：

1. 逐条 `nm rule add`，把带 `system/`（或 `vendor/`）目录的模块文件注入到对应系统路径；
2. 读 `/data/adb/nomount/.exclusion_list.json` 与 `.block_isolated_uids`，恢复 WebUI 里设置的 UID 隔离。

> ⚠️ **不要 `chmod /proc/config.gz`**（v1.1.0 早期版本做过，已移除）。
> Android 16 的 `system_server` 会通过 `android.os.Debug` 读内核配置，读失败是**原生 CHECK 直接 abort**：
>
> ```
> F android.os.Debug: android_os_Debug.cpp:817] Check failed: result == OK
>   Kernel configs could not be fetched. b/151092221
> ```
>
> 表现就是 `system_server` 反复重启、卡在开机 logo（`dmesg` 里没有 hung task，因为这是 Java
> 进程自杀而不是内核卡死）。要隐藏 `CONFIG_NOMOUNT` 之类指纹，应该在**内核侧**（SUSFS 的
> kconfig 隐藏 / 自编译时去掉可见项）处理，不要动 `/proc/config.gz` 的权限。

日志：`/data/adb/nomount_service.log`。

### 为什么不用 `nm module load` 在开机阶段批量加载

实测：`nm module load` 在 **`post-fs-data` 阶段会死锁**，表现为开机卡在 logo、adbd 完全不起来，
和 NoMount 官方 metamodule 卡开机是同一个根因。而在开机完成后（`service` 阶段或手动）执行同样的命令完全正常。

因此本项目：**只在 `service.d` 里逐条 `nm rule add`**（和 VibratSet 的做法一致，已长期验证），
需要新模块时手工加规则或用 WebUI 在运行时 `module load`。

---

## 4. UID 隔离：让检测类 App 看到原厂文件系统

NoMount 的 `nm uid add <uid>` 会把该 UID 加入例外名单：**这个 UID 的所有路径解析都跳过重定向**，
看到的是原厂文件系统。适合银行/检测/反作弊类 App。

```sh
nm uid add 10291          # 例：检测 App 的 UID
nm uid block_isolated on  # 同时封堵 90000-99999 的 isolated 进程
```

持久化：把它们写进 `/data/adb/nomount/.exclusion_list.json`（`[{"uid":"10291"}]`）和
`.block_isolated_uids`，`zz_nomount_service.sh` 开机会重放。

验证某 UID 视角（需要 root）：

```sh
su 10291 -c 'ls /system/bin/imgbox'      # 应显示 No such file
su 10291 -c 'cat /system/etc/hosts'      # 应是原厂内容
```

---

## 5. 重要警告：不要安装官方 metamodule

NoMount 官方发布包里的模块是 `metamodule=true`，会在 `post-fs-data` 接管**全部**模块的挂载。
在本机（SukiSU-Nova builtin + SUSFS + HyperOS A16）实测：

- 安装后重启卡在开机 logo，adb 完全不起来；
- `dmesg` / `logcat` 里没有任何 `ksud::metamodule` 或 `nomount:` 日志落地（死锁发生在更早阶段）；
- 只能进 KernelSU 安全模式（开机连按音量键 3 次）救回，且安全模式会给所有模块留下 `disable` 标记。

结论：**内核内置 + service.d 显式规则**是这台机器上唯一稳定的用法。

---

## 6. 排障清单

```sh
/data/adb/nm-engine/nm version              # 23
/data/adb/nm-engine/nm rule list | wc -l    # 规则总数
grep -c '/odm/firmware' /proc/self/mountinfo  # 应为 0（说明没有挂载泄漏）
dmesg | grep -i 'NoMount'                   # 劫持记录
tail -20 /data/adb/nomount_service.log      # 开机注入日志
```

- 规则在重启后丢失：检查 `service.d` 脚本是否可执行、日志里是否 `ok`；
- 某个模块不生效：确认它的规则目标路径与真实路径一致（`nm rule list` 对照），模块更新后路径可能变化；
- 文件存在但内容不对：`md5sum` 对比虚拟路径与模块内文件；
- 注入文件在检测软件里显示异常：多半是 mtime/属主与系统原生文件不同，用 UID 隔离解决。
