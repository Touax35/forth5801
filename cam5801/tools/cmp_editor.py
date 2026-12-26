#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
"""Compare the Forth line editor with BASIC on the real PC-1500 ROM.

For each case, the Sail PC-1500 emulator runs twice, headless, with
the same keys: once at the BASIC prompt, once in CamelForth after
CALL &3800.  At the end the two runs must show the same LCD line and
the same editor state of the ROM:

  7A08H-7A21H  the 26 characters that PRGMDISP put on the LCD
  787BH        the cursor cell (low byte of its address in 7A08H)
  787CH bit 0  the cursor blinks (a block on a character)
  787DH        the character under the cursor

The blink phase (787CH bit 7) depends on the time since the last
key, and Forth and BASIC do not take the same time.  So the cursor
cell is left out of the LCD comparison, and the four values above
check the cursor.

Usage: tools/cmp_editor.py [-v] [case ...]     (from forth5801/cam5801)
It needs sail5801 built (make build in sail5801) and camel58pc.bin
(make pc1500).
"""
import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
CAM = os.path.dirname(HERE)
TOP = os.path.abspath(os.path.join(CAM, '..', '..'))
SAIL = os.path.join(TOP, 'sail5801', 'build', 'strict', 'cpu_sail')
ROM = os.path.join(TOP, 'lhconf', 'rom', 'pc1500', 'PC-1500.ROM')
IMAGE = os.path.join(CAM, 'camel58pc.bin')

# Cold start, then NEW (not NEW0: NEW0 clears the RAM that holds Forth).
BASIC = r'\w\o\w\d\wNEW\n\w\w'
# 0 MORE ! so that no wait for ENTER takes a key of the case.
FORTH = BASIC + r'CALL &3800\n\w\w\w\w0 MORE !\n\w\w\w'

ALPHA = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'
L36 = ALPHA + '0123456789'
L79 = (ALPHA * 4)[:79]
L80 = (ALPHA * 4)[:80]
# Playback needs a BASIC statement: after it, BASIC is in the mode that
# ACCEPT starts in (7880H = 20H).  A bare number is a calculator line
# for BASIC (another mode), and a bare 12345 is a line number.  In Forth
# the line is an error, which does not matter here.
ASG = 'A=12345678901234567890123456789012'    # 34 characters
SHORT = 'A=12345'

# name: (keys, millions of cycles)
CASES = {
    'type30':      (L36[:30], 60),
    'type36':      (L36, 70),
    'type79':      (L79, 110),
    'full80':      (L80 + 'XYZ', 120),
    'left5':       (L36 + r'\l' * 5, 80),
    'left30':      (L36 + r'\l' * 30, 100),
    'left40':      (L36 + r'\l' * 40, 110),
    'left40right30': (L36 + r'\l' * 40 + r'\r' * 30, 140),
    'overwrite':   (L36 + r'\l' * 20 + 'abc', 110),
    'ins':         (L36 + r'\l' * 20 + r'\i\i\iXY', 120),
    'del':         (L36 + r'\l' * 20 + r'\d\d\d', 110),
    'cl':          (L36 + r'\c' + 'AB', 90),
    'on':          (L36 + r'\w\o\w' + 'AB', 110),
    'shift':       ('AB:;<>?,' + r'\l\l\l' + '!"', 90),
    'sml':         ('AB' + r'\m' + 'CDE' + r'\m' + 'FG', 90),
    'smlleft':     ('AB' + r'\m' + 'CDE' + r'\l\l' + 'XY', 100),
    'shortleft':  (SHORT + r'\n' + r'\w' * 8 + r'\l\l', 160),
    'shortright': (SHORT + r'\n' + r'\w' * 8 + r'\r\r', 160),
    'playleft':   (ASG + r'\n' + r'\w' * 8 + r'\l', 200),
    'playleft3':  (ASG + r'\n' + r'\w' * 8 + r'\l\l\l', 200),
    'playright':  (ASG + r'\n' + r'\w' * 8 + r'\r', 200),
    'playright3': (ASG + r'\n' + r'\w' * 8 + r'\r\r\r', 200),
    'playedit':   (ASG + r'\n' + r'\w' * 8 + r'\l\l\l\l' + r'\d' + '7', 200),
}

