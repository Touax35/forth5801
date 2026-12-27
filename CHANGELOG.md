# Changelog

## Unreleased

This is the first release. There is no tag yet.

### Forth system

- CamelForth/80 v1.2 ported to the LH5801, with a build for the simulator and builds for the PC-1500.
- On the PC-1500, `ACCEPT` is the line editor of BASIC. There is no `ok`: the output of a line stays on the LCD until you type the next one.
- `EXITKEYS`, `ENDKEY` and `RESULT` let a program end `ACCEPT` with other keys than ENTER, and tell it where the result starts on the LCD.
- Each line of output stays on the LCD until ENTER when more output follows, as with `PRINT` in BASIC. Before, lines were joined with a space, and only a full line waited, for any key. `0 MORE !` turns the waiting off.
- ON stops a program whose output waits for ENTER. `ONBREAK` holds the word that runs then, `BREAK` by default.
- `LCD-LINE` gives the text of the LCD line.
- Errors `ERR-COMP` (a compiling word outside a definition) and `ERR-EMTY` (empty stack).

### Shell

- The RUN line uses `ACCEPT`, so a line is typed with the line editor of the PC-1500 ROM. The stack shows with the output of the last line, until you type. ◀ and ▶ replace ↑ to bring back the last line.
- The output of a program shows while it runs, and each line waits for ENTER. Before, the shell showed only the last 18 characters.
- RUN line and block editor. Command letters are upper case.
- Fixed the PC-1500 build for the current kernel.
- `tools/bundle.sh` runs on macOS and Linux again, and `forthsh.fs` agrees with `src/`.

### Tests

- One file for each case in `cam5801/tests/cases/`, and cases on the real ROM in `tests/sail/`.
- `make test` fails when the Sail emulator is not built. Before, it skipped those cases.
- `forthsh/tools/pc1500run.py` loads the whole fake ROM, with the stand-in for the BASIC loop.
- Run history with `tools/history.py`.

### Documents

- Say that the build tools are not public yet.
- Corrected the PC-1500 display after ENTER, the memory map example, two tips of the shell guide and the lists of tests and tools.
