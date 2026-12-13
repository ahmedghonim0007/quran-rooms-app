#!/usr/bin/env python3
"""Build a small update patch from one published APK to the next one.

The patch never re-encodes anything: the new APK is rebuilt from the old file
(byte ranges that are identical in both) plus the bytes that really changed.
Because every byte comes from either the old file or the patch itself, the
result is byte-for-byte the signed APK we published, so Android's signature
check passes and the app can verify it against the SHA-256 in the manifest.

Usage: mkpatch.py OLD.apk NEW.apk OUT.patch
"""
import hashlib
import json
import struct
import sys
import zipfile

MAGIC = b"QRP1"
BLOCK = 4096


def segments(old_path, new_path):
    old = open(old_path, "rb").read()
    new = open(new_path, "rb").read()
    old_zip = zipfile.ZipFile(old_path)
    new_zip = zipfile.ZipFile(new_path)

    # Where each entry's compressed bytes sit in each file, read from the local
    # header itself: the central directory's extra field can differ in length.
    def offsets(z, data):
        out = {}
        for i in z.infolist():
            h = i.header_offset
            fnlen, extralen = struct.unpack_from("<HH", data, h + 26)
            start = h + 30 + fnlen + extralen
            out[i.filename] = (start, i.compress_size, i.CRC, i.file_size, h, start - h)
        return out

    oo, no = offsets(old_zip, old), offsets(new_zip, new)

    # The tail (central directory, end record, signing block) is copied whole.
    def tail_start(z, data):
        cd = min(i.header_offset for i in z.infolist())
        return cd

    segs = []          # (kind, src_off, length)  kind 0 = copy old, 1 = literal
    literals = bytearray()
    pos_old = pos_new = 0

    # Walk the new file in order, emitting one segment per region.
    def copy(off, ln):
        nonlocal pos_old
        segs.append((0, off, ln))
        pos_old = off + ln

    def literal(buf):
        segs.append((1, len(literals), len(buf)))
        literals.extend(buf)

    order = sorted(new_zip.infolist(), key=lambda i: i.header_offset)
    for i in order:
        start = i.header_offset
        if start > pos_new:                      # gap: usually nothing
            literal(new[pos_new:start])
            pos_new = start
        head_len = no[i.filename][5]
        literal(new[start:start + head_len])     # the entry's own header
        pos_new = start + head_len
        data_start = pos_new
        src = oo.get(i.filename)
        if src and src[2] == i.CRC and src[1] == i.compress_size and src[3] == i.file_size:
            copy(src[0], i.compress_size)        # unchanged: take it from the old file
        else:
            literal(new[data_start:data_start + i.compress_size])
        pos_new = data_start + i.compress_size

    literal(new[pos_new:])                       # central directory + signature
    return segs, bytes(literals), new, old


def main():
    old_path, new_path, out_path = sys.argv[1:4]
    segs, literals, new, old = segments(old_path, new_path)
    body = bytearray()
    body += MAGIC
    body += struct.pack("<I", len(segs))
    for kind, off, ln in segs:
        body += struct.pack("<BIQ", kind, ln, off)
    body += struct.pack("<Q", len(literals))
    body += literals
    body += hashlib.sha256(new).digest()
    body += struct.pack("<Q", len(new))
    open(out_path, "wb").write(body)

    # Prove it: rebuild from the old file and compare byte for byte.
    rebuilt = bytearray()
    p = 4 + 4
    for kind, off, ln in segs:
        p += 13
        rebuilt += old[off:off + ln] if kind == 0 else literals[off:off + ln]
    ok = bytes(rebuilt) == new
    print(json.dumps({
        "patch_bytes": len(body),
        "new_bytes": len(new),
        "segments": len(segs),
        "rebuilt_matches": ok,
        "sha256": hashlib.sha256(new).hexdigest(),
    }))


if __name__ == "__main__":
    main()
