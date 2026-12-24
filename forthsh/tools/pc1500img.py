#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
"""Build the forthsh image for the PC-1500 (cam5801 camel58px, Sail --xram).

forthsh is compiled once, at build time, on ucsim: camel58pxb is the
camel58px kernel on a fake ROM (simif at A000H), so a dictionary compiled
on it runs on camel58px. The tool

  1. packs the sources in load order (tools/bundle.sh, with src/pc1500.fs
     right after constants.fs), without comments, blank lines and extra
     spaces, to speed up the compile;
  2. runs ucsim on camel58pxb with that text as keyboard input, then dumps
     the RAM;
  3. writes IMAGE: the camel58px kernel (0000H..ENDDICT) as assembled, with
     DP and LATEST in UINIT set to the end of the compile, followed by the
     compiled dictionary (ENDDICT..HERE). COLD then starts with forthsh in
     the dictionary;
  4. writes BOOT, the AUTOLOAD text for 8000H (length cell, then lines):
     "0 MORE ! FORTH-SHELL", which camel58px's COLD interprets.

Usage: pc1500img.py CAMEL_DIR UCSIM IMAGE BOOT
Load IMAGE at 0000H and BOOT at 8000H, then CALL &0 from BASIC.
"""

import re
import subprocess
import sys
import tempfile
from pathlib import Path

ORDER = ["constants", "pc1500", "catch", "blocks", "line26", "vp-core",
         "vp-show", "vp-edit", "vp-nav", "vp-keys", "shell", "capture"]
BOOT_LINE = "0 MORE ! FORTH-SHELL"
EM = 0x7000                 # camel58px.asm
UAREA = EM - 0x200          # user area: DP at +8, LATEST at +14
TIB = EM - 0x280            # the dictionary must stay below


STRINGS = {'S"', '."', 'ABORT"', 'C"', '.('}
TAKES_WORD = {"[CHAR]", "CHAR", "'", "[']", "POSTPONE", ":", "CREATE",
              "VARIABLE", "CONSTANT"}


def strip_line(line):
    """The words of line without comments, separated by one space."""
    out, i, n = [], 0, len(line)
    take = False
    while True:
        while i < n and line[i] in " \t":
            i += 1
        if i >= n:
            break
        j = i
        while j < n and line[j] not in " \t":
            j += 1
        word = line[i:j]
        if take:                    # name or character: as it is
            out.append(word)
            take = False
            i = j
        elif word == "\\":
            break
        elif word == "(":
            k = line.find(")", j)
            i = n if k < 0 else k + 1
        elif word in STRINGS:
            close = ")" if word == ".(" else '"'
            k = line.find(close, j + 1)
            k = n if k < 0 else k + 1
            out.append(line[i:k])
            i = k
        else:
            out.append(word)
            take = word.upper() in TAKES_WORD
            i = j
    return " ".join(out)


def pack(root):
    # No "more" pause while compiling: on the fake ROM a pause takes the
    # next character of the input.
    lines = ["0 MORE !"]
    for name in ORDER:
        text = (root / "src" / f"{name}.fs").read_text(encoding="ascii")
        for line in text.splitlines():
            line = strip_line(line)
            if line:
                lines.append(line)
    return "\n".join(lines) + "\n"


def symbols(path):
    """name -> value from an sdas .sym file."""
    syms = {}
    for m in re.finditer(r"\b([A-Za-z_.$][\w.$]*)\s*=?\s+([0-9A-F]{4})\s+R\b",
                         path.read_text()):
        syms[m.group(1)] = int(m.group(2), 16)
    return syms


def ihx_bytes(path, size):
    """The first size bytes of an Intel hex image (FFH where it has none,
    as cam5801's ihx2bin.py fills the .bin)."""
    mem = bytearray(b"\xff" * size)
    for line in path.read_text().splitlines():
        if line.startswith(":") and line[7:9] == "00":
            n, addr = int(line[1:3], 16), int(line[3:7], 16)
            for i in range(n):
                if addr + i < size:
                    mem[addr + i] = int(line[9 + 2 * i:11 + 2 * i], 16)
    return mem


