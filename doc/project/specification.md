# Specification

SPDX-License-Identifier: GPL-3.0-or-later
Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)

This document gives the external behavior of `forth5801`. The details are in [cam5801/doc/reference.md](../../cam5801/doc/reference.md) and are not copied here.

## Images

| Image | Make command | Load at | Start | Memory needed |
|---|---|---|---|---|
| `camel58.ihx` | `make` in `cam5801` | 1000H | reset, in `ucsim_lh5801` | 64 KB simulator |
| `camel58c.ihx` | `make` | 1000H | `make console` | 64 KB simulator |
| `camel58pc.bin` | `make pc1500` | 3800H | `CALL &3800` from BASIC | CE-155 8 KB module |
| `camel58px.bin` | `make pc1500x` | 0000H | `CALL &0` from BASIC | Extended RAM of the Sail emulator (`--xram`) |
| `forthsh.img`, `forthsh.boot` | `make image` in `forthsh` | 0000H, 8000H | `CALL &0` from BASIC | Extended RAM of the Sail emulator |

The extended RAM is a development option of the emulator. No PC-1500 module gives that memory.

## Language

The cells have 16 bits, high byte first. Words are case-sensitive and the standard words are upper case. An input line has at most 124 characters in the simulator and 80 in the PC-1500 build. The kernel has single-cell numbers only. The [glossary](../../cam5801/doc/reference.md#glossary) lists every word.

## Interfaces

| Interface | Description |
|---|---|
| simif | Simulator terminal. One byte at 8000H (A000H for `camel58pxb`) |
| PC-1500 ROM | Keyboard, LCD and line editor routines, see [the reference](../../cam5801/doc/reference.md#pc-1500-keyboard-and-display) |
| `AUTOLOAD` | `camel58px` only: a length cell at 8000H, then source text with LF line ends |
| Shell keys | [forthsh/README.md](../../forthsh/README.md) |

## Limits

- The kernel does not check for every stack overflow. See [Memory map](../../cam5801/doc/reference.md#memory-map).
- The shell keeps its blocks in a RAM disk. They are lost at power-off.
- Nothing has run on a real PC-1500.
