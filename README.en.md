# vermeer-gki-sukisu-susfs

[中文说明](README.md) | English

> ## NoMount: external matching LKM since v2.1.1 — no longer built into the kernel
>
> - ✅ **Recommended pair**: flash `boot-vermeer-uapi7-avc-nomount-kpm.img` (`# CONFIG_NOMOUNT is not set`), then install [`addon/nomount/dist/NoMount-v2.4.0-vermeer-lkm1.zip`](addon/nomount/dist/NoMount-v2.4.0-vermeer-lkm1.zip) (SHA256 `293c0b6aba71d7cb1ece18fde09a76fbc6b9b34d2b334f3475617101ccfe9d52`).
> - The driver is now a standalone `nomount.ko` built from upstream `master cd1cc93` (v2.4.0 protocol v24 plus later fixes). The module loads it with `ksud insmod` in the `service` stage; NoMount is not compiled into the kernel image.
> - Upstream's generic prebuilt LKM targets GKI `5.15.202-android13-5.15.202_r00-dirty`; its vermagic does not match this custom `5.15.197-android13-8-…` kernel. Do not substitute it for the matching `.ko` shipped in this repository's module.
> - The **metamodule is still not used**: upstream `metamodule=true` previously deadlocked during `post-fs-data` on SukiSU-Nova + SUSFS + HyperOS and hung boot. Our module does not take over other modules' mounts; it loads its own driver and applies explicit `nm rule add` entries in `service`.
> - v2.1.0 and earlier embedded the driver; keep their own Release images and old add-on together. Do not pair a v2.1.1 image with the old built-in-only zip. Recovery: press the volume key **3 times** while booting to enter KernelSU safe mode.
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

