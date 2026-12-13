#!/usr/bin/env python3
"""Apply an update patch to the installed APK — the reference the app copies.

Usage: applypatch.py OLD.apk PATCH OUT.apk
"""
import hashlib
import struct
import sys

MAGIC = b"QRP1"


def main():
    old_path, patch_path, out_path = sys.argv[1:4]
    old = open(old_path, "rb").read()
    p = open(patch_path, "rb").read()
    if p[:4] != MAGIC:
        raise SystemExit("not a patch")
    n, = struct.unpack_from("<I", p, 4)
    pos = 8
    segs = []
    for _ in range(n):
        kind, ln, off = struct.unpack_from("<BIQ", p, pos)
        pos += 13
        segs.append((kind, off, ln))
    lit_len, = struct.unpack_from("<Q", p, pos)
    pos += 8
    literals = p[pos:pos + lit_len]
    pos += lit_len
    want = p[pos:pos + 32]
    pos += 32
    size, = struct.unpack_from("<Q", p, pos)
    out = bytearray()
    for kind, off, ln in segs:
        out += old[off:off + ln] if kind == 0 else literals[off:off + ln]
    got = hashlib.sha256(out).digest()
    if len(out) != size or got != want:
        raise SystemExit("patch does not reproduce the published apk")
    open(out_path, "wb").write(out)
    print("ok", len(out), got.hex())


if __name__ == "__main__":
    main()
