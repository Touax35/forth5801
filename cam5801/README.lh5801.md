# CamelForth/5801: CamelForth for the Sharp LH5801

**What it is.** A port of Brad Rodriguez's **CamelForth/80 v1.2** (an ANS Forth for the Z80 under CP/M) to the **Sharp LH5801**, the CPU of the Sharp PC-1500.

- It is a direct-threaded Forth with 16-bit big-endian cells: 216 words in the simulator build, 229 in the PC-1500 build.
- The simulator kernel is 6009 bytes and leaves about 22 KB free for your own definitions. The PC-1500 kernel is 8027 bytes and leaves 1573 bytes with a CE-155.
- It is assembled with the project's `sdaslh5801`, using only instructions from the Sharp manual.
- It runs on the project's `ucsim_lh5801` simulator, with console I/O through the simulator.
- There is also a PC-1500 build (`make pc1500`): the keyboard and the 26-character LCD are driven through the system ROM (`KEY`, `EMIT`, `TYPE`, `PAGE`, `AT-XY`, `LCD-COL`, `POWER-OFF`, `CARET`, and `SYSCALL` for any other ROM routine), `ACCEPT` is the line editor of BASIC (the same cursor, keys and scrolling), it starts with `CALL &3800` (CE-155 RAM needed), and `BYE` returns to BASIC. It is tested on ucsim against a fake ROM, and runs on the real ROM in the project's Sail PC-1500 emulator (`make sail`). Not yet on real hardware.

**Status.**

- It passes the Hayes ANS core-word test suite with 0 errors.
- It passes 756 randomized arithmetic checks against a Python oracle.
- The PC-1500 keyboard and display layer passes its tests on a fake ROM that follows the manual's routine contracts.
- It runs on the real PC-1500 ROM in the project's Sail emulator (`make sail`): `CALL &3800`, words, `BYE` back to BASIC.
- It has not run on PockEmul or a real PC-1500 yet.

## Quick start

You need the project toolchain (`sdaslh5801` and `sdld` in `sdcc-pc1500/sdcc/bin/`, `ucsim_lh5801` in `ucsim5801/build/src/sims/lh5801.src/`, all built. The Makefile has their paths in `AS`, `LD` and `SIM`) and `python3`.

```sh
cd forth5801/cam5801
make manual             # the PDF manual, camel58-manual.pdf (needs XeLaTeX)
make                    # build camel58.ihx (batch) and camel58c.ihx (console)
make console            # interactive Forth in your terminal; type BYE to leave
make run IN=prog.fth    # run a Forth file and print the transcript
make pc1500             # PC-1500 image: camel58pc.bin, load at 3800H, CALL &3800
make sail               # PC-1500 image on the real ROM in the Sail emulator (CE-155)
make quick              # smoke, sanity, PC-1500 I/O, autoload and case tests (~30 s)
make test               # full suite incl. Sail and Hayes core tests (~10 min)
```

```
LH5801 CamelForth v1.2 (2026)
: SQUARE DUP * ;
ok 7 SQUARE . 49
ok
```

Words are upper case, and input lines are limited to 124 characters.

## Documentation

| Document | Read it to… |
|---|---|
| [Manual](doc/manual/README.md) | Read everything as one book (`make manual`) |
| [Tutorial](doc/tutorial.md) | Build, start, type your first words, run a file, run the tests, try the PC-1500 build on the simulator |
| [How-to guides](doc/howto.md) | Run scripts, use the console, run Forth on a PC-1500, call PC-1500 ROM routines from Forth, add words in Forth or assembly, change the memory map, debug in ucsim, maintain the tests |
| [Reference](doc/reference.md) | Files, make targets, images, registers, memory maps (ucsim and PC-1500), user variables, simif, PC-1500 ROM routines, key codes, `SYSCALL`, limits, changes from v1.2, tests, performance, **glossary of every word** |
| [PC-1500 line editor](doc/pc1500-editor.md) | See how the BASIC line editor of the ROM works and how `ACCEPT` uses it, with the ROM addresses |
| [Explanation](doc/explanation.md) | Why S is the return stack, why the top of stack lives in memory, why cells are big-endian, flags, DO-loops, DOES>, FIND, the two v1.2 bugs fixed, batch and interactive I/O, the one-line LCD terminal, `TYPE` and `SYSCALL` on the ROM, what is still open on the PC-1500 |

## Origin and license

The original Z80 distribution is kept unchanged in this directory (`camel80*.azm`, `cameltst.azm`, `readme.z80`, `glosshi.txt`, `glosslo.txt`).

CamelForth is Copyright 1994, 1995 Bradford J. Rodriguez and is distributed under the GNU GPL, version 3 or later (`copying`). The port is distributed under the same license. The Hayes test files in `tests/hayes/` are (C) 1995 Johns Hopkins University / APL and may be distributed freely with their notice.
