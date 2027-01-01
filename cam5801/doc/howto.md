# How-to guides: CamelForth/5801

Each section solves one task. Commands run from `forth5801/cam5801/`. If you have never used the system, start with the [tutorial](tutorial.md).

- [Run a Forth program from a file](#run-a-forth-program-from-a-file)
- [Use Forth interactively](#use-forth-interactively)
- [Write Forth source that loads cleanly](#write-forth-source-that-loads-cleanly)
- [Add a high-level word to the kernel](#add-a-high-level-word-to-the-kernel)
- [Add a code word (assembly primitive)](#add-a-code-word-assembly-primitive)
- [Run Forth on a PC-1500](#run-forth-on-a-pc-1500)
- [Call a PC-1500 ROM routine from Forth](#call-a-pc-1500-rom-routine-from-forth)
- [Change the memory map](#change-the-memory-map)
- [Debug the kernel in ucsim](#debug-the-kernel-in-ucsim)
- [Run, extend and refresh the tests](#run-extend-and-refresh-the-tests)
- [Use the converter again](#use-the-converter-again)

---

## Run a Forth program from a file

```sh
make run IN=path/to/prog.fth
```

- **Output.** What Forth prints is written to stdout: the banner, then each input line echoed, followed by its output and `ok`. The simulator's own messages are filtered out.
- **End of file.** When the input ends, `KEY` runs `BYE` and the run stops.
- **Long runs.** A run that is still going after `TIMEOUT` seconds (default 60) is killed, and `*** TIMEOUT` is printed after the partial output:

  ```sh
  TIMEOUT=600 make run IN=big.fth
  ```

- **Calling the runner directly.** You can call the runner without make, for example from another directory:

  ```sh
  tools/runforth.sh ../../ucsim5801/build/src/sims/lh5801.src/ucsim_lh5801 camel58.ihx prog.fth > transcript.txt
  ```

## Use Forth interactively

```sh
make console
```

- **Typing.** Type Forth and press Enter. `ACCEPT` echoes what you type, so terminal echo is switched off for the session. Backspace works before Enter, because the terminal edits the line.
- **Leaving.** Type `BYE`. Ctrl-C also works, and the terminal settings are restored either way.
- **Using another input.** Set `CONSOLE_TTY` to read from something other than `/dev/tty`, for example a named pipe that another program writes to:

  ```sh
  mkfifo /tmp/forth.in
  CONSOLE_TTY=/tmp/forth.in make console      # in one shell
  echo '1 2 + .' > /tmp/forth.in              # in another
  ```

**You cannot load a file and then keep typing in the same session.** The console reads only from its terminal. Paste the file's contents into the console instead, keeping each line to 124 characters or fewer.

## Write Forth source that loads cleanly

- **Case.** Use UPPER CASE for every standard word.
- **Line length.** Keep lines to **124 characters or fewer** (`TIBSIZE`). Longer lines are cut off silently.
- **Comments.** `( … )` works. The kernel does not define `\`, `.(`, `TRUE` or `FALSE`. Load `tests/prelude.fth` first if your file needs them:

  ```sh
  cat tests/prelude.fth prog.fth > /tmp/all.fth && make run IN=/tmp/all.fth
  ```

- **Compile-only words.** `S"`, `."`, `[CHAR]`, `[']` and `ABORT"` work **only inside a definition**, as in v1.2. Use `CHAR` and `'` when interpreting.
- **Double numbers.** Literals such as `1000000.` are not supported (`?NUMBER` handles single cells only). Build doubles with `S>D` or `UM*`.
- **Line ends.** Unix (LF) files are fine. With the batch image, the end of the file is the end of the program.

## Add a high-level word to the kernel

High-level words live in `camel58h.asm`. Write the Forth definition as a comment, then its thread:

```asm
;X SQUARE   n -- n*n         square a number
;   DUP * ;
	HEAD	0		; 0 = normal, 1 = IMMEDIATE
	.db	6		; name length
	.ascii	"SQUARE"	; name; use another delimiter, e.g. /S"/, if it contains "
SQUARE:	SJP	DOCOLON		; code field: 3-byte call to the colon interpreter
	.dw	DUP,STAR,EXIT	; the thread: execution tokens = code-field labels
```

- **Inline literals.** Use `LIT,value`.
- **Branches.** Use `BRANCH,label` or `QBRANCH,label`, with a label on a `.dw` line.
- **Loops.** Use `XDO` … `XLOOP,label` (see `TYPE` or `DUMP` in the sources for examples).
- **Inline strings.** Use `XSQUOTE` followed by `.db len` and `.ascii` (see `TICK`).
- **Labels.** Labels are upper case. Find a word's label in the sources: `AND` is `LAND`, `SWAP` is `SWOP`, `+` is `PLUS`.
- **Placement.** The header macro links each word to the previous one. Words defined later in the file appear first in `WORDS`. The last header becomes `LATEST` at boot.

Run `make quick` afterwards.

## Add a code word (assembly primitive)

```asm
;Z 3+   n -- n+3          add 3 to TOS
	HEAD	0
	.db	2
	.ascii	"3+"
THREEPLUS:
	INC	U		; U -> TOS low byte
	ADI	(U),#3		; add without carry, sets C
	DEC	U		; U -> TOS high byte (DEC Rreg keeps flags)
	BCR	1$
	ADI	(U),#1		; propagate the carry
1$:	NEXT
```

These rules hold in every code word (details in the [reference](reference.md#registers)):

- **Data stack.** **U** points at the **high byte** of the top cell. Cells are big-endian. Push with `PUSHX`, pop with `POPX`, or adjust U by hand.
- **Free registers.** X and A are free.
- **Y and U.** **Y** is the IP and **U** is the data stack pointer. To use either as scratch, save it first with `PSH Y` / `PSH U` and restore it before `NEXT`.
- **Return stack.** **S** is the return stack. Leave it balanced.
- **Ending.** End with `NEXT`, or jump to another primitive's tail (`JMP TOSTRUE`, `BCH PUSHTOS`, …).
- **Instructions.** Use only instructions from the Sharp manual. Remember:
  - `EOR` is spelled as in the manual (`sdaslh5801` has no `XOR`);
  - `LOP` is written `LOP .+2-label` (manual format `LOP i`);
  - add needs `REC` before `ADC`, and subtract needs `SEC` before `SBC`;
  - `LDA` changes only Z;
  - 16-bit `INC`/`DEC` change no flags.

## Run Forth on a PC-1500

The PC-1500 image needs a **CE-155 8 KB RAM module**, so that RAM runs from 3800H to 5FFFH.

1. **Build** the image:

   ```sh
   make pc1500
   ```
   ```
   camel58pc.bin: load at 0x3800, 8027 bytes (to 0x575A); start with CALL &3800
   ```

2. **Put `camel58pc.bin` at 3800H** in the machine or in an emulator.
   - In PockEmul (`vendor/PockEmul`), load it into memory at 3800H.
   - On a real PC-1500, convert it to a tape image and use `CLOAD M`. `vendor/PockEmul/resources/pc1500/BIN2TAP.BAS` is a starting point.

   The kernel overwrites the start of the BASIC program area. Save any BASIC program first. After you load the image, do not type `NEW0`: it clears the RAM that holds Forth.
3. **Start it** from BASIC by typing `CALL &3800` and pressing ENTER. The LCD shows `CamelForth/5801 v1.2`.
4. **Use it.**
   - Type a line and press ENTER. ENTER clears the LCD, then the output of the line shows, as the result of a statement in the RUN mode of BASIC. There is no `ok`. For example, `1 2 + .` gives `3`. A line without output, such as `: SQ DUP * ;`, shows the `>` prompt.
   - After a result, a space as the first key puts the result in the line, then the space, with the cursor at the end. Any other first key starts a new line. `5 4 . .` shows `4 5`. Then type a space, `+ .` and press ENTER: the line is `4 5 + .`, and the LCD shows `9`.
   - Errors. An unknown word shows the word and `?`, for example `FOO?`. `ERR-COMP` means that a word that only works in a definition (`IF`, `DO`, `LOOP`, `;` and the other control words) was used outside one. Put it in a colon definition: `: T 10 0 DO I . LOOP ; T`. `ERR-EMTY` means that a word took more from the stack than it held, for example `.` on an empty stack. Forth checks the stack after each word. `.` and `U.` check before they print. After an error the stack is empty.
   - The line editor is the one of BASIC: ◀ and ▶ move the cursor, a key typed on a character replaces it, INS and DEL (SHIFT ▶ and SHIFT ◀) insert and delete, CL clears the line. A line can have 80 characters, and the LCD scrolls over it.
   - ◀ or ▶ as the first key brings back the last line, to change it and run it again.
   - ↑, ↓, OFF, F1–F6, RCL, DEF and MODE do nothing while you type a line. A program gets them from `KEY`.
   - As with `PRINT` in BASIC, each line of output stays on the LCD until you press ENTER, when more output follows. `: T ." ONE" CR ." TWO" ; T` shows `ONE`, then `TWO` after ENTER. Output that fills the LCD waits too. ON stops a program that waits: the LCD shows `BREAK`, and the stack is empty, as after an error. `0 MORE !` turns the waiting off, as `WAIT 0` does in BASIC, and `1 MORE !` turns it on again. Only the last line then stays, so use it when you do not need to read the output.
   - Words are upper case.
5. **Leave** with `BYE`, which returns to BASIC.

### On the Sail PC-1500 emulator

`sail5801` runs the real PC-1500 ROM on the Sail model of the LH5801. Here it has a CE-155 module whose RAM already holds the kernel when the CPU starts:

```sh
make sail        # = make pc1500, then in ../../sail5801:
                 #   make run CE155=1 LOAD=0x3800,<abs path>/camel58pc.bin
```

The emulator needs SDL3 and the ROM in `lhconf/rom/pc1500/PC-1500.ROM`.

1. The LCD shows `NEW0?:CHECK`. Press **ON** (F12), then **DEL** (Delete). The BASIC prompt `>` appears. The cold start does not touch the kernel at 3800H.
2. Type `CALL &3800` and press ENTER (type `&` on the host keyboard, or SHIFT then F6 on the PC-1500 keyboard). The LCD shows the banner.
   The emulator translates the host keyboard. A character that needs SHIFT on the PC-1500, such as `:` or `!`, is sent as two key presses, SHIFT and then the key. The Shift key of the host is not the PC-1500 SHIFT key. Tab is.
3. Use Forth as on the real machine. `BYE` returns to BASIC. `CALL &3800` starts Forth again, and your definitions are lost.

For a run without a window, use `--headless`, `--type`, `--max-cycles` and `--screen` of the emulator (see `sail5801/README.md`). Start the typed text with `\w\o\w\d\wNEW\n`, not `NEW0`: `NEW0` clears the RAM that holds the kernel. `tools/cmp_editor.py` is an example. It compares the line editor of Forth with the one of BASIC, key by key.

The kernel is written into memory once, at start-up, after the emulator's memory initialisation. ALL RESET (Ctrl+F12) keeps it. To start from a fresh kernel, restart the emulator.

**Before trusting a change on hardware,** test the I/O layer on ucsim:

```sh
make quick                                    # includes the pc1500 test
tools/runforth.sh ../../ucsim5801/build/src/sims/lh5801.src/ucsim_lh5801 camel58pt.ihx myinput.txt
```

`camel58pt` runs the PC-1500 image on a **fake ROM** (`tests/pcstub.asm`) that follows the manual's contracts. The keys come from the input file: LF is ENTER, and any other byte is the key code (08H is ◀, 0CH is ▶, 18H is CL, ...). The fake ROM has a small stand-in for the BASIC line editor: characters go at the cursor, ◀ and ▶ move it, and the line does not scroll. Each `[…]` line in the output is what the LCD shows when Forth waits for the next line. Output that waits for ENTER takes the keys of the file up to the next LF.

To use a different RAM layout, for example a CE-161, override `KORG` and `EM` in a wrapper that includes `camel58pc.asm` (see the next section).

## Call a PC-1500 ROM routine from Forth

The PC-1500 build wraps the display and power routines as words (the `\ …` parts below are explanations: do not type them, the kernel has no `\`):

```forth
PAGE                     \ clear the LCD
10 0 AT-XY 42 EMIT       \ '*' at column 10
127 0 LCD-COL            \ a full 7-dot column at the left edge
85 150 LCD-COL           \ a dotted column at the right edge
POWER-OFF                \ switch off; ON then any key to continue
```

Any other routine from the manual's "System subroutines" (§5-4) can be called with `SYSCALL ( a x y u addr -- a' x' y' u' flags )`:

1. Put any parameters the routine reads from fixed RAM in place first, with `C!` or `!`.
2. Pass the register inputs on the stack.
3. Take the register outputs from the stack.

```forth
HEX
0 0 0 0 E42C SYSCALL     \ key scan I: a' = key held now, or 0
DROP DROP DROP DROP .    \ print it
0 7875 C! 41 0 0 0 ED57 SYSCALL 2DROP 2DROP DROP   \ 'A' at the left edge
DECIMAL
```

`flags` is the T register after the call (bit 0 = carry). Many routines report errors in C, or in UH (u' high byte).

Routines that return through an error address (`SJP addr / DB data`, for example the string functions) cannot be called this way. Write a code word for them instead.

On ucsim, the fake ROM in `tests/pcstub.asm` implements only the routines the kernel uses, plus a test routine at `D300H`.

## Change the memory map

`EM` (end of Forth RAM) and `KORG` (kernel origin) are defaults set with `.ifndef` at the top of `camel58.asm`. To override them, use a wrapper file, the same way `camel58c.asm` sets `INTERACTIVE`:

```asm
; camel58big.asm
EM	=	0x8000
KORG	=	0x0100
	.include "camel58.asm"
```

This moves the kernel down to 0100H and gives 3840 more bytes to the dictionary. `EM` stays at 8000H because the simif cell is there.

Then add a rule to the Makefile, or assemble by hand:

```sh
../../sdcc-pc1500/sdcc/bin/sdaslh5801 -plosgff camel58big.asm
../../sdcc-pc1500/sdcc/bin/sdld -n -i camel58big.ihx camel58big.rel
```

Everything else follows from `EM`: the stacks, TIB, user area and PAD. Keep the simif cell (`SIF`, 0x8000) outside the RAM range you give Forth. If the RAM range must include 0x8000, move `SIF` and the `set hw simif rom` address in `tools/runforth.sh` and `tools/console.sh` together.

## Debug the kernel in ucsim

**Find addresses.** Get the address of a word's code field from `camel58.sym` (names are truncated to 8 characters there) or from `camel58.lst`:

```sh
grep -o 'ULESS *[0-9A-F]*' camel58.sym          # -> ULESS      152E
```

**Write a command file** (`dbg.cmd`) that stops when `U<` runs:

```
set hw simif rom 0x8000
set hw simif fin "prog.fth"
reset
break 0x152E
go
info reg
dump /h rom 0x7EF0 0x7EFF
step 5
info reg
quit
```

**Run it:**

```sh
../../ucsim5801/build/src/sims/lh5801.src/ucsim_lh5801 -q -R 0 -e 'exec "dbg.cmd"' camel58.ihx < /dev/null
```

Use `-e 'exec …'` with the image named on the command line. With `-C`, the commands run before the image is loaded and execution starts at PC=0.

**Reading `info reg`:**

| Register | Meaning |
|---|---|
| `Y` | IP: the next cell of the thread. `dump /h rom` around Y shows which execution tokens come next |
| `U` | The data stack: TOS is the two bytes at U |
| `S` | The return stack: the top cell is at S+1 |
| `X` | W |

`S0`/`R0` are at `EM-0x100` / `EM`, so 0x7F00 and 0x8000 by default.

If the run stops on `Invalid instruction`, NEXT jumped to something that is not a code field. Usually the cause is a thread missing an `EXIT` or a bad branch label, or a code word that left U or Y unbalanced.

## Run, extend and refresh the tests

| Command | What it runs | Time |
|---|---|---|
| `make quick` | smoke, sanity, pc1500, autoload and the cases of `tests/cases/` | ~30 s |
| `make test` | all of `quick`, the cases of `tests/sail/`, arith and Hayes core. It fails when the Sail emulator is not built | ~10 min |

Outputs land in `tests/out/` (`*.out` and `*.diff`).

**Add a sanity case.** Append lines to `tests/sanity.fth`. Run it, review the new output by hand, then accept it as the golden file:

```sh
TIMEOUT=300 tools/runforth.sh ../../ucsim5801/build/src/sims/lh5801.src/ucsim_lh5801 camel58.ihx tests/sanity.fth > tests/sanity.expected
```

**Smoke test.** The smoke test is `TSTMAIN` in `cameltsw.asm`, a hand-written thread that runs without the text interpreter. Refresh `tests/smoke.expected` the same way, using `cameltst58.ihx` and `/dev/null` as input.

**PC-1500 I/O test.** `tests/pc1500.fth` is fed to `camel58pt.ihx`, the PC-1500 image with the fake ROM. Each `[…]` line is the LCD line when Forth waits after ENTER. `{gfx …}` and `{power off}` mark calls to `LCD-COL` and `POWER-OFF`.

- Output that waits for ENTER takes the keys of the file up to the next LF. Put an empty line in the file for each wait, or set `0 MORE !` first.
- ENTER clears the LCD, so the `[…]` line shows only the output, or `>` when there is none.

Refresh the golden file after reviewing the output:

```sh
TIMEOUT=120 tools/runforth.sh ../../ucsim5801/build/src/sims/lh5801.src/ucsim_lh5801 camel58pt.ihx tests/pc1500.fth > tests/pc1500.expected
```

When the kernel calls a new ROM routine, add a fake routine with the same contract to `tests/pcstub.asm`. Make it destroy X, Y and U like the real ROM may.

**More arithmetic cases.** Edit the counts or the seed in `tests/gen_arith.py`, then regenerate:

```sh
python3 tests/gen_arith.py > tests/arith.fth
```

**Hayes suite.** The suite is used unchanged (`tests/hayes/`). The runner adds `tests/prelude.fth` before it and `tests/core_end.fth` (which prints `#ERRORS`) after it.

### Add a regression case

Put the Forth source in `tests/cases/NAME.fth`. Run `tools/newcase.sh SIM NAME` to write `tests/cases/NAME.expected`. Read that file. It is the oracle. Then `make quick` runs the case.

Every run of `tools/runtests.sh` appends one row per test to `tests/history.csv`. The columns are run id, date, build id, test name, result, instruction count, clocks and image size. Run `tools/history.py diff` to compare the last run with the one before. It lists new failures, fixed tests, changes in instruction count and changes in size.

### Add a case for the real PC-1500 ROM

`make sailtest` runs `tests/sail/NAME.keys` on the real ROM in the Sail emulator, without a window. The keys are typed after `NEW`, `CALL &3800` and `0 MORE !`. In a case with the line `# xram`, the emulator runs `camel58px.bin` at 0000H. The keys are then typed at the BASIC prompt, so the case must type `CALL &0` itself. The test compares the 26 characters of the LCD at the end with `NAME.expected`. Only the last line of output is on the LCD, so end a case with the line you want to check. Run `tools/sailtest.py --record NAME` to write `NAME.expected`, and read it. The line `# cycles N` sets the run length in millions of CPU cycles. The default is 150. A case also needs enough `\w` at the end for the keys to finish. `make test` runs these cases too. `make quick` does not, because each case takes a minute or more. The case `bye` takes several minutes.

### Run the PC-1500 cases on the Tang Nano 20K

`make nanotest` (or `tools/sailtest.py --nano [--dir DIR] [case ...]`) types the same cases into the board through `kvm1500d.py` and compares the LCD with the same `.expected` files, which come from Sail. Start `nano.sh` or `kvm1500d.py` first. The board needs a bitstream with `camel58px.bin` in its extended RAM (see "Firmware bitstream with a program in the RAM" in `nano1500/README.md`). The test presses ALL RESET, so the BASIC program in the board is lost. It then types `CALL &0`, and stops with a message when the board shows the BASIC prompt, which means it has no Forth. It does not type `NEW`: after power-up, `NEW` on the board writes on the first byte of Forth. It runs the cases one after the other, in real time.

## Use the converter again

`tools/azm2asx.py` converted `camel80h.azm` once. **`camel58h.asm` has been edited since,** so do not overwrite it.

The converter is useful for bringing over more Z80MR-style threaded code, for example words from a later CamelForth release:

```sh
python3 tools/azm2asx.py some_words.azm > some_words.asm
```

It translates only threaded code: `head`/`immed`, `DW`/`DB`, `call`, `jp` and `jr`. It stops on any real Z80 instruction, and that code has to be ported by hand.