DUMPS = ['0x7A08,0x1A', '0x787B,3']


def font():
    rom = open(ROM, 'rb').read()
    glyphs = {}
    for c in range(0x20, 0x80):
        o = 0xFCA0 + (c - 0x20) * 5 - 0xC000
        glyphs[tuple(rom[o:o + 5])] = chr(c)
    glyphs[(0x40,) * 5] = '_'
    return glyphs


GLYPHS = font()


def decode(rows):
    """--screen rows (2 halves of 7 rows, 13 cells each) -> 26 cells."""
    cells = []
    for h in range(0, len(rows) - 6, 7):
        block = rows[h:h + 7]
        for cell in range(len(block[0]) // 6):
            cols = []
            for x in range(cell * 6, cell * 6 + 5):
                cols.append(sum(1 << y for y in range(7) if block[y][x] == '#'))
            if not any(cols):
                cells.append(' ')
            else:
                cells.append(GLYPHS.get(tuple(cols), '?'))
    return ''.join(cells)


def run(prefix, keys, mcycles):
    cmd = [SAIL, '--headless', '--ce155', '--load', '0x3800,' + IMAGE,
           '--max-cycles', str(mcycles * 1000000), '--screen',
           '--type', prefix + keys]
    for d in DUMPS:
        cmd += ['--dump', d]
    cmd += ['-b', '0xC000,' + ROM]
    r = subprocess.run(cmd, capture_output=True, text=True)
    out = r.stdout + r.stderr
    rows, dumps = [], {}
    for line in out.splitlines():
        if line and set(line) <= set('#.'):
            rows.append(line)
        elif line[4:6] == 'H:':            # 16 bytes a line
            addr = int(line[:4], 16)
            data = bytes(int(b, 16) for b in line[6:].split())
            for start in dumps:
                if start + len(dumps[start]) == addr:
                    dumps[start] += data
                    break
            else:
                dumps[addr] = data
    if len(rows) < 14 or 0x7A08 not in dumps or 0x787B not in dumps:
        raise SystemExit('no screen or dump from Sail: ' + ' '.join(cmd))
    lcd = decode(rows)
    disp = dumps.get(0x7A08, b'')
    cur = dumps.get(0x787B, b'\0\0\0')
    return lcd, disp, cur[0], cur[1] & 1, cur[2]


def state(r):
    lcd, disp, cell, blink, under = r
    col = cell - 0x08
    if 0 <= col < len(lcd):
        lcd = lcd[:col] + '|' + lcd[col + 1:]  # mask the cursor cell
    return lcd, disp, cell, blink, under


def check(name):
    keys, mc = CASES[name]
    b = run(BASIC, keys, mc)
    f = run(FORTH, keys, mc + 40)
    return name, b, f, state(b) == state(f)


def main(argv):
    verbose = '-v' in argv
    names = [a for a in argv if a != '-v'] or list(CASES)
    bad = 0
    with ThreadPoolExecutor(os.cpu_count() or 4) as ex:
        for name, b, f, same in ex.map(check, names):
            print('%-4s %-14s [%s]' % ('PASS' if same else 'FAIL', name, b[0]))
            if not same or verbose:
                for who, r in (('BASIC', b), ('Forth', f)):
                    lcd, disp, cell, blink, under = r
                    print('       %-5s [%s] 7A08=%s cell=%02X blink=%d under=%02X'
                          % (who, lcd, disp.hex(), cell, blink, under))
            bad += not same
    print('%d of %d cases differ' % (bad, len(names)))
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
