#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
"""ihx2bin.py IMAGE.ihx OUT.bin -- write the contiguous bytes of an Intel HEX
image as a raw binary, and print its load address and length (for loading the
PC-1500 image into RAM)."""
import sys
mem = {}
for line in open(sys.argv[1]):
    if not line.startswith(':'):
        continue
    n, a, t = int(line[1:3], 16), int(line[3:7], 16), int(line[7:9], 16)
    if t == 0:
        for i in range(n):
            mem[a + i] = int(line[9 + 2 * i:11 + 2 * i], 16)
lo, hi = min(mem), max(mem)
data = bytes(mem.get(a, 0xFF) for a in range(lo, hi + 1))
open(sys.argv[2], 'wb').write(data)
print(f"{sys.argv[2]}: load at 0x{lo:04X}, {len(data)} bytes (to 0x{hi:04X}); start with CALL &{lo:04X}")
