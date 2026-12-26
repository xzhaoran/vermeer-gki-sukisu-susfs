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
>   (the v2.1.0 kernel does).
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

> Current release **v2.1.0**: same HyperOS 4 / Android 17 baseline (`OS4.0.2.0.XNKCNXM`, kernel 5.15.197),
> with SukiSU-Nova `builtin c776d8ab`, **KernelSU UAPI 7**, and native **AVC audit spoof enabled by default**.
> It supports modules requiring `KernelSU UAPI >= 7`; tested here with Zygisk Next `1.5.3 (903-ee759c9-release)` + LSPosed.
> The build identity is pinned to the stock values (`build-user@build-host`, `#1`,
> `Fri Jul 24 09:15:28 UTC 2026`), so `uname -v`, `/proc/version` and
> `/proc/sys/kernel/version` match the official `boot.img` byte for byte.
> ⚠️ **v2.x (HyperOS 4 / 5.15.197) and v1.x (HyperOS 3 / 5.15.194) are not interchangeable —
> do not mix them.**
> ⚠️ **v2.1.0 requires the official SukiSU Nova manager v3.0.1 (which embeds `ksud 3.0.1, uapi: 7`).**
> The old `ksud uapi: 6` lets Android boot, but logs `UAPI version mismatch: kernel=7, ksud=6` and skips module boot events.
> After the first flash, open the new manager once to deploy the new `ksud`, then reboot so Zygisk/LSPosed and other modules load.
> See [`docs/UAPI7.md`](docs/UAPI7.md).

---

## Features

| Item | Detail |
|---|---|
| Kernel | `5.15.197-android13-8-00017-g6a42d5ffa908-ab15936251`, vermagic identical to stock |
| SukiSU-Nova | official `builtin c776d8ab`, `CONFIG_KSU=y`, **KernelSU UAPI 7**, manager reports **GKI mode** |
| SUSFS v2.4.0 | `SUS_PATH` / `SUS_MOUNT` / `SUS_KSTAT` / `SUS_MAP` / `OPEN_REDIRECT` / `SPOOF_UNAME` / `SPOOF_CMDLINE_OR_BOOTCONFIG` / `HIDE_KSU_SUSFS_SYMBOLS` / `PRIORITY_UID_FILTER` / `ENABLE_LOG` all enabled |
| SUSFS Ptrace Leak Fix | upstream `gki_ptrace.patch`: stops `PTRACE_GETEVENTMSG` from leaking stale (zygote) PIDs |
| NoMount v2.3.1 (built-in) | pure VFS path redirection: module files are injected **without any mount**, `/proc/mounts` stays clean, read-only `erofs` partitions can be "written" |
| Baseband Guard (BBG) | lightweight LSM, deny-by-default for block-device writes / destructive ioctls from untrusted processes |
| Networking | **BBR** (default congestion control) / **CAKE** / **IPSet** / WireGuard / TUN / fq_codel |
| Memory & tracing | **DAMON** (`VADDR` + `DBGFS`) / MGLRU / PSI / zram(zstd) |
| Filesystems | **CIFS/SMB client** (built-in) / F2FS compression / EROFS / overlayfs / fs-verity |
| KPM | `CONFIG_KPM=y` plus a `kpimg` injection (`kptools -p -s 123`) |
| AVC audit spoof | native `feature/avc_spoof.c`, compiled with `ksu_avc_spoof_enabled = true` by default and runtime-toggleable in the manager; rewrites only the audit-rendered SID, never the SELinux decision |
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
fastboot flash boot_b boot-vermeer-uapi7-avc-kpm.img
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
./build/inject-kpm.sh release/boot-vermeer-uapi7-avc.img /path/to/SukiSU-Nova-v3.0.1.apk
```

Optional add-ons (run them before build.sh's config step, or re-run config afterwards):

```bash
./build/nomount.sh    # NoMount built-in: fs/nomount + CONFIG_NOMOUNT=y
./build/bbg.sh        # Baseband Guard: security/baseband-guard + CONFIG_LSM order
```

Artifacts land in `.work/` and `release/`.

### Release artifacts (v2.1.0, kernel 5.15.197, UAPI 7)

| File | Description | SHA256 |
|---|---|---|
| `boot-vermeer-uapi7-avc-kpm.img` | **recommended**, UAPI 7 + native AVC spoof, with KPM injection | `c9ad6abfc60ea05b25e0c599cc3989e62c0251d60e262e8bc7cd57509fdff54b` |
| `boot-vermeer-uapi7-avc.img` | clean image without KPM | `47b12a8e3c28bbcf92d497e118d0bc5a9b0f9f0bac00921762199a14a52d08e8` |
| `Image-uapi7-avc.img` | raw kernel (no kpimg, 42,400,256 bytes) | `88947bbd844e5b92a565cbbb4721af7e8a04920a469bf53049a5749816116832` |

> The v2.0.0 UAPI 6 image `boot-vermeer-402-kpm.img` is retained for rollback together with its matching old
> manager/ksud, but it cannot satisfy modules that require UAPI 7.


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
build/patch_avc_compat.py   legacy v3.0.0/UAPI 6 compat shim; not used by v2.1.0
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

### 1. Why pin `builtin c776d8ab` (UAPI 7)

Native SUSFS integration lives on SukiSU-Nova's `builtin` branch. Up to v2.0.0 the project pinned the older
`4bec532d` snapshot (UAPI 6) and used `build/patch_avc_compat.py` to add an AVC feature handler to the old
`policy/feature.c`. That shim does not apply to the new layout. v2.1.0 pins official repository
`shirkneko/SukiSU`, branch `builtin`, commit `c776d8ab`, checks `KERNEL_SU_UAPI_VERSION == 7`, and
**does not apply or port the legacy compatibility patch**. The old script is kept only for historical UAPI 6 builds.

### 2. Why native AVC audit spoof is on by default

The new tree ships `kernel/feature/avc_spoof.c`; its `ksu_avc_spoof_enabled` defaults to compiled `true`.
`core/boot.c` calls `ksu_avc_spoof_init()`, and kernel feature `KSU_FEATURE_AVC_SPOOF` exposes the runtime switch.
No SUSFS AVC compat shim is needed. It only rewrites the target SID used for audit rendering; AVC allow/deny
decisions and SELinux policy are untouched. In this release the boolean object starts with byte `0x01` in `vmlinux`,
and the manager successfully enumerates the `avc_spoof` feature.

> Historical note: the v2.0.0/UAPI 6 compatibility path relied on reading SUSFS with
> `static_key_enabled(&...key)`. That diagnosis still applies to old images, but do not carry its handler or
> force-enable patches into v2.1.0.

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
- **Use a manager/ksud matched to UAPI 7**: official SukiSU Nova v3.0.1 (APK versionCode 35203) embeds
  `ksud 3.0.1 (uapi: 7)`. If the old `ksud uapi: 6` is left to handle a boot event, Android still boots but
  Zygisk/LSPosed do not load. Open the new manager once to deploy `ksud`, then reboot. Do not let an old
  manager patch or overwrite this kernel.
- Zygisk Next `1.5.3 (903-ee759c9-release)` with LSPosed is verified on v2.1.0; other legacy Android 17 modules
  may still be incompatible and should be isolated individually.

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
