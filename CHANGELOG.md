# Changelog

## Unreleased

This is the first release. There is no tag yet.

### Forth system

- CamelForth/80 v1.2 ported to the LH5801, with a build for the simulator and builds for the PC-1500.
- On the PC-1500, `ACCEPT` is the line editor of BASIC. There is no `ok`: the output of a line stays on the LCD until you type the next one.
- Errors `ERR-COMP` (a compiling word outside a definition) and `ERR-EMTY` (empty stack).

### Shell

- RUN line and block editor. Command letters are upper case.
- Fixed the PC-1500 build for the current kernel.
- `tools/bundle.sh` runs on macOS and Linux again, and `forthsh.fs` agrees with `src/`.

### Tests

- One file for each case in `cam5801/tests/cases/`, and cases on the real ROM in `tests/sail/`.
- `make test` fails when the Sail emulator is not built. Before, it skipped those cases.
- Run history with `tools/history.py`.
