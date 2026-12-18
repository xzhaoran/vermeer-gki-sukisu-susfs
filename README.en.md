# vermeer-gki-sukisu-susfs

[中文说明](README.md) | English

> ## ⚠️ NoMount: do NOT use the upstream module — use the adapted build in this repo
>
> - ❌ Do **not** install the upstream [maxsteeel/nomount](https://github.com/maxsteeel/nomount) metamodule.
>   On this kernel (SukiSU-Nova + SUSFS + HyperOS A16/A17) it deadlocks in `post-fs-data`:
>   **boot hangs at the logo, adb never comes up**.
> - ❌ Do **not** use any earlier packaged NoMount build (`v2.3.1-vermeer1`, the old `r2` zip).
>   They contain `chmod /proc/config.gz`, which makes Android 16's system_server abort with a native
>   `CHECK` when it cannot read the kernel config — **system_server crash loop, boot logo hang**.
> - ✅ Use only [`addon/nomount/dist/NoMount-vermeer-2.3.1.zip`](addon/nomount/dist/NoMount-vermeer-2.3.1.zip)
>   (SHA256 `d40d59f158e21ea78d15a53ef479e11a408083fe111a3fbc6f5c37c65d6e62de`). It drops the
>   metamodule, drops the `chmod`, fixes the installer, and bounds injection time.
> - Install: flash the zip in KernelSU, then reboot. The kernel must have `CONFIG_NOMOUNT=y`
>   (the v2.0.0 kernel does).
> - Recovery: press the volume key **3 times** while booting to enter KernelSU safe mode.
>
> Details: [`docs/NOMOUNT.md`](docs/NOMOUNT.md) · [`addon/nomount/README.md`](addon/nomount/README.md)

Self-built **GKI 5.15.197** kernel for the **Redmi K70** (`vermeer` / SM8550) with
**SukiSU-Nova (built-in root) + SUSFS + NoMount + Baseband Guard + KPM (KernelPatch)**.
Only the kernel is replaced — the stock `vendor_dlkm` modules keep working.

> Based on Google's AOSP ACK `kernel/common`, branch `android13-5.15`, commit
> `6a42d5ffa908` — the very same commit the official Redmi K70 `OS4.0.2.0.XNKCNXM`
> `boot.img` was built from.
> The release string is kept identical to the vendor kernel:
> `5.15.197-android13-8-00017-g6a42d5ffa908-ab15936251`

> Current release **v2.0.0**: for HyperOS 4 / Android 17 (`OS4.0.2.0.XNKCNXM`, kernel 5.15.197).
> The build identity is pinned to the stock values (`build-user@build-host`, `#1`,
> `Fri Jul 24 09:15:28 UTC 2026`), so `uname -v`, `/proc/version` and
> `/proc/sys/kernel/version` match the official `boot.img` byte for byte.
> ⚠️ **v2.x (HyperOS 4 / 5.15.197) and v1.x (HyperOS 3 / 5.15.194) are not interchangeable —
> do not mix them.**

---

## Features

| Item | Detail |
|---|---|
| Kernel | `5.15.197-android13-8-00017-g6a42d5ffa908-ab15936251`, vermagic identical to stock |
| SukiSU-Nova | `builtin` branch, `CONFIG_KSU=y`, manager reports **GKI mode** |
| SUSFS v2.4.0 | `SUS_PATH` / `SUS_MOUNT` / `SUS_KSTAT` / `SUS_MAP` / `OPEN_REDIRECT` / `SPOOF_UNAME` / `SPOOF_CMDLINE_OR_BOOTCONFIG` / `HIDE_KSU_SUSFS_SYMBOLS` / `PRIORITY_UID_FILTER` / `ENABLE_LOG` all enabled |
| SUSFS Ptrace Leak Fix | upstream `gki_ptrace.patch`: stops `PTRACE_GETEVENTMSG` from leaking stale (zygote) PIDs |
| NoMount v2.3.1 (built-in) | pure VFS path redirection: module files are injected **without any mount**, `/proc/mounts` stays clean, read-only `erofs` partitions can be "written" |
| Baseband Guard (BBG) | lightweight LSM, deny-by-default for block-device writes / destructive ioctls from untrusted processes |
| Networking | **BBR** (default congestion control) / **CAKE** / **IPSet** / WireGuard / TUN / fq_codel |
| Memory & tracing | **DAMON** (`VADDR` + `DBGFS`) / MGLRU / PSI / zram(zstd) |
| Filesystems | **CIFS/SMB client** (built-in) / F2FS compression / EROFS / overlayfs / fs-verity |
| KPM | `CONFIG_KPM=y` plus a `kpimg` injection (`kptools -p -s 123`) |
| AVC log spoofing | enabled by default, freely toggleable in the manager |
| Vendor modules | kernel-only replacement: all stock `vendor_dlkm` modules load unchanged (409 on 4.0.2.0) |

Toolchain: official **Android clang 14.0.7 (`r450784e`)**, same as the vendor build.
Config: stock `gki_defconfig` plus `CONFIG_LTO_CLANG_THIN` (the vendor uses FullLTO;
the KMI/ABI is unaffected).

---

## Quick start

### Flash a prebuilt image (recommended)

```bat
:: only needed once, when coming from the stock ROM
fastboot --disable-verity --disable-verification flash vbmeta vbmeta.img

:: flash the kernel to slot b (check `fastboot getvar current-slot` first)
fastboot flash boot_b boot-vermeer-402-kpm.img
fastboot --set-active=b
fastboot reboot
```

> Always flash the `*-kpm.img` variant. KPM lives inside the boot image as a binary
> patch; flashing a plain kernel image makes the manager report "KPM not supported" again.

### Build from source

Requires Linux or WSL2 (Ubuntu 22.04+ is fine), ~30 GB free disk, ~12 GB RAM, network access.

```bash
git clone https://github.com/xzhaoran/vermeer-gki-sukisu-susfs.git
cd vermeer-gki-sukisu-susfs

./build/build.sh                                  # fetch sources + toolchain, patch, build Image
./build/package.sh /path/to/stock/boot.img        # repack boot.img + AnyKernel3 zip
./build/inject-kpm.sh release/boot-vermeer-sukisu-susfs.img /path/to/SukiSU-Nova.apk
```

Optional add-ons (run them before build.sh's config step, or re-run config afterwards):

```bash
./build/nomount.sh    # NoMount built-in: fs/nomount + CONFIG_NOMOUNT=y
./build/bbg.sh        # Baseband Guard: security/baseband-guard + CONFIG_LSM order
```

Artifacts land in `.work/` and `release/`.

### Release artifacts (v2.0.0, kernel 5.15.197)

| File | Description | SHA256 |
|---|---|---|
| `boot-vermeer-402-kpm.img` | **recommended**, with KPM injection | `00f22ffc07bea495d6c13a8dae5747e1d9a5327f1ee1a4193e81dfdc03032837` |
| `boot-vermeer-402.img` | clean image without KPM | `a904090061ad5274135aaee47cb4594340eba93b4d85c14831e5e1416b2d28f1` |
| `Image-402` | raw kernel (no kpimg) | `bca8f8fdf637843e8da9ca5d7ed25316b199763af441a9a9fc59c6c2f1872625` |

Published images are built with `KBUILD_BUILD_USER=build-user`, `KBUILD_BUILD_HOST=build-host`,
`KBUILD_BUILD_VERSION=1` and `KBUILD_BUILD_TIMESTAMP="Fri Jul 24 09:15:28 UTC 2026"`, so the
kernel banner matches the official `OS4.0.2.0.XNKCNXM` kernel exactly while carrying no
personal build identifiers. Older releases are in [`docs/RELEASE_NOTES.md`](docs/RELEASE_NOTES.md).

---

## Repository layout

```
build/build.sh              one-shot build (download → patch → configure → compile)
build/package.sh            repack boot.img and produce the AnyKernel3 zip
build/inject-kpm.sh         inject kpimg on-device through adb + kptools
build/nomount.sh            integrate NoMount into the kernel tree + CONFIG_NOMOUNT
build/bbg.sh                integrate Baseband Guard LSM (incl. CONFIG_LSM order)
build/nomount-service.sh    boot-time NoMount rule loader (service.d)
build/fragment.config       config fragment applied on top of gki_defconfig
build/patch_avc_compat.py   AVC-spoof feature compat shim
tools/repack_boot.py        boot.img repacker (preserves the AVB boot signature)
tools/extract_kpm.py        pull kptools / kpimg out of the SukiSU manager APK
anykernel3/anykernel.sh     AnyKernel3 config for vermeer
docs/FLASH.md               flashing, verification, rollback
docs/TROUBLESHOOTING.md     pitfalls and diagnostics
docs/KPM.md                 how KPM injection works and how to redo it
docs/NOMOUNT.md             NoMount integration, boot-time rules, UID isolation
docs/FEATURES.md            v1.1.0 kernel options and the trade-offs behind them
```

---

## Design notes

### 1. Why the `builtin` branch and not `main`

SukiSU-Nova's **`main` branch has no `CONFIG_KSU_SUSFS`** — the native SUSFS
integration lives only on `builtin`. A kernel built from `main` silently loses SUSFS.

Trade-off: no `KSU_FEATURE_AVC_SPOOF = 10003`, so `build/patch_avc_compat.py` adds a
small compat handler in `kernel/policy/feature.c`.

### 2. Reading the AVC-spoof state (important pitfall)

`susfs_is_avc_log_spoofing_enabled` uses `DEFINE_STATIC_KEY_TRUE`, so always read the key:

```c
/* correct */
*value = static_key_enabled(&susfs_is_avc_log_spoofing_enabled.key) ? 1 : 0;

/* wrong: static_branch_unlikely() is a jump-label site; with opposite polarity it
   always reads 0, which shows up as "the switch does nothing" */
*value = static_branch_unlikely(&susfs_is_avc_log_spoofing_enabled) ? 1 : 0;
```

### 3. Why only the kernel

GKI 2.0 guarantees a stable ABI: same `gki_defconfig` + same toolchain + same release
string ⇒ identical exported-symbol CRCs, so the stock `vendor_dlkm` modules keep loading
(verified: all 409 modules load on 4.0.2.0).

### 4. KPM is not a compile-time switch

`CONFIG_KPM=y` only makes the kernel willing to service KPM requests; the engine is
**KernelPatch (`kpimg`)**, injected into the boot image as a binary patch. Rebuilding the
kernel requires redoing the injection — see [docs/KPM.md](docs/KPM.md).

### 5. Do not install NoMount's own metamodule

NoMount's **metamodule** takes over mounting of every module during `post-fs-data`; on this
SukiSU-Nova + SUSFS + HyperOS A16/A17 combination it **hangs the boot** (`nm module load`
deadlocks at that stage, adbd never starts). This project instead uses "kernel built-in +
per-rule `nm rule add` from `service.d`", which survives reboots and cannot block boot.
See [docs/NOMOUNT.md](docs/NOMOUNT.md).

---

## Known limitations

- The AVB boot signature inside `boot.img` is stale (self-built kernels are unsigned), so
  **AVB verification must stay disabled**; OTA updates fail — flash the stock boot/vbmeta first.
- An unlocked bootloader reports `ro.boot.verifiedbootstate=orange`; a kernel cannot change that.
  Hardware-backed Play Integrity needs PIF/TrickyStore-style tooling.
- **BBG is deny-by-default**: writes to block devices from su-derived processes return `EPERM`
  (in-system `dd` backup/restore fails; fastboot flashing is unaffected). Adjust
  `allowlist_names[]` in `security/baseband-guard/baseband_guard.h` if needed.
- Only the kernel is replaced; `vendor_dlkm` modules are untouched.
- The KPM superkey uses KernelPatch's default `123` (see `docs/KPM.md`).
- **Legacy KSU modules may be incompatible with Android 17**: modules that rely on
  Zygisk/ptrace injection can make `zygote_next` crash repeatedly, which leaves apps that
  need an app zygote (Chrome/Edge) stuck on their splash screen
  (`Failed to start a native process`). Disabling all modules restores normal behaviour —
  this is a module compatibility issue, not a kernel issue.

---

## Credits & license

- [Google AOSP common kernel](https://android.googlesource.com/kernel/common) (GPL-2.0)
- [SukiSU-Nova](https://github.com/SukiSU-Nova/SukiSU-Nova) (GPL-3.0)
- [SUSFS / susfs4ksu](https://gitlab.com/simonpunk/susfs4ksu) (GPL-2.0)
- [NoMount](https://github.com/maxsteeel/nomount) (GPL-2.0)
- [Baseband-guard](https://github.com/vc-teahouse/Baseband-guard) (GPL-2.0)
- [WildKernels/kernel_patches](https://github.com/WildKernels/kernel_patches) (ptrace leak fix)
- [KernelPatch](https://github.com/bmax121/KernelPatch) (GPL-2.0)
- [AnyKernel3](https://github.com/osm0sis/AnyKernel3) (GPL-2.0)

Scripts and patches in this repository are released under **GPL-2.0**, see [LICENSE](LICENSE).

> Flashing is at your own risk.
