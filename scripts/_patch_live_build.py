#!/usr/bin/env python3
"""
qyvernOS — patch live-build 3.0 (frozen 2012) for Ubuntu noble (24.04).

Two `--mode ubuntu` paths in /usr/lib/live/build/lb_binary_syslinux assume
`gfxboot-theme-ubuntu` is installed in the chroot. That package was removed
from the archive years ago, so the tar extraction and the cpio "bootlogo" hack
both fail. We replace the tar calls with no-ops and guard the cpio block.

Idempotent — re-running is a no-op once the marker is present.
Run as root (it writes /usr/lib/...).
"""

import os
import sys

LB = "/usr/lib/live/build/lb_binary_syslinux"
MARKER = "qyvernos-patched-noble"

REPLACEMENTS = [
    # 1. The Chroot-invoked tar (line ~190) — neutralize to a no-op.
    (
        'Chroot chroot "tar xfz /usr/share/gfxboot-theme-ubuntu/bootlogo.tar.gz '
        '-C /root/$(basename ${_SOURCE}).tmp"',
        'true # ' + MARKER + ': gfxboot-theme-ubuntu unavailable in noble',
    ),
    # 2. The bare tar (line ~204) — same treatment.
    (
        'tar xfz /usr/share/gfxboot-theme-ubuntu/bootlogo.tar.gz -C ${_TARGET}',
        'true # ' + MARKER + ': gfxboot-theme-ubuntu unavailable in noble',
    ),
    # 3. The bootlogo cpio block depends on the tar above having produced
    #    ${_TARGET}/bootlogo. With the tar neutralized, no bootlogo exists.
    #    Guard the read and tolerate failure on the write.
    (
        '(cd "$tmpdir" && cpio -i) < ${_TARGET}/bootlogo',
        '[ -e ${_TARGET}/bootlogo ] && (cd "$tmpdir" && cpio -i) '
        '< ${_TARGET}/bootlogo || true # ' + MARKER,
    ),
    (
        '(cd "$tmpdir" && ls -1 | cpio --quiet -o) > ${_TARGET}/bootlogo',
        '(cd "$tmpdir" && ls -1 | cpio --quiet -o) > ${_TARGET}/bootlogo '
        '|| true # ' + MARKER,
    ),
]


def main() -> int:
    if not os.path.isfile(LB):
        print(f"[patch] {LB} not found — is live-build installed?", file=sys.stderr)
        return 1

    with open(LB, "r", encoding="utf-8") as f:
        src = f.read()

    if MARKER in src:
        print(f"[patch] {LB} already patched (marker present).")
        return 0

    new = src
    for needle, replacement in REPLACEMENTS:
        if needle not in new:
            print(f"[patch] ERROR: expected string not found:\n  {needle}",
                  file=sys.stderr)
            return 2
        new = new.replace(needle, replacement, 1)

    backup = LB + ".qyvernos.bak"
    if not os.path.exists(backup):
        with open(backup, "w", encoding="utf-8") as f:
            f.write(src)

    with open(LB, "w", encoding="utf-8") as f:
        f.write(new)

    print(f"[patch] {LB} patched (backup at {backup}).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
