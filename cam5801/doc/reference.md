# Reference: CamelForth/5801

Facts about the LH5801 port of CamelForth/80 v1.2: files, commands, the machine model, memory, the simulator interface, every word, changes from the original, and test status. For the reasoning behind the design, see the [explanation](explanation.md).

- [Files](#files)
- [Make targets and variables](#make-targets-and-variables)
- [Images](#images)
- [Registers](#registers)
- [Cells, headers and code fields](#cells-headers-and-code-fields)
- [Memory map](#memory-map)
- [User variables](#user-variables)
- [Terminal I/O](#terminal-io)
- [Simulator interface (simif)](#simulator-interface-simif)
- [PC-1500 keyboard and display](#pc-1500-keyboard-and-display)
- [Limits](#limits)
- [Changes from CamelForth/80 v1.2](#changes-from-camelforth80-v12)
- [Not in the kernel](#not-in-the-kernel)
- [Assembler and simulator notes](#assembler-and-simulator-notes)
- [Tests](#tests)
- [Performance](#performance)
- [Glossary](#glossary)

## Files

| File | Role |
|---|---|
| `camel58.asm` | **Main source.** Configuration (`EM`, `KORG`, `SIF`), macros (`HEAD`, `NEXT`, `POPX`, `PUSHX`), `RESET`, `UPTR`, and all primitives. It includes the files below, and `cameltsw.asm` when `TESTMAIN` is defined |
| `camel58i.asm` | Terminal I/O through simif: `EMIT`, `KEY?`, `KEY`, `BYE`. `KEY` depends on `INTERACTIVE` |
| `camel58p.asm` | Terminal I/O for the PC-1500: `EMIT`, `CR`, `KEY`, `KEY?`, `ACCEPT`, `BYE`, `MORE`, `BREAK`, `ONBREAK`, `LCD-LINE`, `CARET`, on the system ROM's keyboard and LCD routines and its line editor. Used instead of `camel58i.asm` when `PC1500` is defined |
| `camel58pc.asm` | Wrapper: `PC1500 = 1`, `KORG = 0x3800`, `EM = 0x6000` → PC-1500 image |
| `camel58pt.asm` | Wrapper: the PC-1500 image plus `tests/pcstub.asm` (`PCSTUB`) → runs on ucsim |
| `camel58px.asm` | Wrapper: PC-1500 image for a large RAM (Sail `--xram`): `KORG = 0x0000`, `EM = 0x7000`, `AUTOLOAD = 0x8000` |
| `camel58pxb.asm` | Wrapper: `camel58px` plus the fake ROM, simif at A000H (`SIF`). Its kernel is byte for byte the one of `camel58px`: `forth5801/forthsh` compiles on it with ucsim to build its PC-1500 image |
| `camel58pxt.asm` | Wrapper: `camel58px` plus the fake ROM and `tests/autoload.asm` (text at 9000H) → autoload test |
| `camel58d.asm` | CPU and model dependencies (`ALIGN`, `CELL+`, `>BODY`, `!CF`, `,CF`, `!COLON`, `,BRANCH`, …) |
| `camel58h.asm` | High-level words. Generated once from `camel80h.azm`, then edited |
| `camel58c.asm` | Wrapper: `INTERACTIVE = 1`, then includes `camel58.asm` → console image |
| `cameltst58.asm` | Wrapper: `TESTMAIN = TSTMAIN`, then includes `camel58.asm` → smoke-test image |
| `cameltsw.asm` | Test words (`LO`, `HI`, `>HEX`, `.HH`, `.B`, `.A`, `TDUMP`) and the `TSTMAIN` thread |
| `Makefile` | Build, run and test |
| `tools/runforth.sh` | `SIM IMAGE INPUT`: batch run. Prints only Forth's output |
| `tools/console.sh` | `SIM IMAGE`: interactive run on the terminal |
| `tools/runtests.sh` | `SIM`: regression driver |
| `tools/azm2asx.py` | One-shot Z80MR → ASxxxx converter for threaded code |
| `tools/ihx2bin.py` | `IMAGE.ihx OUT.bin`: raw binary, and prints the load address |
| `tools/newcase.sh` | `SIM NAME`: writes `tests/cases/NAME.expected` from the current image |
| `tools/history.py` | `diff` or `show`: reads `tests/history.csv`, the results of the test runs |
| `tools/sailtest.py` | Runs `tests/sail/` on the real ROM in the Sail emulator, or on the Tang Nano 20K with `--nano` |
| `tools/cmp_editor.py` | Compares `ACCEPT` with the line editor of BASIC on the real ROM in the Sail emulator |
| `tools/mkmanual.py` | `OUTPUT.pdf`: builds the manual from the pages of `doc/` |
| `tools/manexamples.py` | `SIM IMAGE words.md`: compares the examples of the word reference with real output |
| `doc/manual/` | The chapters that only the manual has. See [its index](manual/README.md) |
| `tests/` | `smoke.expected`, `sanity.fth`/`.expected`, `pc1500.fth`/`.expected`, `autoload.asm`/`.fth`/`.expected`, `pcstub.asm` (fake PC-1500 ROM), `gen_arith.py` → `arith.fth`, `prelude.fth`, `core_end.fth`, `cases/` (one regression case per file), `sail/` (cases for the real ROM), and the Hayes files `hayes/tester.fr`, `hayes/core.fr` |
| `*.azm`, `readme.z80`, `gloss*.txt`, `copying` | The original Z80 distribution, unchanged. The license is GPL version 3 or later |

## Make targets and variables

| Target | Effect |
|---|---|
| `make` / `make all` | Build `camel58.ihx` (batch) and `camel58c.ihx` (console) |
| `make run IN=file` | Run `file` on the batch image |
| `make console` | Start an interactive session |
| `make pc1500` | Build `camel58pc.ihx` and `camel58pc.bin` (the PC-1500 image) |
| `make pc1500x` | Build `camel58px.bin` (load at 0000H, `CALL &0`) and `camel58pxb.ihx` |
| `make sail` | Build the PC-1500 image and run it on the real ROM in the Sail emulator (`sail5801`, `make run CE155=1 LOAD=0x3800,camel58pc.bin`) |
| `make size` | Kernel size in bytes |
| `make quick` | Smoke, sanity, pc1500 and autoload tests, and the cases of `tests/cases/` |
| `make test` | All of `quick`, then the `tests/sail/`, arith and core tests. Needs the Sail emulator |
| `make sailtest` | The cases of `tests/sail/` on the real ROM in the Sail emulator |
| `make nanotest` | The same cases on the Tang Nano 20K board |
| `make manual` | Build `doc/manual/camel58-manual.pdf`. Needs XeLaTeX |
| `make clean` | Remove build products and `tests/out/` |

| Variable | Used by | Default | Meaning |
|---|---|---|---|
| `IN` | `run` | `/dev/null` | Forth input file |
| `TIMEOUT` | `runforth.sh` | 60 | Seconds before a run is killed and `*** TIMEOUT` is printed |
| `CONSOLE_TTY` | `console.sh` | `/dev/tty` | Input device or FIFO for the console |
| `QUICK` | `runtests.sh` | 0 | When 1, skip the sail, arith and core tests |

Assembly-time symbols, defined before `.include "camel58.asm"`:

| Symbol | Default | Effect |
|---|---|---|
| `EM` | `0x8000` | End of the RAM that Forth uses. The stacks, user area and TIB sit below it |
| `KORG` | `0x1000` | Load address of the kernel. The dictionary follows the kernel |
| `INTERACTIVE` | undefined | When defined, `KEY` waits for input instead of running `BYE` at end of input |
| `TESTMAIN` | undefined | When defined, `RESET` jumps to it instead of `COLD`, and `cameltsw.asm` is included |
| `PC1500` | undefined | When defined: `camel58p.asm` replaces `camel58i.asm` and the generic `ACCEPT`, `RESET` saves the caller's S and the BASIC state for `BYE`, the banner is shorter, and no reset vector is emitted |
| `PCSTUB` | undefined | When defined: `tests/pcstub.asm` is included, and the reset vector points to its fake BASIC `CALL` |
| `SIF` | `0x8000` | Address of the ucsim simif cell |
| `AUTOLOAD` | undefined | When defined: `COLD` reads a cell at this address and, if it is not 0, interprets that many bytes of text after it with `EVAL-LINES` (lines end with LF, the last one too), then goes to `QUIT` |

## Images

| Image | Source | Entry | End of input |
|---|---|---|---|
| `camel58.ihx` | `camel58.asm` | `COLD` | `BYE` (stops the simulator) |
| `camel58c.ihx` | `camel58c.asm` | `COLD` | Waits for more input |
| `cameltst58.ihx` | `cameltst58.asm` | `TSTMAIN`, then `BYE` | Not used |
| `camel58pc.ihx` / `.bin` | `camel58pc.asm` | `CALL &3800` from BASIC | Keyboard: `KEY` waits. `BYE` returns to BASIC |
| `camel58pt.ihx` | `camel58pt.asm` | Fake BASIC `CALL` in `tests/pcstub.asm` | The stub stops the simulator |

The `.ihx` files are Intel HEX. The images that run on ucsim have the reset vector at `0xFFFE`. `camel58pc` has none, because BASIC starts it. The instruction set is the strict Sharp manual (`.lh5801`): no V register and no VEJ F8–FE.

## Registers

| Forth | LH5801 | Contract for code words |
|---|---|---|
| IP | **Y** | Points at the next cell of the current thread. Save it with `PSH Y` before using Y as scratch |
| W | **X** | Free scratch. `NEXT` loads the next execution token into X and runs `STX P` |
| PSP | **U** | Points at the **high byte of the top cell**. Pushing decrements U. The stack is empty when U = `S0`. Save it with `PSH U` before using U as scratch |
| TOS | memory at (U) | Not cached in a register |
| RSP | **S** | Hardware stack. S is the next free byte, so the top cell is at S+1. `SJP`, `RTN`, `PSH` and `POP` use it |
| UP | `UPTR` | A 2-byte RAM cell inside the kernel image |
| — | A | Free scratch |

**Macros** (in `camel58.asm`):

| Macro | Code | Bytes |
|---|---|---|
| `NEXT` | `LIN Y / STA XH / LIN Y / STA XL / STX P` | 6 |
| `POPX` | `LIN U / STA XH / LIN U / STA XL` | 4 |
| `PUSHX` | `DEC U / LDA XL / SDE U / LDA XH / STA (U)` | 5 |
| `HEAD f` | `.dw link / .db f / link = .` | 3 |

**Shared tails** that code words may jump to:

| Label | Effect |
|---|---|
| `PUSHTOS` | Push a copy of the cell at X |
| `SWAPXU` | Swap the cells at (X) and (U) |
| `TOSTRUE` / `TOSFALSE` | Replace the cell at U by a flag |
| `DOBRANCH` | Take the inline branch |
| `LOOPTERM` | Drop the loop parameters and skip the inline branch |

## Cells, headers and code fields

- **Cell.** 16 bits, **big-endian** (high byte at the lower address). A char and an address unit are 8 bits. There is no alignment.
- **Header.** `link (2 bytes, nfa of the previous word)`, then `immediate flag (1 byte: 0 or 1)`, then `count (1 byte, bit 7 = smudge)`, then the name, then the code field.

  | Word | Navigation |
  |---|---|
  | `NFA>LFA` | nfa − 3 |
  | `IMMED?` | reads nfa − 1 |
  | `NFA>CFA` | nfa + (count & 7F) + 1 |

- **Code field (xt).** For a code word, the xt is the machine code itself. For any other word it is the 3-byte `SJP action` (`BE hi lo`). Possible actions: `DOCOLON`, `DOVAR`/`DOCREATE`, `DOCON`, `DOUSER`, and DOES> fragments, which run `SJP DODOES`. `>BODY` = xt + 3. `!CF` stores `0xBE` and the address.
- **Threads.** A thread is a list of `.dw` execution tokens. Inline operands follow `LIT`, `BRANCH`, `QBRANCH`, `XLOOP`, `XPLUSLOOP` and `XSQUOTE` (`.db len` plus the text).

## Memory map

The map is fixed relative to `EM`. The values below are for `EM = 0x8000`, `KORG = 0x1000`, checked on a live system.

| Address | Size | Use |
|---|---|---|
| `0x1000` | 6009 B | Kernel. `RESET` is at 0x1000 and `UPTR` at 0x1014 |
| `0x2779` (`HERE` at boot) | 22 023 B free | User dictionary, which grows up |
| `0x7D80` (`TIB`, UP−0x80) | 128 B | Terminal input buffer |
| `0x7E00` (`U0`, UP) | 128 B | User area |
| `0x7E80`…`0x7EFF` | 128 B | Data stack (64 cells), grows down from `S0` |
| `0x7F00` (`S0`) | — | Empty data stack. `HOLD` grows down from `PAD` towards here |
| `0x7F28` (`PAD`) | 88 B | Scratch buffer |
| `0x7F80` (`L0`) | — | Leave stack (compile time), grows up |
| `0x7FFF` | — | Initial S. Return stack grows down from `R0` = 0x8000 and shares 128 B with the leave stack |
| `0x8000` (`SIF`) | 1 B | simif cell |
| `0xFFFE` | 2 B | Reset vector → `RESET` |

Stack overflow is not checked. The data stack runs into the user area, and the return stack runs into the leave stack and PAD.

## User variables

These are offsets from UP. Each user variable returns UP + offset.

| Offset | Name | Initial value (`UINIT`, 18 bytes copied by `COLD`) |
|---|---|---|
| 0 | `U0` | — |
| 2 | `>IN` | 0 |
| 4 | `BASE` | 10 |
| 6 | `STATE` | 0 |
| 8 | `DP` | `ENDDICT` (first free byte after the kernel) |
| 10 | `'SOURCE` (2 cells) | 0 0 |
| 14 | `LATEST` | `LASTWORD` (nfa of the last kernel word) |
| 16 | `HP` | 0 |
| 18 | `LP` | Set at run time |
| 0x100 | `S0` | — |
| 0x128 | `PAD` | — |
| 0x180 | `L0` | — |
| 0x200 | `R0` | — |
| −0x80 | `TIB` | — |

## Terminal I/O

Only five words touch the terminal: `EMIT`, `KEY`, `KEY?`, `CR` and `BYE`. `ACCEPT`, `TYPE`, `.`, `QUIT` and every other word reach the terminal only through them. One of two files supplies them, chosen at assembly time:

| Build | File | Output | Input |
|---|---|---|---|
| ucsim (`camel58`, `camel58c`, `cameltst58`) | `camel58i.asm` | simif `'p'` → host stdout | simif `'f'`/`'r'` ← host file or terminal |
| PC-1500 (`camel58pc`, `camel58pt`) | `camel58p.asm` | ROM routines → 26-character LCD | ROM key scan → keyboard |

The PC-1500 build also has its own `ACCEPT`, which uses the line editor of the ROM and not `KEY` and `EMIT`.

## Simulator interface (simif)

ucsim maps the cell with `set hw simif rom 0x8000`. To send a command, write the command byte, then write its argument or read its answer at the same address.

| Command | Argument / answer | Used by |
|---|---|---|
| `'p'` | write a char → printed on ucsim's stdout | `EMIT` |
| `'f'` | read 0 or 1: input available. 0 means both "none yet" and EOF | `KEY?`, `KEY` |
| `'r'` | read a char (0 if none) | `KEY` |
| `'s'` | stops the simulator ("Program stopped itself") | `BYE` |

The input file is set with `set hw simif fin "path"`. `KEY` returns LF (0x0A) as CR (0x0D), and `CR` emits LF only.

## PC-1500 keyboard and display

`camel58p.asm` calls these PC-1500 system ROM routines (Technical Reference Manual, section 5-4, pp. 130–133):

| Routine | Entry | Used by | Contract |
|---|---|---|---|
| Key scan II | `E243H` | `KEY`, output that waits for ENTER | Waits for a newly pressed key and returns its code in A. Auto power-off after 7 minutes. If `79D4H` = 55H, it jumps to the key hook at `785BH`/`785CH` instead |
| Key scan II after the hook test | `E24AH` | `ACCEPT` (key hook) | The same as key scan II, without the hook test |
| BASIC main loop | `CA80H` | `ACCEPT` | The line editor of BASIC, entered just after it draws the line. It never returns: `ACCEPT` leaves it from the key hook on ENTER. See [the PC-1500 line editor](pc1500-editor.md) |
| Key scan I | `E42CH` | `KEY?` | Returns in A the key held now, or 0. It does not update the key state of the ROM, see below |
| One character display | `ED57H` | `EMIT` | Displays A at the cursor pointer `7875H` (dots = column × 6). The cursor is left unchanged |
| n characters from the left | `ED3BH` | Line clear (`PAGE`, wrap) | Displays XL characters from (U) |
| n characters at cursor | `ED00H` | `TYPE` | Displays A characters (1–1AH) from (U) at the cursor `7875H` |
| Graphic display | `EDEFH` | `LCD-COL` | Displays the dot pattern in A as one column at the cursor (dots 0–155). The cursor is unchanged. X, U and A are destroyed |
| Auto power-off | `E33FH` | `POWER-OFF` | Powers off. After ON and a key, the routine returns |
| Any routine | — | `SYSCALL` | See below |

**Key release.** Key scan II keeps "a key is still down" in bit 0 of `7B0EH`. Key scan I does not clear that bit when the key goes up. A program that polls `KEY?` between two keys would leave the bit set, and key scan II would then drop the next key. So `KEY?` clears the bit after 8 polls in a row without a key. A program that does neither `KEY?` nor `KEY` while the key goes up can still lose the next key.

**Register saving.** Every call goes through the `ROMCALL` macro (`PSH Y / PSH U / SJP / POP U / POP Y`), because the ROM changes X, Y and U. For example, `E243H` loads UH.

**`TYPE`** displays each run of printable characters with a single `ED00H` call, cut at the end of the LCD line. Control characters (CR, LF, BS) go through the same code as `EMIT`, and the same line rules apply.

**`SYSCALL`** ( a x y u addr -- a' x' y' u' flags ) calls the machine code at addr.

- On entry, the registers are A = a (low byte), X = x, Y = y and U = u.
- It returns the registers after the call. flags is the T register: bit 0 C, bit 1 IE, bit 2 Z, bit 3 V, bit 4 H.
- The Forth IP and stack pointer are saved around the call.
- The call goes through a `JMP` whose operand is patched, so the kernel must run from RAM. It does on the PC-1500.
- Arguments a routine reads from fixed RAM, such as the cursor `7875H` or the arithmetic registers `7A00H`/`7A10H`, are set beforehand with `C!` or `!`.

**Key codes** (manual 4-4, key code chart). `KEY` returns every code of key scan II (E243H) unchanged:

| Key | Code | Notes |
|---|---|---|
| Letters, digits, space, `( ) * + - . / =` | ASCII | Typed into the line by `ACCEPT` |
| ENTER | 0DH | Ends `ACCEPT` |
| ◀ | 08H | In `ACCEPT`: cursor left. `KEY` sets the echo flag for it, so that `EMIT` of it goes one column back |
| ▶ | 0CH | In `ACCEPT`: cursor right |
| INS (SHIFT ▶) | 1CH | In `ACCEPT`: insert a space at the cursor |
| DEL (SHIFT ◀) | 1DH | In `ACCEPT`: delete the character at the cursor |
| CL | 18H | In `ACCEPT`: clear the line |
| ON | 0EH | `KEY` first clears PB7 of `#F00BH` (LH5810 IF register, ME1). Otherwise key scan II would keep returning 0EH. `ACCEPT` gives it to the ROM, as BASIC does |
| SHIFT 01, SML 02 | as listed | `ACCEPT` gives them to the ROM. A program that reads `KEY` gets 01H for SHIFT, then the next key, and must handle the pair, as `forthsh/src/pc1500.fs` does |
| ↑ 0A, ↓ 0B, OFF 0F, F1–F6 11–16, RCL 19, DEF 1B, MODE 1F | as listed | `KEY` returns them. `ACCEPT` ignores them, because in BASIC they start BASIC actions, unless they are in the `EXITKEYS` list |

**The LCD as a one-line terminal:**

- `EMIT` keeps its own column `COL` (0–26), because the ROM cursor wraps to 0 after column 26, where it looks the same as an empty line.
- After `CR` (which only sets a pending flag), the next output waits for ENTER if **`MORE`** is non-zero (the default), then clears the line and starts at column 0. `CR` on an empty line does nothing.
- `ACCEPT` is the line editor of BASIC (see [the PC-1500 line editor](pc1500-editor.md)). The cursor, the keys, the 80-character limit and the scrolling of a long line are the same as in BASIC.
- The first character you type after program output clears the line. So the result of a line stays on the LCD until you start typing the next line. There is no `ok`: a line without output shows the `>` prompt. ◀ or ▶ as the first key brings back the last line, as in BASIC.
- ENTER clears the LCD, so the output of a line always starts at column 0.
- Output that goes past column 26 waits in the same way. Spaces that `EMIT` and `SPACE` send after a full line are dropped.
- `0 MORE !` turns both waits off, as `WAIT 0` does in BASIC. The line is still cleared. While output waits, only ENTER goes on. ON stops the program: it runs the word in `ONBREAK`.
- A source text at `AUTOLOAD` starts on a blank line: the banner does not wait.
- `KEY` shows `_` at the next column if **`CARET`** is non-zero (the default), but only while the line holds no program output, for example after `PAGE`. After output the next key clears the line, so `KEY` shows no cursor. BASIC shows none there either.
- The banner is `CamelForth/5801 v1.2`, which fits in 26 characters.

**Memory (CE-155).** RAM runs from 3800H to 5FFFH: the internal 4000H–47FFH plus the module. The display RAM is 7600H–77FFH and the system RAM 7800H–7BFFH. Both are left alone.

| Address | Use |
|---|---|
| `0x3800` (`KORG`) | Kernel, 8027 bytes |
| `0x575B` | First free byte (`HERE`). 1573 bytes of dictionary |
| `0x5D80` | TIB |
| `0x5E00` | User area |
| `0x5F00` | `S0` |
| `0x5FFF` | Return stack top (`R0` = `EM` = 0x6000) |

`RESET` saves the S that BASIC's `CALL` came with. It also saves the BASIC state that the line editor changes: the system stack 7800H–784FH, 7880H–789FH and the input buffer 7BB0H–7BFFH (192 bytes). Then it empties the input buffer, so that the first ◀ does not bring back the `CALL` line. `BYE` puts the BASIC state back, restores S and does `RTN`. In `camel58px`, when the BASIC program pointer (7865H) is below 4000H, in the RAM of Forth, `BYE` also gives BASIC an empty program, as `NEW` does, but with no RAM check. It is at `BASPROG` = 40C5H. When the dictionary reaches that page (`forthsh`), it is at xxC5H in the page above `HERE`. New definitions after that can overwrite the BASIC program. The kernel occupies the start of the BASIC program area, so a BASIC program stored there is overwritten.

**Memory (Sail `--xram`, `camel58px`).** The extended RAM of the Sail emulator is a development option, not a real module: ME0 RAM at 0000H–3FFFH, 4800H–6FFFH and 8000H–BFFFH, with the internal 4000H–47FFH. The kernel is at 0000H (`CALL &0`), the dictionary follows it, and the TIB, user area and stacks are below `EM` = 7000H (TIB 6D80H, user area 6E00H). `AUTOLOAD` = 8000H: a length cell, then source text that `COLD` interprets.

## Limits

| Item | Limit |
|---|---|
| Input line | 124 characters (`TIBSIZE`). The excess is dropped |
| Data stack | 64 cells |
| Return and leave stacks | 128 bytes, shared |
| Names | Up to 127 characters, case-sensitive |
| Numbers | Single-cell only. No double-number literals |
| Multitasking | None. One user area (`UPTR`) |
| Speed of the simulator | About 170 000 instructions per second |

## Changes from CamelForth/80 v1.2

| Area | v1.2 (Z80, CP/M) | This port | Why |
|---|---|---|---|
| Primitives | Z80 code | Rewritten by hand for the LH5801 | CPU |
| Code field | `CALL` (`0CDh`) | `SJP` (`0BEh`). `>BODY` is still +3 | CPU |
| Terminal | BDOS (`BDOS`, `SAVEKEY`, `CPMACCEPT`) | simif `EMIT`/`KEY`/`KEY?`/`BYE`. `QUIT` uses `ACCEPT` | Platform |
| `TIB` | Constant 0x82 | `-80h USER TIB` | No CP/M buffer |
| `COLD` | Interprets the CP/M command tail | Removed. New banner | Platform |
| `CR` | CR LF | LF | Clean transcripts |
| `PC@` / `PC!` | Z80 I/O ports | ME1 memory bank (`#(X)`) | The LH5801 has no I/O space. PC-1500 peripherals are in ME1 |
| `FIND` | High-level | Code word, same semantics | Speed: about 14× fewer instructions per lookup |
| `FM/MOD` | Corrects when the *quotient* < 0 | Corrects when rem ≠ 0 and sign(rem) ≠ sign(divisor) | v1.2 bug: `-1 S>D 1 FM/MOD` gave `1 -2` |
| `WHILE` / `REPEAT` | `IF` / `SWAP AGAIN THEN` | `IF SWAP` / `AGAIN THEN` | v1.2 bug: several WHILEs in one BEGIN broke |

Everything else in `camel80h.azm` is unchanged apart from syntax.

## Not in the kernel

v1.2 does not define these, and neither does the port: `\`, `.(`, `TRUE`, `FALSE`, double-number literals, `COMPARE`, files and blocks. Interpreting `S"`, `."`, `[CHAR]`, `[']` or `ABORT"` outside a definition is undefined.

`tests/prelude.fth` defines `\`, `TRUE`, `FALSE` and `.(` in Forth.

## Assembler and simulator notes

- `sdaslh5801` spells exclusive OR `EOR`, as the manual does. It has no `XOR`.
- `LOP` takes the manual's format `LOP i`: i is the distance back from the next instruction. Write `LOP .+2-label` to loop back to `label`.
- Symbols are case-sensitive, and `.dw` is big-endian. A `Bcc` reaches ±255 bytes. Out-of-range branches fail with error `<a>`.
- A macro call inside a skipped `.if` branch still fails if the macro is not defined yet. This is why `cameltst58.asm` and `cameltsw.asm` are separate files.
- Start ucsim as `ucsim_lh5801 -q -R 0 -e 'exec "cmds"' image.ihx`.
- Useful ucsim commands: `break 0xADDR`, `go`, `step N`, `info reg`, `dump /h rom FROM TO`, `state` (prints instruction and clock counts).

## Tests

| Test | Input | Pass condition |
|---|---|---|
| autoload | `camel58pxt.ihx` on `tests/autoload.fth`: `COLD` interprets the text of `tests/autoload.asm` line by line (a `\` comment ends at its line. Each line sees the data stack as it was before `EVAL-LINES`) | Output = `tests/autoload.expected` |
| pc1500 | `camel58pt.ihx` on `tests/pc1500.fth`: the PC-1500 I/O layer on a fake ROM, which prints the LCD line each time Forth waits after ENTER. Covers `ACCEPT` through the key hook (on a stand-in for the BASIC loop: characters, ◀ and ▶, no scrolling), `EXITKEYS`, `ENDKEY` and `RESULT`, line clearing, output that waits for ENTER, ON while it waits, `LCD-LINE`, control-key codes from `KEY` (CL, ↓, RCL), `KEY?`, `MORE`, `CARET`, and `BYE` back to the fake BASIC | Output = `tests/pc1500.expected` |
| cases | `camel58.ihx` on each `tests/cases/NAME.fth` | Output = `tests/cases/NAME.expected` |
| sail | `camel58pc.bin` on the real ROM in the Sail emulator, with the keys of `tests/sail/NAME.keys`. A case with `# xram` (`bye`) runs `camel58px.bin` in the extended RAM: `CALL &0`, `BYE`, then `NEW` | LCD line = `tests/sail/NAME.expected` |
| smoke | `cameltst58.ihx`. A hand-written thread, no text interpreter: nesting, `lit`, stack ops, arithmetic, UM*, UM/MOD, compares, DO/LOOP, memory dump | Output = `tests/smoke.expected` |
| sanity | `tests/sanity.fth`: about 40 lines covering primitives, control flow (including two WHILEs), defining words, DOES>, strings, overlapping CMOVE/CMOVE>/MOVE, FILL, `ABORT"`, an undefined word | Output = `tests/sanity.expected` |
| arith | `prelude` + `arith.fth`: 756 seeded random checks against Python. Covers UM*, UM/MOD, M*, SM/REM, FM/MOD, `*/MOD`, `/`, MOD, `+ - *`, LSHIFT, RSHIFT, `2/`, NEGATE, `< U< =` | `ARITH DONE, FAILURES: 0` |
| core | `prelude` + Hayes `tester.fr` + `core.fr` (v1.2) + `core_end.fth` | `End of Core word set tests` and `#ERRORS: 0` |

All of them pass. The `ACCEPT` test inside `core.fr` reads an empty line from the file.

## Performance

These numbers come from the ucsim cycle counter. Times assume the PC-1500's 1.3 MHz clock.

| Operation | Instructions | Clocks | Time at 1.3 MHz |
|---|---|---|---|
| `NEXT` | 5 | — | — |
| `DO … LOOP`, one empty iteration | ~29 | ~195 | ~150 µs |
| Colon call plus `EXIT` | ~15 | ~140 | ~110 µs |
| `1 2 + DROP` inside a loop | ~49 more | ~300 more | — |
| `UM*` | ~400 | ~2 700 | ~2 ms |
| `UM/MOD` | ~510 | ~3 300 | ~2.5 ms |
| Interpret one number | ~9 500 | ~72 000 | ~55 ms |
| Interpret one known word | ~4 500 | ~34 000 | ~26 ms |

## Glossary

All 216 words, in dictionary order within each file. The table is generated from the source headers and their stack comments.

- **Set:** C = ANS Core, X = ANS extension, Z = internal or CamelForth-specific.
- ***imm*** marks an immediate word.
- Lower-case names (`lit`, `branch`, `?branch`, `(do)`, `(loop)`, `(+loop)`) are internal words, written exactly as shown.

### Primitives and defining words: `camel58.asm`

| Word | Set | Stack effect | Description |
|---|---|---|---|
| `EXIT` | C | `--` | exit a colon definition |
| `lit` | Z | `-- x` | fetch inline literal to stack |
| `EXECUTE` | C | `i*x xt -- j*x` | execute Forth word |
| `VARIABLE` | C | `--` | define a Forth variable |
| `CONSTANT` | C | `n --` | define a Forth constant |
| `USER` | Z | `n --` | define user variable 'n' |
| `DUP` | C | `x -- x x` | duplicate top of stack |
| `?DUP` | C | `x -- 0 \| x x` | DUP if nonzero |
| `DROP` | C | `x --` | drop top of stack |
| `SWAP` | C | `x1 x2 -- x2 x1` | swap top two items |
| `OVER` | C | `x1 x2 -- x1 x2 x1` | per stack diagram |
| `ROT` | C | `x1 x2 x3 -- x2 x3 x1` | per stack diagram |
| `NIP` | X | `x1 x2 -- x2` | per stack diagram |
| `TUCK` | X | `x1 x2 -- x2 x1 x2` | per stack diagram |
| `>R` | C | `x --` | R: -- x   push to return stack |
| `R>` | C | `-- x` | R: x --   pop from return stack |
| `R@` | C | `-- x` | R: x -- x   fetch from rtn stk |
| `SP@` | Z | `-- a-addr` | get data stack pointer |
| `SP!` | Z | `a-addr --` | set data stack pointer |
| `RP@` | Z | `-- a-addr` | get return stack pointer |
| `RP!` | Z | `a-addr --` | set return stack pointer |
| `!` | C | `x a-addr --` | store cell in memory |
| `C!` | C | `char c-addr --` | store char in memory |
| `@` | C | `a-addr -- x` | fetch cell from memory |
| `C@` | C | `c-addr -- char` | fetch char from memory |
| `PC!` | Z | `char c-addr --` | output char to port |
| `PC@` | Z | `c-addr -- char` | input char from port |
| `+` | C | `n1/u1 n2/u2 -- n3/u3` | add n1+n2 |
| `M+` | X | `d n -- d` | add single to double |
| `-` | C | `n1/u1 n2/u2 -- n3/u3` | subtract n1-n2 |
| `AND` | C | `x1 x2 -- x3` | logical AND |
| `OR` | C | `x1 x2 -- x3` | logical OR |
| `XOR` | C | `x1 x2 -- x3` | logical XOR |
| `INVERT` | C | `x1 -- x2` | bitwise inversion |
| `NEGATE` | C | `x1 -- x2` | two's complement |
| `1+` | C | `n1/u1 -- n2/u2` | add 1 to TOS |
| `1-` | C | `n1/u1 -- n2/u2` | subtract 1 from TOS |
| `><` | Z | `x1 -- x2` | swap bytes (not ANSI) |
| `2*` | C | `x1 -- x2` | arithmetic left shift |
| `2/` | C | `x1 -- x2` | arithmetic right shift |
| `LSHIFT` | C | `x1 u -- x2` | logical L shift u places |
| `RSHIFT` | C | `x1 u -- x2` | logical R shift u places |
| `+!` | C | `n/u a-addr --` | add cell to memory |
| `0=` | C | `n/u -- flag` | return true if TOS=0 |
| `0<` | C | `n -- flag` | true if TOS negative |
| `=` | C | `x1 x2 -- flag` | test x1=x2 |
| `<>` | X | `x1 x2 -- flag` | test not eq (not ANSI) |
| `<` | C | `n1 n2 -- flag` | test n1<n2, signed |
| `>` | C | `n1 n2 -- flag` | test n1>n2, signed |
| `U<` | C | `u1 u2 -- flag` | test u1<n2, unsigned |
| `U>` | X | `u1 u2 -- flag` | u1>u2 unsgd (not ANSI) |
| `branch` | Z | `--` | branch always |
| `?branch` | Z | `x --` | branch if TOS zero |
| `(do)` | Z | `n1\|u1 n2\|u2 --` | R: -- sys1 sys2 |
| `(loop)` | Z | `R: sys1 sys2 --` | \| sys1 sys2 |
| `(+loop)` | Z | `n --` | R: sys1 sys2 --  \| sys1 sys2 |
| `I` | C | `-- n` | R: sys1 sys2 -- sys1 sys2 |
| `J` | C | `-- n` | R: 4*sys -- 4*sys |
| `UNLOOP` | C | `--` | R: sys1 sys2 --  drop loop parms |
| `UM*` | C | `u1 u2 -- ud` | unsigned 16x16->32 mult. |
| `UM/MOD` | C | `ud u1 -- u2 u3` | unsigned 32/16->16 |
| `FILL` | C | `c-addr u char --` | fill memory with char |
| `CMOVE` | X | `c-addr1 c-addr2 u --` | move from bottom |
| `CMOVE>` | X | `c-addr1 c-addr2 u --` | move from top |
| `SKIP` | Z | `c-addr u c -- c-addr' u'` |  |
| `SCAN` | Z | `c-addr u c -- c-addr' u'` |  |
| `S=` | Z | `c-addr1 c-addr2 u -- n` | string compare |

### Terminal I/O (ucsim): `camel58i.asm`

| Word | Set | Stack effect | Description |
|---|---|---|---|
| `EMIT` | C | `c --` | output character to console |
| `KEY?` | X | `-- f` | return true if char waiting |
| `KEY` | C | `-- c` | get character from keyboard |
| `BYE` | X | `i*x --` | return to the simulator |

### CPU dependencies: `camel58d.asm`

| Word | Set | Stack effect | Description |
|---|---|---|---|
| `ALIGN` | C | `--` | align HERE |
| `ALIGNED` | C | `addr -- a-addr` | align given addr |
| `CELL` | Z | `-- n` | size of one cell |
| `CELL+` | C | `a-addr1 -- a-addr2` | add cell size |
| `CELLS` | C | `n1 -- n2` | cells->adrs units |
| `CHAR+` | C | `c-addr1 -- c-addr2` | add char size |
| `CHARS` | C | `n1 -- n2` | chars->adrs units |
| `>BODY` | C | `xt -- a-addr` | adrs of param field |
| `COMPILE,` | X | `xt --` | append execution token |
| `!CF` | Z | `adrs cfa --` | set code action of a word |
| `,CF` | Z | `adrs --` | append a code field |
| `!COLON` | Z | `--` | change code field to docolon |
| `,EXIT` | Z | `--` | append hi-level EXIT action |
| `,BRANCH` | Z | `xt --` | append a branch instruction |
| `,DEST` | Z | `dest --` | append a branch address |
| `!DEST` | Z | `dest adrs --` | change a branch dest'n |

### High-level words: `camel58h.asm`

| Word | Set | Stack effect | Description |
|---|---|---|---|
| `BL` | C | `-- char` | an ASCII space |
| `TIBSIZE` | Z | `-- n` | size of TIB |
| `TIB` | X | `-- a-addr` | Terminal Input Buffer |
| `U0` | Z | `-- a-addr` | current user area adrs |
| `>IN` | C | `-- a-addr` | holds offset into TIB |
| `BASE` | C | `-- a-addr` | holds conversion radix |
| `STATE` | C | `-- a-addr` | holds compiler state |
| `DP` | Z | `-- a-addr` | holds dictionary ptr |
| `'SOURCE` | Z | `-- a-addr` | two cells: len, adrs |
| `LATEST` | Z | `-- a-addr` | last word in dict. |
| `HP` | Z | `-- a-addr` | HOLD pointer |
| `LP` | Z | `-- a-addr` | Leave-stack pointer |
| `S0` | Z | `-- a-addr` | end of parameter stack |
| `PAD` | X | `-- a-addr` | user PAD buffer |
| `L0` | Z | `-- a-addr` | bottom of Leave stack |
| `R0` | Z | `-- a-addr` | end of return stack |
| `UINIT` | Z | `-- addr` | initial values for user area |
| `#INIT` | Z | `-- n` | #bytes of user area init data |
| `S>D` | C | `n -- d` | single -> double prec. |
| `?NEGATE` | Z | `n1 n2 -- n3` | negate n1 if n2 negative |
| `ABS` | C | `n1 -- +n2` | absolute value |
| `DNEGATE` | X | `d1 -- d2` | negate double precision |
| `?DNEGATE` | Z | `d1 n -- d2` | negate d1 if n negative |
| `DABS` | X | `d1 -- +d2` | absolute value dbl.prec. |
| `M*` | C | `n1 n2 -- d` | signed 16*16->32 multiply |
| `SM/REM` | C | `d1 n1 -- n2 n3` | symmetric signed div |
| `FM/MOD` | C | `d1 n1 -- n2 n3` | floored signed div'n |
| `*` | C | `n1 n2 -- n3` | signed multiply |
| `/MOD` | C | `n1 n2 -- n3 n4` | signed divide/rem'dr |
| `/` | C | `n1 n2 -- n3` | signed divide |
| `MOD` | C | `n1 n2 -- n3` | signed remainder |
| `*/MOD` | C | `n1 n2 n3 -- n4 n5` | n1*n2/n3, rem&quot |
| `*/` | C | `n1 n2 n3 -- n4` | n1*n2/n3 |
| `MAX` | C | `n1 n2 -- n3` | signed maximum |
| `MIN` | C | `n1 n2 -- n3` | signed minimum |
| `2@` | C | `a-addr -- x1 x2` | fetch 2 cells |
| `2!` | C | `x1 x2 a-addr --` | store 2 cells |
| `2DROP` | C | `x1 x2 --` | drop 2 cells |
| `2DUP` | C | `x1 x2 -- x1 x2 x1 x2` | dup top 2 cells |
| `2SWAP` | C | `x1 x2 x3 x4 -- x3 x4 x1 x2` | per diagram |
| `2OVER` | C | `x1 x2 x3 x4 -- x1 x2 x3 x4 x1 x2` |  |
| `COUNT` | C | `c-addr1 -- c-addr2 u` | counted->adr/len |
| `CR` | C | `--` | output newline |
| `SPACE` | C | `--` | output a space |
| `SPACES` | C | `n --` | output n spaces |
| `UMIN` | Z | `u1 u2 -- u` | unsigned minimum |
| `UMAX` | Z | `u1 u2 -- u` | unsigned maximum |
| `ACCEPT` | C | `c-addr +n -- +n'` | get line from term'l |
| `TYPE` | C | `c-addr +n --` | type line to term'l |
| `(S")` | Z | `-- c-addr u` | run-time code for S" |
| `S"` *imm* | C | `--` | compile in-line string |
| `."` *imm* | C | `--` | compile string to print |
| `UD/MOD` | Z | `ud1 u2 -- u3 ud4` | 32/16->32 divide |
| `UD*` | Z | `ud1 d2 -- ud3` | 32*16->32 multiply |
| `HOLD` | C | `char --` | add char to output string |
| `<#` | C | `--` | begin numeric conversion |
| `>DIGIT` | Z | `n -- c` | convert to 0..9A..Z |
| `#` | C | `ud1 -- ud2` | convert 1 digit of output |
| `#S` | C | `ud1 -- ud2` | convert remaining digits |
| `#>` | C | `ud1 -- c-addr u` | end conv., get string |
| `SIGN` | C | `n --` | add minus sign if n<0 |
| `U.` | C | `u --` | display u unsigned |
| `.` | C | `n --` | display n signed |
| `DECIMAL` | C | `--` | set number base to decimal |
| `HEX` | X | `--` | set number base to hex |
| `HERE` | C | `-- addr` | returns dictionary ptr |
| `ALLOT` | C | `n --` | allocate n bytes in dict |
| `,` | C | `x --` | append cell to dict |
| `C,` | C | `char --` | append char to dict |
| `SOURCE` | C | `-- adr n` | current input buffer |
| `/STRING` | X | `a u n -- a+n u-n` | trim string |
| `>COUNTED` | Z | `src n dst --` | copy to counted str |
| `WORD` | C | `char -- c-addr n` | word delim'd by char |
| `NFA>LFA` | Z | `nfa -- lfa` | name adr -> link field |
| `NFA>CFA` | Z | `nfa -- cfa` | name adr -> code field |
| `IMMED?` | Z | `nfa -- f` | fetch immediate flag |
| `FIND` | C | `c-addr -- c-addr 0` | if not found |
| `LITERAL` *imm* | C | `x --` | append numeric literal |
| `DIGIT?` | Z | `c -- n -1` | if c is a valid digit |
| `?SIGN` | Z | `adr n -- adr' n' f` | get optional sign |
| `>NUMBER` | C | `ud adr u -- ud' adr' u'` |  |
| `?NUMBER` | Z | `c-addr -- n -1` | string->number |
| `INTERPRET` | Z | `i*x c-addr u -- j*x` |  |
| `EVALUATE` | C | `i*x c-addr u -- j*x` | interprt string |
| `EVAL-LINES` | Z | `i*x c-addr u -- j*x` | interpret text one line at a time (only when `AUTOLOAD` is defined) |
| `QUIT` | C | `--` | R: i*x --    interpret from kbd |
| `ABORT` | C | `i*x --` | R: j*x --   clear stk & QUIT |
| `?COMP` | Z | `--` | error `ERR-COMP` if not compiling |
| `?STACK` | Z | `--` | error `ERR-EMTY` if the stack went below empty |
| `?ABORT` | Z | `f c-addr u --` | abort & print msg |
| `ABORT"` *imm* | C | `i*x 0` | -- i*x   R: j*x -- j*x  x1=0 |
| `'` | C | `-- xt` | find word in dictionary |
| `CHAR` | C | `-- char` | parse ASCII character |
| `[CHAR]` *imm* | C | `--` | compile character literal |
| `(` *imm* | C | `--` | skip input until ) |
| `CREATE` | C | `--` | create an empty definition |
| `(DOES>)` | Z | `--` | run-time action of DOES> |
| `DOES>` *imm* | C | `--` | change action of latest def'n |
| `RECURSE` *imm* | C | `--` | recurse current definition |
| `[` *imm* | C | `--` | enter interpretive state |
| `]` | C | `--` | enter compiling state |
| `HIDE` | Z | `--` | "hide" latest definition |
| `REVEAL` | Z | `--` | "reveal" latest definition |
| `IMMEDIATE` | C | `--` | make last def'n immediate |
| `:` | C | `--` | begin a colon definition |
| `;` *imm* | C | `--` | end a colon definition |
| `[']` *imm* | C | `--` | find word & compile as literal |
| `POSTPONE` *imm* | C | `--` | postpone compile action of word |
| `IF` *imm* | Z | `--` | append inline execution token |
| `THEN` *imm* | C | `adrs --` | resolve forward branch |
| `ELSE` *imm* | C | `adrs1 -- adrs2` | branch for IF..ELSE |
| `BEGIN` *imm* | C | `-- adrs` | target for bwd. branch |
| `UNTIL` *imm* | C | `adrs --` | conditional backward branch |
| `AGAIN` *imm* | X | `adrs --` | uncond'l backward branch |
| `WHILE` *imm* | C | `-- adrs` | branch for WHILE loop |
| `REPEAT` *imm* | C | `adrs1 adrs2 --` | resolve WHILE loop |
| `>L` | Z | `x --` | L: -- x        move to leave stack |
| `L>` | Z | `-- x` | L: x --      move from leave stack |
| `DO` *imm* | C | `-- adrs` | L: -- 0 |
| `ENDLOOP` | Z | `adrs xt --` | L: 0 a1 a2 .. aN -- |
| `LOOP` *imm* | C | `adrs --` | L: 0 a1 a2 .. aN -- |
| `+LOOP` *imm* | C | `adrs --` | L: 0 a1 a2 .. aN -- |
| `LEAVE` *imm* | C | `--` | L: -- adrs |
| `WITHIN` | X | `n1\|u1 n2\|u2 n3\|u3 -- f` | n2<=n1<n3? |
| `MOVE` | C | `addr1 addr2 u --` | smart move |
| `DEPTH` | C | `-- +n` | number of items on stack |
| `ENVIRONMENT?` | C | `c-addr u -- false` | system query |
| `WORDS` | X | `--` | list all words in dict. |
| `.S` | X | `--` | print stack contents |
| `COLD` | Z | `--` | cold start Forth system |

<!-- 216 words, generated from the source headers -->

### PC-1500 build only: `camel58p.asm`

In the PC-1500 build these words replace `EMIT`, `KEY?`, `KEY` and `BYE` from `camel58i.asm`, and `CR`, `TYPE` and `ACCEPT` from `camel58h.asm`. That build has 229 words.

| Word | Set | Stack effect | Description |
|---|---|---|---|
| `EMIT` | C | `c --` | Output a character to the LCD (one-line terminal rules above) |
| `CR` | C | `--` | Start a new line (pending. See above) |
| `MORE` | Z | `-- a-addr` | Variable: non-zero → output waits for ENTER before a new line, after `CR` or when the LCD line is full |
| `BREAK` | Z | `i*x --` `R: j*x --` | Show `BREAK`, clear the stacks and return to the keyboard |
| `ONBREAK` | Z | `-- a-addr` | Variable: the xt that runs when ON stops output that waits. The word must not return: it ends with `ABORT` or a `THROW`. `QUIT` sets it to `BREAK` |
| `LCD-LINE` | Z | `-- c-addr u` | The text of the LCD line, up to the current column. It is the kernel's own buffer: the next output changes it |
| `KEY?` | X | `-- f` | True if a key is held now (ROM key scan I). After 8 polls without a key, tells key scan II that the last key is up |
| `KEY` | C | `-- c` | Wait for a key (ROM key scan II), mapped to ASCII. Shows `_` at the next column, see `CARET` |
| `ACCEPT` | C | `c-addr +n -- +n'` | Get a line with the BASIC line editor (ROM main loop and a key hook), at most 80 characters |
| `EXITKEYS` | Z | `-- a-addr` | Variable: 0, or the address of a counted list of key codes that end `ACCEPT`, as ENTER does. A character in the list ends it only as the first key of a line. ◀ or ▶ in the next `ACCEPT` brings back what was typed |
| `ENDKEY` | Z | `-- a-addr` | Variable: the key that ended the last `ACCEPT` (13 = ENTER) |
| `RESULT` | Z | `-- a-addr` | Variable: the LCD column where the result starts, for a space as the first key of `ACCEPT`. 0 by default, 26 = no result |
| `CARET` | Z | `-- a-addr` | Variable: non-zero → `KEY` shows `_` where the next key goes, while the line holds no output |
| `BYE` | X | `i*x --` | Put the BASIC state back and return to BASIC |
| `TYPE` | C | `c-addr u --` | Type a string (ROM `ED00H` per printable run) |
| `PAGE` | X | `--` | Clear the LCD line |
| `AT-XY` | X | `x y --` | Move to column x (0–26). y is ignored: one line |
| `LCD-COL` | Z | `pattern dot --` | Draw one 7-dot column at dot position 0–155 (ROM `EDEFH`) |
| `POWER-OFF` | Z | `--` | ROM auto power-off (`E33FH`). Continues on a blank line after ON and a key |
| `SYSCALL` | Z | `a x y u addr -- a' x' y' u' flags` | Call machine code / a ROM routine with registers A X Y U |
