#!/usr/bin/env python3
"""Verify a built Infinix-X6871 vendor_boot.img against hardware header/DTB/ramdisk invariants."""

import hashlib
import json
import struct
import sys
from pathlib import Path

EXPECTED = {
    "magic": b"VNDRBOOT",
    "header_version": 4,
    "page_size": 4096,
    "kernel_addr": 0x40000000,
    "ramdisk_addr": 0x66F00000,
    "tags_addr": 0x47C80000,
    "dtb_addr": 0x47C80000,
    "max_size": 67108864,
}


def align(val: int, page: int) -> int:
    return (val + page - 1) // page * page


def verify(img_path: Path, ref_dtb: Path) -> dict:
    data = img_path.read_bytes()
    size = len(data)
    if size > EXPECTED["max_size"]:
        raise AssertionError(f"Image exceeds 64 MiB partition size: {size} > {EXPECTED['max_size']}")

    magic = data[:8]
    if magic != EXPECTED["magic"]:
        raise AssertionError(f"Bad magic: {magic!r}")

    ver, page_size, kaddr, raddr, vr_size = struct.unpack_from("<5I", data, 8)
    cmdline = data[28 : 28 + 2048].split(b"\x00", 1)[0].decode("ascii", errors="replace")
    taddr = struct.unpack_from("<I", data, 2076)[0]
    hdr_sz, dtb_sz = struct.unpack_from("<II", data, 2096)
    dtb_addr = struct.unpack_from("<Q", data, 2104)[0]
    rt_sz, rt_cnt, rt_ent_sz, bc_sz = struct.unpack_from("<4I", data, 2112)

    for k, actual in [
        ("header_version", ver),
        ("page_size", page_size),
        ("kernel_addr", kaddr),
        ("ramdisk_addr", raddr),
        ("tags_addr", taddr),
        ("dtb_addr", dtb_addr),
    ]:
        if actual != EXPECTED[k]:
            raise AssertionError(f"Header mismatch for {k}: got {actual:#x}, expected {EXPECTED[k]:#x}")

    vr_off = align(hdr_sz, page_size)
    dtb_off = vr_off + align(vr_size, page_size)
    rt_off = dtb_off + align(dtb_sz, page_size)
    bc_off = rt_off + align(rt_sz, page_size)

    dtb_bytes = data[dtb_off : dtb_off + dtb_sz]
    dtb_sha = hashlib.sha256(dtb_bytes).hexdigest()
    ref_sha = hashlib.sha256(ref_dtb.read_bytes()).hexdigest()
    if dtb_sha != ref_sha:
        raise AssertionError(f"Embedded DTB SHA-256 mismatch: {dtb_sha} != {ref_sha}")

    if rt_cnt < 2:
        raise AssertionError(f"Expected >= 2 vendor ramdisk fragments (PLATFORM + RECOVERY), got {rt_cnt}")

    fragments = []
    has_platform = False
    has_recovery = False
    for i in range(rt_cnt):
        ent = data[rt_off + i * rt_ent_sz : rt_off + (i + 1) * rt_ent_sz]
        rsz, roff, rtype = struct.unpack_from("<3I", ent, 0)
        rname = ent[12:28].split(b"\x00", 1)[0].decode("ascii", errors="replace")
        frag_magic = data[vr_off + roff : vr_off + roff + 4].hex()
        fragments.append({"index": i, "type": rtype, "size": rsz, "name": rname, "magic": frag_magic})
        if rtype == 1:
            has_platform = True
            if rsz == 0:
                raise AssertionError("PLATFORM ramdisk fragment is empty")
            if frag_magic != "28b52ffd":
                raise AssertionError(f"PLATFORM ramdisk is not zstd compressed (magic={frag_magic})")
        elif rtype == 2:
            has_recovery = True

    if not has_platform or not has_recovery:
        raise AssertionError(f"Missing required fragments: platform={has_platform}, recovery={has_recovery}")

    bootconfig = data[bc_off : bc_off + bc_sz].decode("ascii", errors="replace")
    return {
        "image": img_path.name,
        "size": size,
        "sha256": hashlib.sha256(data).hexdigest(),
        "header_version": ver,
        "page_size": page_size,
        "kernel_addr": hex(kaddr),
        "ramdisk_addr": hex(raddr),
        "tags_addr": hex(taddr),
        "dtb_addr": hex(dtb_addr),
        "cmdline": cmdline,
        "dtb_sha256": dtb_sha,
        "fragments": fragments,
        "bootconfig": bootconfig.strip(),
    }


def main() -> int:
    if len(sys.argv) != 3:
        print(f"usage: {sys.argv[0]} <vendor_boot.img> <prebuilt/dtb.img>", file=sys.stderr)
        return 2
    result = verify(Path(sys.argv[1]), Path(sys.argv[2]))
    print(json.dumps(result, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
