# Test plan

SPDX-License-Identifier: GPL-3.0-or-later
Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)

## Tests

| Command | Runs | Checks |
|---|---|---|
| `make -C cam5801 quick` | ucsim | Smoke thread, interpreter transcript, PC-1500 layer on a fake ROM, `AUTOLOAD`, the cases of `tests/cases/` |
| `make -C cam5801 test` | ucsim and Sail | All of `quick`, the cases of `tests/sail/`, random arithmetic, Hayes core test. It fails when the Sail emulator is not built |
| `make -C cam5801 sailtest` | Sail | The cases of `tests/sail/` on the real ROM |
| `make -C forthsh test-pc1500` | ucsim | The shell image on a fake ROM |
| `python3 -m unittest discover tests` in `forthsh` | Python | The shell and the editor on a model of CamelForth/Z80 |

`make -C cam5801 nanotest` runs the Sail cases on the Tang Nano 20K board. It needs the board and is not part of a normal run.

## Not covered

- A real PC-1500.
- The line editor against BASIC: `cam5801/tools/cmp_editor.py` is run by hand.
- `forthsh` on the real ROM: run by hand with `make sail`.
- The unit tests of the shell use a model of the Z80 kernel, not the LH5801 kernel. Only `test-pc1500` runs the shell on the LH5801 kernel.
