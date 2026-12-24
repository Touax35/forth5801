# Design

SPDX-License-Identifier: GPL-3.0-or-later
Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)

## Parts

| Part | Content | Needs |
|---|---|---|
| `cam5801` | The Forth kernel: primitives in LH5801 assembly, high-level words as threaded code, one terminal layer for each target | `sdcc-pc1500`, `ucsim5801` |
| `forthsh` | A shell and block editor in Forth, and the tools that build its PC-1500 image | `cam5801`, `ucsim5801` |

`sail5801` runs the images on the real PC-1500 ROM. The ROM is in `lhconf/rom`.

## Decisions in the kernel

[cam5801/doc/explanation.md](../../cam5801/doc/explanation.md) gives the reasons for the register use, the cell order, the flags, the loops, `FIND`, the LCD terminal and the use of the ROM.

## Decisions in the shell

[forthsh/RATIONALE.md](../../forthsh/RATIONALE.md) gives the reasons for the user interface. [forthsh/PLAN.md](../../forthsh/PLAN.md) gives the layout constants.

## How the shell image is built

The PC-1500 is slow, so the shell is compiled at build time:

1. `cam5801` builds `camel58px` for the PC-1500 and `camel58pxb`, the same kernel on a fake ROM.
2. `forthsh/tools/pc1500img.py` compiles the sources on `camel58pxb` in `ucsim_lh5801`.
3. The tool writes the kernel as assembled and the compiled dictionary into `forthsh.img`.

This works only when the two kernels are equal byte for byte. The tool checks that, and it stops when they differ. A reserved area (`.ds`) is a gap in the Intel HEX file, so both readers of that file must fill a gap with the same value, FFH.

The tool accepts a source line only when the LCD then shows the `>` prompt alone.
