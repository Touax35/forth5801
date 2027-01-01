#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
"""Run Forth cases on the real PC-1500 ROM in the Sail emulator, headless.

Each case is tests/sail/NAME.keys and NAME.expected.  The emulator starts
cold, runs NEW, starts CamelForth with CALL &3800, types the keys of the
case, runs a fixed number of cycles and prints the LCD.  The decoded LCD
text (26 characters) must equal NAME.expected.

NAME.keys: lines that start with '#' are directives, the others are keys
in the --type notation of sail5801 (\\n is ENTER, \\w waits).
  # cycles N      millions of CPU cycles to run (default 150)
  # xram          the case starts in BASIC (ON, DEL, no NEW) with camel58px.bin
                  at 0000H in the extended RAM, and starts Forth itself
  The key lines are joined without a newline: write \\n where ENTER is meant.

Usage: tools/sailtest.py [-v] [--record] [--nano [--dir D]] [case ...]
                                                        (from forth5801/cam5801)
  --record  write NAME.expected from the screen (read it before you commit)
  --nano    run the same cases on the Tang Nano 20K board instead of Sail,
            through kvm1500d.py (nano.sh or kvm1500d.py must run, control.sock
            in --dir, default ../../nano1500/build/run).  The expected files are
            those of Sail.  The board needs a bitstream with camel58px.bin in
            its extended RAM (nano1500/README.md, "Firmware bitstream with a
            program in the RAM").  Each case presses ALL RESET, so the BASIC
            program in the board is lost.  A case takes about 20 s.
Output: one "PASS target name" or "FAIL target name" line each.
It needs sail5801 built (make build in sail5801), camel58pc.bin (make pc1500)
and camel58px.bin (make pc1500x).
"""
import glob
import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cmp_editor as ce                     # decode(), ROM, SAIL, IMAGE

CASES = os.path.join(os.path.dirname(HERE), 'tests', 'sail')
# NEW, not NEW0: NEW0 clears the RAM that holds Forth.  0 MORE ! so that
# no wait for ENTER takes a key of the case.
BOOT = ce.FORTH


XIMAGE = os.path.join(os.path.dirname(HERE), 'camel58px.bin')
XBOOT = r'\w\o\w\d\w'              # cold start to the BASIC prompt, no NEW


def load(name):
    cycles, keys, xram = 150, '', False
    for line in open(os.path.join(CASES, name + '.keys')):
        line = line.rstrip('\n')
        if line.startswith('#'):
            w = line[1:].split()
            if w[:1] == ['cycles']:
                cycles = int(w[1])
            elif w == ['xram']:
                xram = True
        else:
            keys += line
    return keys, cycles, xram


def screen(keys, cycles, xram):
    if xram:
        setup = ['--xram', '--load', '0,' + XIMAGE]
        keys = XBOOT + keys
    else:
        setup = ['--ce155', '--load', '0x3800,' + ce.IMAGE]
        keys = BOOT + keys
    cmd = [ce.SAIL, '--headless', *setup,
           '--max-cycles', str(cycles * 1000000), '--screen',
           '--type', keys, '-b', '0xC000,' + ce.ROM]
    r = subprocess.run(cmd, capture_output=True, text=True)
    rows = [l for l in (r.stdout + r.stderr).splitlines()
            if l and set(l) <= set('#.')]
    if len(rows) < 14:
        raise SystemExit('no screen from Sail: ' + ' '.join(cmd))
    return ce.decode(rows)


# ---- the Tang Nano 20K board, through the control socket of kvm1500d.py ----

NANO_DIR = os.path.join(os.path.dirname(HERE), '..', '..', 'nano1500', 'build', 'run')
# No NEW: the system RAM of the board is 0 after power-up, so NEW would write
# its end mark (FFH) to 0000H, on Forth.
NANO_START = r'\o\d\w' + r'CALL &0\n\w\w\w\w'
NANO_BOOT = r'0 MORE !\n\w\w\w'
NANO_XBOOT = r'\o\d\w'                # as XBOOT, after ALL RESET
ESC = {'o': 'ON', 'd': ['SHIFT', 'LEFT'], 'i': ['SHIFT', 'RIGHT'], 'l': 'LEFT',
       'r': 'RIGHT', 'c': 'CL', 'm': 'SML', 'p': 'MODE', 'n': 'ENTER',
       '1': 'F1', '2': 'F2', '3': 'F3', '4': 'F4', '5': 'F5', '6': 'F6'}


