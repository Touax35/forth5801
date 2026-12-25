# forth5801

Forth for the Sharp LH5801, the CPU of the Sharp PC-1500.

| Directory | What it is |
|---|---|
| `cam5801` | CamelForth 1.2 ported to the LH5801. It runs in the `ucsim_lh5801` simulator and on the PC-1500 ROM in the Sail emulator. |
| `forthsh` | A shell for Forth programs, with Python tests |

The two directories use the tools of the sibling repositories: `sdcc-pc1500` (assembler and linker), `ucsim5801` (simulator) and `sail5801` (the PC-1500 emulator). Keep all repositories side by side. These three repositories are not public yet, so you cannot build `forth5801` without access to them. See [PREREQUISITES.md](PREREQUISITES.md).

## Quick start

```bash
cd cam5801
make quick        # build and run the smoke, sanity and PC-1500 tests (about 30 seconds)
make console      # type Forth in your terminal. BYE leaves
make sail         # run on the PC-1500 ROM in the emulator. Push ON, then DEL, then type CALL &3800
```

## Documentation

| Topic | File |
|---|---|
| Overview, status, quick start, licence | [cam5801/README.lh5801.md](cam5801/README.lh5801.md) |
| Tutorial | [cam5801/doc/tutorial.md](cam5801/doc/tutorial.md) |
| How to | [cam5801/doc/howto.md](cam5801/doc/howto.md) |
| Reference | [cam5801/doc/reference.md](cam5801/doc/reference.md) |
| Design | [cam5801/doc/explanation.md](cam5801/doc/explanation.md) |
| The shell | [forthsh/README.md](forthsh/README.md) |
| Project documents (requirements, tests, maintenance) | [doc/project/README.md](doc/project/README.md) |
| Programs to install | [PREREQUISITES.md](PREREQUISITES.md) |

The licence is GPL-3.0-or-later ([LICENSE](LICENSE)). CamelForth is Copyright 1994, 1995 Bradford J. Rodriguez.
