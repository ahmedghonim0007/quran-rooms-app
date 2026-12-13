#!/usr/bin/env python3
"""Write the update manifest the app reads on launch, plus the patches.

Every old APK given on the command line gets a patch to the new one. The
manifest carries the real download sizes and the SHA-256 of both the new APK and
each patch, so the app knows the size before it starts and can prove afterwards
that what it rebuilt is exactly the APK we published.

Usage:
  mkupdate.py --new NEW.apk --version 1.0.218 --code 2218 --repo OWNER/REPO \
              --notes release_notes.txt --out DIR OLD1.apk OLD2.apk ...
"""
import argparse
import hashlib
import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--new", required=True)
    ap.add_argument("--version", required=True)
    ap.add_argument("--code", required=True)
    ap.add_argument("--repo", required=True)
    ap.add_argument("--notes", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("olds", nargs="*")
    a = ap.parse_args()

    os.makedirs(a.out, exist_ok=True)
    notes = [l.strip() for l in open(a.notes, encoding="utf-8").read().splitlines() if l.strip()]
    apk_name = os.path.basename(a.new)
    base = f"https://github.com/{a.repo}/releases/download/v{a.version}"

    patches = {}
    for old in a.olds:
        old_ver = os.path.basename(old).split("-")[2] if "-" in os.path.basename(old) else ""
        if not old_ver:
            print(f"skip {old}: cannot read its version", file=sys.stderr)
            continue
        name = f"update-patch-{old_ver}-to-{a.version}.bin"
        out = os.path.join(a.out, name)
        r = subprocess.run([sys.executable, os.path.join(HERE, "mkpatch.py"), old, a.new, out],
                           capture_output=True, text=True)
        if r.returncode != 0:
            print(f"patch {old_ver} failed: {r.stderr}", file=sys.stderr)
            continue
        info = json.loads(r.stdout)
        if not info["rebuilt_matches"]:
            print(f"patch {old_ver} does not rebuild the apk — refused", file=sys.stderr)
            os.remove(out)
            continue
        patches[old_ver] = {
            "url": f"{base}/{name}",
            "size": os.path.getsize(out),
            "sha256": sha256(out),
        }

    manifest = {
        "version": a.version,
        "versionCode": int(a.code),
        "size": os.path.getsize(a.new),
        "sha256": sha256(a.new),
        "apk": f"{base}/{apk_name}",
        "notes": notes,
        "patches": patches,
    }
    path = os.path.join(a.out, "update.json")
    with open(path, "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=1)
    print(json.dumps({k: manifest[k] for k in ("version", "size", "sha256")}))
    print("patches:", {k: v["size"] for k, v in patches.items()})


if __name__ == "__main__":
    main()
