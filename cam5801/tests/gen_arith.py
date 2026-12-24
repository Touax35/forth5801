#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
"""Generate tests/arith.fth: seeded random arithmetic checks with results
computed here (the oracle).  The Forth side prints only failures, then
'ARITH DONE'.  Regenerate with:  python3 tests/gen_arith.py > tests/arith.fth
"""
import random

M = 0xFFFF
rnd = random.Random(5801)


def s16(v):
    v &= M
    return v - 0x10000 if v & 0x8000 else v


def u16(v):
    return v & M


def interesting():
    pool = [0, 1, 2, 0x7F, 0x80, 0xFF, 0x100, 0x7FFF, 0x8000, 0x8001, 0xFFFE, 0xFFFF]
    return rnd.choice(pool) if rnd.random() < 0.3 else rnd.randrange(0x10000)


def h(v):
    return format(u16(v), "X")


def floordiv(a, b):
    q = a // b
    return q, a - q * b


def symdiv(a, b):
    q = abs(a) // abs(b)
    if (a < 0) != (b < 0):
        q = -q
    return q, a - q * b


out = []
out.append("HEX")
out.append("VARIABLE #FAIL  0 #FAIL !  VARIABLE #CASE  0 #CASE !")
out.append(": CASE#  1 #CASE +! ;")
out.append(": FAIL  1 #FAIL +! .\" FAIL \" #CASE @ . CR ;")
out.append(": C1 ( a e -- ) CASE# <> IF FAIL THEN ;")
out.append(": C2 ( a b e f -- ) CASE# ROT <> >R <> R> OR IF FAIL THEN ;")

for _ in range(60):  # UM*  and  UM/MOD
    a, b = interesting(), interesting()
    p = a * b
    out.append(f"{h(a)} {h(b)} UM* {h(p & M)} {h(p >> 16)} C2")
    d = interesting() or 1
    hi = rnd.randrange(d)  # no overflow
    lo = interesting()
    n = (hi << 16) | lo
    out.append(f"{h(lo)} {h(hi)} {h(d)} UM/MOD {h(n % d)} {h(n // d)} C2")

for _ in range(50):  # M*  SM/REM  FM/MOD
    a, b = s16(interesting()), s16(interesting())
    p = a * b
    out.append(f"{h(a)} {h(b)} M* {h(p & M)} {h((p >> 16) & M)} C2")
    d = s16(interesting()) or 7
    q, r = symdiv(p, d)
    if -0x8000 <= q <= 0x7FFF:
        out.append(f"{h(a)} {h(b)} M* {h(d)} SM/REM {h(r)} {h(q)} C2")
    q, r = floordiv(p, d)
    if -0x8000 <= q <= 0x7FFF:
        out.append(f"{h(a)} {h(b)} M* {h(d)} FM/MOD {h(r)} {h(q)} C2")

for _ in range(40):  # + - * / MOD */ LSHIFT RSHIFT 2/ NEGATE < U< =
    a, b = s16(interesting()), s16(interesting())
    ua, ub = u16(a), u16(b)
    out.append(f"{h(a)} {h(b)} + {h(a + b)} C1 {h(a)} {h(b)} - {h(a - b)} C1 "
               f"{h(a)} {h(b)} * {h(a * b)} C1")
    if b:
        q, r = floordiv(a, b)
        if -0x8000 <= q <= 0x7FFF:
            out.append(f"{h(a)} {h(b)} / {h(q)} C1 {h(a)} {h(b)} MOD {h(r)} C1")
    c = s16(interesting()) or 3
    q, r = floordiv(a * b, c)
    if -0x8000 <= q <= 0x7FFF:
        out.append(f"{h(a)} {h(b)} {h(c)} */MOD {h(r)} {h(q)} C2")
    n = rnd.randrange(17)
    out.append(f"{h(a)} {n:X} LSHIFT {h(ua << n)} C1 {h(a)} {n:X} RSHIFT {h(ua >> n)} C1")
    out.append(f"{h(a)} 2/ {h(a >> 1)} C1 {h(a)} NEGATE {h(-a)} C1 "
               f"{h(a)} {h(b)} < {h(-1 if a < b else 0)} C1 "
               f"{h(a)} {h(b)} U< {h(-1 if ua < ub else 0)} C1 "
               f"{h(a)} {h(b)} = {h(-1 if a == b else 0)} C1")

out.append('DECIMAL .( ARITH DONE, FAILURES: ) #FAIL @ . CR')
print("\n".join(out))
