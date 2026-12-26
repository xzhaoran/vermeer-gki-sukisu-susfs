#!/usr/bin/env python3
"""Extract the KPM tooling bundled in a SukiSU-Nova manager APK.

    extract_kpm.py <SukiSU-Nova.apk> <output-dir>

Produces <output-dir>/kptools (the aarch64 ELF libkptools.so, renamed) and
<output-dir>/kpimg (assets/kpm/kpimg), then prints their sizes and SHA256.

The bundled binaries change between manager versions: this helper only
extracts and fingerprints them. It does not make them release-equivalent.
The published v2.1.1 KPM image used a specific payload and a host-built
Linux x86-64 kptools; see docs/KPM.md before patching a boot image.
"""
import hashlib
import pathlib
import sys
import zipfile

# Payload (assets/kpm/kpimg) used for the published v2.1.1 KPM boot image.
VERIFIED_V211_KPIMG_SHA256 = "ab020f31ca1c058603917e46d8a6691fbce0dd5cdc135a9cd8dc780e89472716"


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def main():
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    apk, outdir = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
    outdir.mkdir(parents=True, exist_ok=True)

    with zipfile.ZipFile(apk) as z:
        libs = [n for n in z.namelist() if n.endswith("libkptools.so")]
        if not libs:
            raise SystemExit("libkptools.so not found in APK (wrong APK?)")
        kptools = z.read(libs[0])
        kpimg = z.read("assets/kpm/kpimg")

    (outdir / "kptools").write_bytes(kptools)
    (outdir / "kpimg").write_bytes(kpimg)
    print(f"kptools: {len(kptools)} bytes from {libs[0]} sha256={sha256(kptools)}")
    print(f"kpimg  : {len(kpimg)} bytes sha256={sha256(kpimg)}")
    if kpimg[:2] != b"KP":
        print("warning: kpimg does not start with the KP magic")
    if sha256(kpimg) == VERIFIED_V211_KPIMG_SHA256:
        print("kpimg  : matches the payload used for the published v2.1.1 KPM image")
    else:
        print("kpimg  : DIFFERS from the payload used for the published v2.1.1 KPM image")
    print("note   : kptools above is this APK's ARM64 binary. v2.1.1 was patched on the")
    print("         host with Linux x86-64 kptools e00 (sha256 9db858d4...), so this is")
    print("         not a byte-for-byte reproduction of the release toolchain.")
    print("         See docs/KPM.md.")


if __name__ == "__main__":
    main()
