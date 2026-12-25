#!/usr/bin/env python3
"""Patch KOReader ELFs for the Cybook Odyssey HD FrontLight (glibc 2.8, old ld.so).

Usage: patch_elf_glibc28.py <elf> [<elf> ...]
Writes <elf>.patched next to each input (copy over the original on the reader).

Applies, per file, whatever is applicable:
  * GLIBC_2.9 requirement -> GLIBC_2.8: replace the .dynstr name and the
    .gnu.version_r vna_hash word (elf_hash of the version name).  Needed for
    libs/libkoreader-input.so (pipe2) and libs/libzmq.so.5 (epoll_create1).
  * STB_GNU_UNIQUE (binding 10) -> STB_GLOBAL (1) in .dynsym (glibc 2.8's
    ld.so does not understand UNIQUE; symbols look undefined).  Needed for
    libs/libstdc++.so.6, libs/libzmq.so.5, common/rapidjson.so.
An unversioned LD_PRELOAD shim (omap3611/scripts/libc29shim.c) must provide pipe2 and
epoll_create1 afterwards.
"""
import re
import struct
import subprocess
import sys


def elf_hash(name: str) -> int:
    h = 0
    for c in name.encode():
        h = ((h << 4) + c) & 0xFFFFFFFF
        g = h & 0xF0000000
        if g:
            h ^= g >> 24
        h &= ~g
    return h


def dynsym_section(fn: str):
    out = subprocess.run(["readelf", "-S", "-W", fn], capture_output=True, text=True).stdout
    m = re.search(r"\.dynsym\s+\S+\s+\S+\s+([0-9a-f]+)\s+([0-9a-f]+)\s+([0-9a-f]+)", out)
    if not m:
        return None
    return int(m.group(1), 16), int(m.group(2), 16), int(m.group(3), 16)


def patch_glibc28(d: bytearray) -> int:
    old_s, new_s = b"GLIBC_2.9\x00", b"GLIBC_2.8\x00"
    if d.count(old_s) != 1:
        return 0
    i = d.find(old_s)
    d[i:i + len(old_s)] = new_s
    old_h = struct.pack("<I", elf_hash("GLIBC_2.9"))
    new_h = struct.pack("<I", elf_hash("GLIBC_2.8"))
    j = d.find(old_h)
    if j != -1:
        d[j:j + 4] = new_h
    return 1


def patch_unique(fn: str, d: bytearray) -> int:
    sec = dynsym_section(fn)
    if not sec:
        return 0
    off, size, ent = sec
    n = 0
    for i in range(0, size, ent):
        p = off + i
        info = d[p + 12]
        if info >> 4 == 10:  # STB_GNU_UNIQUE
            d[p + 12] = (1 << 4) | (info & 0x0F)
            n += 1
    return n


def main(argv):
    for fn in argv[1:]:
        with open(fn, "rb") as fh:
            d = bytearray(fh.read())
        g = patch_glibc28(d)
        u = patch_unique(fn, d)
        out = fn + ".patched"
        with open(out, "wb") as fh:
            fh.write(d)
        print(f"{fn}: glibc28={g} unique={u} -> {out}")


if __name__ == "__main__":
    main(sys.argv)
