#!/usr/bin/env python3
"""Write an Android boot image (header version 0) for the MK808 stock loader.

Usage: mkbootimg-v0.py <kernel> <ramdisk> <output>

Addresses and page size match the stock recovery.img of the MK808:
kernel 0x60408000, ramdisk 0x62000000, second 0x60f00000, tags 0x60088000,
page size 16 KiB.
"""
import hashlib
import struct
import sys

KERNEL_ADDR = 0x60408000
RAMDISK_ADDR = 0x62000000
SECOND_ADDR = 0x60F00000
TAGS_ADDR = 0x60088000
PAGE = 16384


def pad(data: bytes) -> bytes:
    return data + b"\0" * ((-len(data)) % PAGE)


def main() -> None:
    kernel = open(sys.argv[1], "rb").read()
    ramdisk = open(sys.argv[2], "rb").read()
    second = b""

    sha = hashlib.sha1()
    for blob in (kernel, ramdisk, second):
        sha.update(blob)
        sha.update(struct.pack("<I", len(blob)))
    image_id = sha.digest().ljust(32, b"\0")

    header = b"ANDROID!"
    header += struct.pack(
        "<10I",
        len(kernel), KERNEL_ADDR,
        len(ramdisk), RAMDISK_ADDR,
        len(second), SECOND_ADDR,
        TAGS_ADDR, PAGE,
        0,  # header version
        0,  # os version
    )
    header += b"mk808-libreelec".ljust(16, b"\0")   # name
    header += b"\0" * 512                             # cmdline (kernel has its own)
    header += image_id
    header += b"\0" * 1024                            # extra cmdline

    with open(sys.argv[3], "wb") as out:
        out.write(pad(header))
        out.write(pad(kernel))
        out.write(pad(ramdisk))


if __name__ == "__main__":
    main()