def compile_on_ucsim(ucsim, ihx, text):
    """Feed text to camel58pxb; return (64 KB memory, transcript)."""
    with tempfile.TemporaryDirectory() as tmp:
        fin = Path(tmp) / "in.fth"
        fin.write_text(text)
        cmd = Path(tmp) / "run.cmd"
        cmd.write_text(
            "set hw simif rom 0xA000\n"
            f'set hw simif fin "{fin}"\n'
            "reset\ngo\n"
            f"dump /h rom 0x0000 0x{EM - 1:04x}\n"
            "quit\n")
        out = subprocess.run(
            [ucsim, "-q", "-R", "0", "-e", f'exec "{cmd}"', str(ihx)],
            stdin=subprocess.DEVNULL, capture_output=True, text=True,
            errors="replace", timeout=1800).stdout
    mem = bytearray(0x10000)
    for m in re.finditer(r"^0x([0-9a-f]{4})((?: [0-9a-f]{2})+)", out, re.M):
        addr = int(m.group(1), 16)
        for i, b in enumerate(m.group(2).split()):
            mem[addr + i] = int(b, 16)
    return mem, out


def check(text, out):
    """Input lines that printed something.

    The fake ROM prints the LCD ([...]) each time Forth waits after ENTER,
    so there is one LCD line per input line. As in the RUN mode of BASIC,
    there is no "ok": a line without output leaves only the ">" prompt, also
    inside a definition. Anything else is an error ("word?", "ERR-COMP").
    """
    lines = text.splitlines()
    lcds = [l[1:27].rstrip() for l in out.splitlines() if l.startswith("[")]
    if len(lcds) != len(lines):
        return [("(input ended early)", lcds[-1] if lcds else "")]
    return [(line, lcd) for line, lcd in zip(lines, lcds) if lcd != ">"]


def main():
    if len(sys.argv) != 5:
        sys.exit(__doc__)
    camel, ucsim, image, boot = (Path(a) for a in sys.argv[1:])
    root = Path(__file__).resolve().parent.parent

    syms = symbols(camel / "camel58px.sym")
    enddict, uinit = syms["ENDDICT"], syms["UINIT"]
    kernel = bytearray((camel / "camel58px.bin").read_bytes())
    if len(kernel) != enddict:
        sys.exit(f"pc1500img: camel58px.bin is {len(kernel)} bytes, ENDDICT {enddict:04X}H")

    if ihx_bytes(camel / "camel58pxb.ihx", enddict) != kernel:
        sys.exit("pc1500img: camel58pxb kernel differs from camel58px")
    # The run changes the kernel's own variables (COL, ENTRYS, ...): the
    # image takes the kernel as assembled and only the dictionary from RAM.
    text = pack(root)
    mem, out = compile_on_ucsim(ucsim, camel / "camel58pxb.ihx", text)
    log = image.with_suffix(".log")         # the LCD lines of the compile
    log.write_text("\n".join(l for l in out.splitlines() if l.startswith("[")) + "\n")
    here = mem[UAREA + 8] << 8 | mem[UAREA + 9]
    latest = mem[UAREA + 14] << 8 | mem[UAREA + 15]
    errors = check(text, out)
    if errors or not enddict < latest < here < TIB:
        for line, lcd in errors[:5]:
            sys.stderr.write(f"  {line}\n  LCD [{lcd}]\n")
        sys.exit(f"pc1500img: compile failed, see {log} "
                 f"(HERE {here:04X}H, LATEST {latest:04X}H)")

    # UINIT: SJP DOCREATE (3 bytes), then reserved >IN BASE STATE DP
    # SOURCE(2) LATEST HP, one cell each, high byte first
    kernel[uinit + 3 + 8:uinit + 3 + 10] = here.to_bytes(2, "big")
    kernel[uinit + 3 + 14:uinit + 3 + 16] = latest.to_bytes(2, "big")
    image.write_bytes(bytes(kernel) + bytes(mem[enddict:here]))
    text = (BOOT_LINE + "\n").encode("ascii")
    boot.write_bytes(len(text).to_bytes(2, "big") + text)
    print(f"{image}: {here} bytes at 0000H (dictionary {enddict:04X}H-{here - 1:04X}H, "
          f"{TIB - here} bytes free); {boot}: at 8000H")


if __name__ == "__main__":
    main()
