# Application manual

SPDX-License-Identifier: GPL-3.0-or-later
Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)

This page is for a program or a design that uses the images or the tools of `forth5801`.

## Run the Forth system from a script

`cam5801/tools/runforth.sh SIM IMAGE INPUT` runs a Forth source file and prints only the output of Forth. `TIMEOUT` sets the limit in seconds. With `STATS=file`, the script writes the instruction and clock counts to that file.

## Build a program into an image

`camel58px` interprets source text at 8000H at `COLD`. The first two bytes are the length of the text, high byte first. Each line ends with LF.

To compile ahead of time, compile on `camel58pxb` in the simulator and copy the new part of the dictionary. Its kernel is byte for byte the kernel of `camel58px`. `forthsh/tools/pc1500img.py` does this and shows which variables you must set.

## Users in the workspace

| User | Uses |
|---|---|
| `lhconf` | `cam5801/tools/ihx2bin.py` (Intel HEX to raw binary, gaps filled with FFH) |
| `nano1500` | `camel58px.bin` in the extended RAM of the board, tested with `make nanotest` |

A change of `ihx2bin.py` or of the start address of `camel58px` must be checked in those repositories.
