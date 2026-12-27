#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
"""Run the forthsh PC-1500 image on ucsim with cam5801's fake ROM.

Loads IMAGE at 0000H and BOOT at 8000H with the fake ROM of camel58pxb
(tests/pcstub.asm, simif at A000H), as BASIC's CALL &0 would start it, and
types KEYS: each byte is a PC-1500 key code (manual 4-4), except LF, which
is ENTER. Prints the LCD line each time forthsh reads a key after ENTER,
as [....]. End KEYS with a line that leaves forthsh (BYE).

Usage: pc1500run.py CAMEL_DIR UCSIM IMAGE BOOT KEYS
"""

import subprocess
import sys
import tempfile
from pathlib import Path


def records(addr, data):
    for i in range(0, len(data), 16):
        chunk, a = data[i:i + 16], addr + i
        rec = [len(chunk), a >> 8, a & 0xFF, 0] + list(chunk)
        yield ":" + "".join(f"{b:02X}" for b in rec) + f"{-sum(rec) & 0xFF:02X}"


def main():
    if len(sys.argv) != 6:
        sys.exit(__doc__)
    camel, ucsim, image, boot, keys = (Path(a) for a in sys.argv[1:])
    stub = [l.strip() for l in (camel / "camel58pxb.ihx").read_text().splitlines()
            if l.startswith(":") and l[7:9] == "00" and int(l[3:7], 16) >= 0xC000]
    lines = (list(records(0, image.read_bytes()))
             + list(records(0x8000, boot.read_bytes())) + stub + [":00000001FF"])
    with tempfile.TemporaryDirectory() as tmp:
        ihx = Path(tmp) / "forthsh.ihx"
        ihx.write_text("\n".join(lines) + "\n")
        cmd = Path(tmp) / "run.cmd"
        cmd.write_text("set hw simif rom 0xA000\n"
                       f'set hw simif fin "{keys.resolve()}"\n'
                       "reset\ngo\nquit\n")
        out = subprocess.run(
            [ucsim, "-q", "-R", "0", "-e", f'exec "{cmd}"', str(ihx)],
            stdin=subprocess.DEVNULL, capture_output=True, text=True,
            errors="replace", timeout=600).stdout
    for line in out.splitlines():
        if line.startswith("["):
            print(line.rstrip())


if __name__ == "__main__":
    main()