class Nano:
    def __init__(self, dirname):
        import socket
        host = os.path.abspath(os.path.join(os.path.dirname(HERE), '..', '..', 'nano1500', 'host'))
        sys.path.insert(0, host)
        import kvm1500proto as P
        import pc1500keys as K
        import pc1500display as D
        self.P, self.D, self.km = P, D, K.KeyMap.load()
        self.s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.s.connect(os.path.join(dirname, 'control.sock'))
        self.s.settimeout(0.2)
        self.buf, self.ram = bytearray(), bytes(P.DISP_RAM)

    def run(self, seconds):
        import time
        end = time.monotonic() + seconds
        while time.monotonic() < end:
            try:
                self.buf.extend(self.s.recv(4096))
            except OSError:
                pass
            for m in self.P.split_daemon_msgs(self.buf):
                if m[0] == 'D':
                    self.ram = m[1][:self.P.DISP_RAM]

    def key(self, c, r, down):
        self.s.sendall(bytes([ord('E'), self.P.key_event(c, r, down)]))

    def tap(self, names, hold=0.06):
        for n in ([names] if isinstance(names, str) else names):
            c, r = self.km.pos(n) if n != 'ON' else self.km.on_pos
            self.key(c, r, True)
            self.run(hold if n != 'ON' else 0.3)
            self.key(c, r, False)
            self.run(0.06)

    def reset(self):
        P = self.P
        self.s.sendall(bytes([ord('W'), 1, P.A_CTRL >> 8, P.A_CTRL & 255, 1, 1]))
        self.run(2.5)

    def type(self, keys):
        i = 0
        while i < len(keys):
            ch = keys[i]
            if ch == '\\':
                e = keys[i + 1]
                i += 2
                if e == 'w':
                    self.run(0.8)
                elif e in ESC:
                    self.tap(ESC[e])
                continue
            i += 1
            for n in self.km.chars.get(ch, []):
                self.tap(n)

    def lcd(self):
        cols = list(self.D.decode(self.ram))
        rows = []
        for half in (0, 78):
            for y in range(7):
                rows.append(''.join('#' if cols[half + x] >> y & 1 else '.'
                                    for x in range(78)))
        return ce.decode(rows)


def nano_one(board, name):
    keys, cycles, xram = load(name)
    board.reset()
    if xram:
        board.type(NANO_XBOOT + keys)
        board.run(1.0)
        return name, board.lcd(), cycles
    board.type(NANO_START)
    if board.lcd().strip() == '>':
        sys.exit('the board shows the BASIC prompt after CALL &0: it does not run a '
                 'bitstream with camel58px.bin in its RAM (see --nano in the header)')
    board.type(NANO_BOOT + keys)
    board.run(1.0)
    return name, board.lcd(), cycles


def one(name):
    keys, cycles, xram = load(name)
    return name, screen(keys, cycles, xram), cycles


def main(argv):
    argv = list(argv)
    verbose = '-v' in argv
    record = '--record' in argv
    nano = '--nano' in argv
    d = NANO_DIR
    if '--dir' in argv:
        i = argv.index('--dir')
        d = argv[i + 1]
        del argv[i:i + 2]
    if nano and record:
        sys.exit('--record writes the expected files from Sail, not from the board')
    names = [a for a in argv if not a.startswith('-')]
    if not names:
        names = sorted(os.path.basename(f)[:-5]
                       for f in glob.glob(os.path.join(CASES, '*.keys')))
    if nano:
        board = Nano(d)
        results = (nano_one(board, n) for n in names)
    else:
        for p in (ce.SAIL, ce.IMAGE, XIMAGE):
            if not os.path.exists(p):
                sys.exit('missing ' + p)
        results = ThreadPoolExecutor(max_workers=os.cpu_count() or 2).map(one, names)
    target = 'nano' if nano else 'sail'
    bad = 0
    for name, lcd, cycles in results:
        exp = os.path.join(CASES, name + '.expected')
        if record:
            open(exp, 'w').write(lcd + '\n')
            print('recorded %s: |%s|' % (name, lcd))
            continue
        want = open(exp).read().rstrip('\n') if os.path.exists(exp) else None
        if lcd == want:
            print('PASS  %s %s' % (target, name))
        else:
            bad += 1
            print('FAIL  %s %s' % (target, name))
            print('  want |%s|\n  got  |%s|' % (want, lcd))
        if verbose:
            print('  |%s|' % lcd)
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