> Current release **v2.1.1**: on the v2.1.0 HyperOS 4 / Android 17 baseline (`OS4.0.2.0.XNKCNXM`, kernel 5.15.197) with SukiSU-Nova `builtin c776d8ab`, **KernelSU UAPI 7**, and native **AVC audit spoof enabled by default**, NoMount is now an **external matching LKM and is no longer built into the kernel**.
> It supports modules requiring `KernelSU UAPI >= 7`; tested here with Zygisk Next `1.5.3 (903-ee759c9-release)` + LSPosed.
> The build identity is pinned to the stock values (`build-user@build-host`, `#1`,
> `Fri Jul 24 09:15:28 UTC 2026`), so `uname -v`, `/proc/version` and
> `/proc/sys/kernel/version` match the official `boot.img` byte for byte.
> ⚠️ **v2.x (HyperOS 4 / 5.15.197) and v1.x (HyperOS 3 / 5.15.194) are not interchangeable —
> do not mix them.**
> ⚠️ **v2.1.1 requires the official SukiSU Nova manager v3.0.1 (which embeds `ksud 3.0.1, uapi: 7`).**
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
| NoMount v2.4.0 (external LKM) | pure VFS path redirection: module files are injected **without any mount**, `/proc/mounts` stays clean; kernel reports `# CONFIG_NOMOUNT is not set`, and the vermeer module carries a matching `nomount.ko` (master `cd1cc93`, protocol v24) loaded at the `service` stage |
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
fastboot flash boot_b boot-vermeer-uapi7-avc-nomount-kpm.img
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
./build/package.sh /path/to/verified-template-boot.img  # plain boot without KPM + local AnyKernel3 zip
# optional: inject KPM via adb with tools bundled in a manager APK; not the byte-exact release path (docs/KPM.md)
./build/inject-kpm.sh release/boot-vermeer-uapi7-avc-nomount.img /path/to/apk-with-verified-kpimg.apk
```

Optional add-ons (run them before build.sh's config step, or re-run config afterwards):

```bash
./build/nomount.sh    # do not modify the kernel; compile a matching external nomount.ko against a no-NOMOUNT out/ with Module.symvers
./build/bbg.sh        # Baseband Guard: security/baseband-guard + CONFIG_LSM order
```

Artifacts land in `.work/` and `release/`.

> `build/package.sh` defaults to the KPM-free `boot-vermeer-uapi7-avc-nomount.img` plus a local `AnyKernel3-vermeer-uapi7-avc-nomount.zip`; neither is a v2.1.1 Release asset. `build/inject-kpm.sh` is a convenience/experimental path: it uses the ARM64 `kptools` bundled in a manager APK, whereas the published KPM image was patched on the host with x86-64 `kptools e00` and the original `kpimg`. The script accepts only the release payload hash by default (`ab020f31…`); see [`docs/KPM.md`](docs/KPM.md) for hashes and details.

### Release artifacts (v2.1.1, kernel 5.15.197, UAPI 7, external NoMount LKM)

| File | Description | SHA256 |
|---|---|---|
| `boot-vermeer-uapi7-avc-nomount-kpm.img` | **recommended**, UAPI 7 + native AVC spoof + KPM injection; **NoMount is not built in** | `4763bf57c3119be33971f75f7c693fe155106073e3f05c13451dc6536e6d1854` |
| `boot-vermeer-uapi7-avc-nomount.img` | clean no-KPM image, also without built-in NoMount | `6bd05fd2f447681f17ca236c6c686ceb691f82ba6418cd9be2e6afa74b18a8f0` |
| `Image-uapi7-avc-nomount.bin` | raw kernel (no kpimg, 42,330,624 bytes) | `6e5e976dde2cc81b1046523db729be4f58dc55a9cd1b5eded5bf78ab15d67948` |
| `NoMount-v2.4.0-vermeer-lkm1.zip` | vermeer LKM add-on (v2.4.0 nm/WebUI + matching driver + open-source rule scripts) | `293c0b6aba71d7cb1ece18fde09a76fbc6b9b34d2b334f3475617101ccfe9d52` |

> The v2.1.0 `boot-vermeer-uapi7-avc-kpm.img` is the last release with built-in NoMount v2.3.1 and is retained for rollback. The v2.0.0 UAPI 6 image requires its matching old manager/ksud and cannot satisfy modules that require UAPI 7.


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
build/nomount.sh            compile upstream NoMount as an external LKM against the no-NOMOUNT out/Module.symvers
build/bbg.sh                integrate Baseband Guard LSM (incl. CONFIG_LSM order)
addon/nomount/              vermeer LKM add-on source (service-stage driver load + rules + WebUI packaging)
build/fragment.config       config fragment applied on top of gki_defconfig
build/patch_avc_compat.py   legacy v3.0.0/UAPI 6 compat shim; not used by v2.1.0
tools/repack_boot.py        boot v4 kernel-only repacker with self-checks (header/payload/tail/padding)
tools/extract_kpm.py        extract the manager APK's bundled kptools / kpimg and print sizes + SHA256
anykernel3/anykernel.sh     AnyKernel3 config for vermeer (GKI 5.15.197)
docs/FLASH.md               flashing, verification, rollback
docs/TROUBLESHOOTING.md     pitfalls and diagnostics
docs/KPM.md                 how KPM injection works and how to redo it
docs/NOMOUNT.md             NoMount external LKM architecture, build, verification and UID isolation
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

### 5. NoMount: external matching LKM, still without the official metamodule

Up to v2.1.0 NoMount was compiled into the kernel, so every upstream update required porting and reflashing the whole kernel. Since v2.1.1 the kernel has `# CONFIG_NOMOUNT is not set`. Upstream's generic LKM is built for a GKI `5.15.202` vermagic and cannot load on this custom `5.15.197` kernel, so the `.ko` shipped with the release is compiled against this repository's kernel source, config, clang and `Module.symvers`. The vermeer add-on loads it with `ksud insmod` during `service`. Future upstream updates normally only need rebuilding this `.ko` and repackaging the module, without reflashing the kernel.
NoMount's **metamodule** is still avoided: it takes over mounting of every module during `post-fs-data`, which previously hung boot on SukiSU-Nova + SUSFS + HyperOS. This add-on does not take over other modules' mounts; it only loads its own driver and applies explicit rules.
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
- **The NoMount LKM is tied to this kernel build**: `addon/nomount/lkm/nomount.ko` matches the v2.1.1 vermagic and symbol CRCs. If you rebuild or switch kernels, rebuild a matching LKM as described in `docs/NOMOUNT.md`; the generic upstream prebuilt module is not a drop-in replacement.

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
