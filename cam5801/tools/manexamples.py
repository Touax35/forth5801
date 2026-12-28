#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
"""Run the examples of the manual on ucsim.

Usage: manexamples.py SIM IMAGE PAGE.md [--write]

An example is a fenced block with no language whose first line starts with
"> ". The lines with "> " are typed, the other lines are what Forth
prints. Each block runs in a new system. Without --write, a block whose
output differs is an error. With --write, the page gets the real output.
"""
import os
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
BLOCK = re.compile(r"^```\n(> .*?)^```$", re.M | re.S)


def run(sim, image, block):
    typed = [l[2:] for l in block.split("\n") if l.startswith("> ")]
    with tempfile.NamedTemporaryFile("w", suffix=".fth") as f:
        f.write("\n".join(typed) + "\n")
        f.flush()
        text = subprocess.run(
            [os.path.join(HERE, "runforth.sh"), sim, image, f.name],
            capture_output=True, text=True, check=True).stdout
    result, pos = [], 0
    for n, line in enumerate(typed):
        start = text.index(line, pos) + len(line)
        end = len(text)
        if n + 1 < len(typed):
            end = text.index(typed[n + 1], start)
        out = re.sub(r"(^|\n)ok ?$", "", text[start:end].rstrip(" ")).strip()
        result.append("> " + line)
        if out:
            result.extend(l.rstrip() for l in out.split("\n"))
        pos = end
    return "\n".join(result) + "\n"


def main():
    args = [a for a in sys.argv[1:] if a != "--write"]
    if len(args) != 3:
        sys.exit(__doc__)
    sim, image, page = args
    with open(page, encoding="utf-8") as f:
        text = f.read()
    blocks = [m.group(1) for m in BLOCK.finditer(text)]
    with ThreadPoolExecutor(os.cpu_count()) as pool:
        real = list(pool.map(lambda b: run(sim, image, b), blocks))
    bad = [(a, b) for a, b in zip(blocks, real) if a != b]
    if "--write" in sys.argv:
        new = iter(real)
        with open(page, "w", encoding="utf-8") as f:
            f.write(BLOCK.sub(lambda m: "```\n" + next(new) + "```", text))
        print("%d examples written" % len(blocks))
    else:
        for old, got in bad:
            print("--- expected\n%s--- got\n%s" % (old, got))
        print("%d examples, %d differ" % (len(blocks), len(bad)))
        sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
