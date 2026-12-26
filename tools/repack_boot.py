#!/usr/bin/env python3
"""Repack a verified Redmi K70 (vermeer) boot image with a new kernel Image.

    repack_boot.py <template boot.img> <kernel Image> <output boot.img>

v2.1.1 procedure: start from a boot image already verified to boot on the
device (the published v2.1.1 plain image was rebuilt from boot-vermeer-402.img),
not from an arbitrary stock image. Only the kernel payload and the `kernel_size`
header field are rewritten. The header, page size, AVB boot-signature tail and
original image length are preserved; page-aligned growth is allowed when the new
kernel is larger, up to the 192 MiB boot partition.

The script fails closed: the template must be an Android boot v4 image without
a ramdisk (GKI 2.0 keeps the generic ramdisk in init_boot), the kernel must be
non-empty, and the output is checked for header/payload/tail/padding integrity
before it is written. Existing output files are never overwritten.

Layout assumed (matches the Redmi K70 boot image used for v2.1.1):

    0x0000            boot_img_hdr_v4 (1584 B, padded to one 4096-byte page)
    0x1000            kernel (kernel_size bytes, padded to a page boundary)
    page-aligned end  AVB0 boot signature / footer / zero padding
"""
import hashlib
import os
import struct
import sys

PAGE = 4096
MAX_BOOT_BYTES = 192 * 1024 * 1024


def align_up(n):
    return (n + PAGE - 1) // PAGE * PAGE


def main():
    if len(sys.argv) != 4:
        raise SystemExit(__doc__)
    template, kernel_path, dst = sys.argv[1:]
    if os.path.exists(dst):
        raise SystemExit(f"refusing to overwrite existing output: {dst}")

    with open(template, "rb") as f:
        orig = f.read()
    with open(kernel_path, "rb") as f:
        kernel = f.read()
    if orig[:8] != b"ANDROID!":
        raise SystemExit(f"not an Android boot image: {template}")
    if not kernel:
        raise SystemExit(f"empty kernel image: {kernel_path}")
    if len(orig) < PAGE or len(orig) > MAX_BOOT_BYTES or len(orig) % PAGE != 0:
        raise SystemExit(f"unexpected template size: {len(orig)} bytes")
    kernel_size, ramdisk_size, _os_version, _ = struct.unpack_from("<IIII", orig, 8)
    header_version = struct.unpack_from("<I", orig, 40)[0]
    if header_version != 4 or ramdisk_size != 0 or PAGE + kernel_size > len(orig):
        raise SystemExit(f"unexpected boot geometry: header v{header_version}, "
                         f"kernel={kernel_size}, ramdisk={ramdisk_size}, image={len(orig)}")

    old_tail_off = align_up(PAGE + kernel_size)
    tail = orig[old_tail_off:]
    if not tail.startswith(b"AVB0"):
        raise SystemExit(f"unexpected tail magic at {old_tail_off:#x}: {tail[:4]!r}")
    print(f"template: hdr v{header_version} kernel={kernel_size} ramdisk={ramdisk_size} "
          f"total={len(orig)} tail@{old_tail_off:#x} ({len(tail)} B)")
    print(f"new     : {len(kernel)} bytes ({len(kernel) / 1048576:.1f} MiB)")
    print(f"sha256  : {hashlib.sha256(kernel).hexdigest()} (new kernel)")

    new_header = bytearray(orig[:PAGE])
    struct.pack_into("<I", new_header, 8, len(kernel))
    out = bytearray(new_header) + kernel
    out += b"\0" * (align_up(len(out)) - len(out))
    out += tail
    if len(out) < len(orig):
        out += b"\0" * (len(orig) - len(out))
    if len(out) < len(orig) or len(out) > MAX_BOOT_BYTES or len(out) % PAGE != 0:
        raise SystemExit(f"unexpected output size {len(out)} (template {len(orig)})")

    # Self-checks: geometry, payload, untouched header, untouched tail/padding.
    new_ks = struct.unpack_from("<I", out, 8)[0]
    new_tail_off = align_up(PAGE + new_ks)
    assert new_ks == len(kernel), "kernel_size mismatch"
    assert out[PAGE:PAGE + new_ks] == kernel, "kernel payload mismatch"
    assert out[new_tail_off:new_tail_off + len(tail)] == tail, "tail mismatch"
    assert out[new_tail_off + len(tail):] == b"\0" * (len(out) - new_tail_off - len(tail)), "trailing padding mismatch"
    assert out[PAGE + new_ks:new_tail_off] == b"\0" * (new_tail_off - PAGE - new_ks), "kernel padding mismatch"
    expected_header = bytearray(orig[:PAGE])
    struct.pack_into("<I", expected_header, 8, len(kernel))
    assert out[:PAGE] == expected_header, "header changed beyond kernel_size"

    os.makedirs(os.path.dirname(os.path.abspath(dst)), exist_ok=True)
    with open(dst, "wb") as f:
        f.write(out)
    print(f"note    : {'grew' if len(out) > len(orig) else 'kept size'} to {len(out)} bytes")
    print(f"wrote   : {dst}")
    print(f"sha256  : {hashlib.sha256(out).hexdigest()}")


if __name__ == "__main__":
    main()
