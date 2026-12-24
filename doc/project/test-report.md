# Test report

SPDX-License-Identifier: GPL-3.0-or-later
Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)

## Run of 2026-12-24

The run uses the files of commit 54dd4fa (without this report) on macOS 27.2 (Apple silicon). It starts from the files that git can commit, with no build output. `sail5801` was built from its work tree on top of commit 0ad349b.

| Command in `forth5801` | Result | Detail |
|---|---|---|
| `make -C cam5801 test` | pass | 15 tests: smoke, sanity, PC-1500 layer, autoload, 5 cases, 4 Sail cases, arithmetic, Hayes core. About 7 minutes |
| `make -C cam5801 sailtest` | pass | 4 cases on the real ROM, about 3 minutes |
| `make -C forthsh test-pc1500` | pass | `forthsh.img` 26507 bytes, 1525 bytes free |
| `python3 -m unittest discover tests` in `forthsh` | pass | 42 tests |
| `make -C cam5801 size` | | 6009 bytes |
| `make -C cam5801 console` | pass | `3 4 + .` gives 7, `BYE` leaves |
| `tools/runtests.sh` with no Sail emulator | pass | It reports the `sail` test as failed, as it must |

`sdcc-pc1500` and `ucsim5801` were not built again from a clean tree for this run.

After that run, the SPDX and copyright lines that we had added to the four CamelForth files were removed. The images built from them are byte for byte the same.

## Checked by hand on the same day

The shell image ran on the real PC-1500 ROM in the Sail emulator: it showed the RUN line, computed `2 3 + .`, defined and ran a word, and reported an unknown word. A source line with an unknown word stopped the build of the image.

## Not tested

- A real PC-1500 and the Tang Nano 20K board (`make nanotest`).
- `cam5801/tools/cmp_editor.py`, the comparison of the line editor with BASIC.
- The performance numbers of the reference.

[requirements.md](requirements.md) names the evidence for each requirement.
