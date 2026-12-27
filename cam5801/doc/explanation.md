# Explanation: how CamelForth/5801 works, and why

This document explains the design of the LH5801 port of CamelForth/80 v1.2. It covers what was kept from the Z80 original, what the LH5801 forced to change, and what the trade-offs were. The [reference](reference.md) gives the bare facts.

## What CamelForth is

CamelForth is Brad Rodriguez's small ANS Forth (1994–95). It was written to be ported. About 70 **primitives** are in assembly. Everything else, including the compiler, the text interpreter and number conversion, is **high-level Forth** stored as lists of addresses. To port it, you rewrite the primitives and a handful of CPU-dependent words, and carry the high-level part over unchanged.

The port followed that plan:

- `camel80.azm` (primitives) was rewritten by hand as `camel58.asm`.
- `camel80d.azm` (CPU dependencies) became `camel58d.asm` after a few edits.
- `camel80h.azm` (high-level words) was **converted mechanically** by `tools/azm2asx.py` into `camel58h.asm`. Only the CP/M-specific words were then edited.

## Direct threading on the LH5801

CamelForth is **direct-threaded**. A colon definition is a list of execution tokens (xts), and an xt is the address of machine code. The inner interpreter, `NEXT`, fetches the next xt at the instruction pointer (IP), advances IP, and jumps to it.

On the Z80 this is `ld e,(hl) … jp (hl)`. The LH5801 has exactly one way to jump to a computed address: **`STX P`** (P ← X). Everything follows from that:

```
NEXT:  LIN Y      ; A = (Y), Y+1    high byte of the xt
       STA XH
       LIN Y      ;                 low byte
       STA XL
       STX P      ; jump
```

`LIN` (load and increment) is ideal for walking a thread, so **IP = Y**. Because the jump goes through X, **W = X**: X always holds the xt being executed.

For a word that is not a code word, the xt points at a 3-byte **code field** `SJP action`. `SJP` is the LH5801's subroutine call. It pushes the address after itself, which is the parameter field address (PFA), onto the hardware stack S, then jumps to the action. This is the same trick as the Z80's `CALL action`, and it keeps `>BODY` at +3.

## Why S is the return stack

The Z80 version uses SP as the data stack and IX as the return stack. The LH5801 has four 16-bit pointers (X, Y, U, S) and no indexed addressing. X is W and Y is IP, so U and S remain for two stacks.

Making **S the return stack** gives the cheapest possible colon call and return:

```
DOCOLON: POP X     ; the PFA that SJP pushed
         PSH Y     ; save the caller's IP
         STX Y     ; IP = PFA
         NEXT
EXIT:    POP Y
         NEXT
```

`SJP` has already placed the PFA on S, so `DOCOLON` only swaps it with the IP. `>R`, `R>`, `I`, `J` and the DO-loop parameters also use the CPU's own `PSH`/`POP`.

Interrupts, if any, push their frame below the current return-stack top and pop it again. They do no harm.

## Why the top of stack lives in memory

Most Forths keep the top of stack (TOS) in a register. Here, **U points at the TOS in memory** and no register holds it. Two reasons:

1. **There is no register left.** X, Y and S are taken, and U must be the data-stack pointer.
2. **The ALU wants memory operands.** On the LH5801, `AND`, `ORA` and `EOR` exist only in the forms `op (R)`, `op (ab)` and immediate. There is no register-to-register logic. `ADC` and `SBC` do have register forms, but A is the only accumulator. Even with TOS in a register, binary operations would have to go through memory.

With TOS at (U) and the next item at (U+2), a binary operation walks two pointers. Here is `AND`:

```
LAND:  LDX U        ; X -> x2
       INC U
       INC U        ; U -> x1, which becomes the result
       LIN X        ; x2 hi
       AND (U)      ;   AND x1 hi
       SIN U        ;   store, U -> x1 lo
       LDA (X)      ; x2 lo
       AND (U)
       STA (U)
       DEC U        ; U -> result hi
       NEXT
```

The cost falls on the stack shuffles. `DUP` copies 2 bytes, and `SWAP` and `ROT` move bytes through A. Colon calls, on the other hand, are almost free. For CamelForth, where most words are short colon definitions, this is a good trade.

## Why cells are big-endian

The Z80 stores cells little-endian. The LH5801 port stores them **big-endian**, high byte first. Everything the CPU and the tools do is big-endian:

- the assembler's `.dw`, which builds every thread and header;
- the operands of `JMP` and `SJP`;
- `PSH R` and `POP R`, which put RH at the lower address.

As a result, a cell pushed with `PSH X` has the same layout as a cell in memory. `R@`, `I` and `J` can read the return stack like memory, and `RP@` returns a usable address. `LIN Y` naturally fetches the high byte of an xt first.

The price is that additions must start at the higher address, where the low byte is. That is why the primitives step U and X forward and backward instead of streaming through them.

## Flags: what you can rely on

The LH5801 has C, H, Z and V. **There is no sign flag.** Some details matter:

- **Subtraction sets C=1 for "no borrow".** `SBC` is computed as A + ~op + C, so `SEC` comes before a subtraction and `REC` before an addition. For `U<`, "less than" means C=0 after the subtraction.
  - `UM/MOD` keeps the Z80's restoring-division algorithm. Because of the inverted carry, the quotient bits come out true instead of complemented, so the final `CPL` of the Z80 code is gone.
- **The sign comes from bit 7 of A.** It is read with `BII A,#0x80` (which sets Z) or with `SHL` into C. Signed `<` combines V with that bit, as in the Z80 comment: "OV reverses the sense of the sign bit".
- **Some instructions leave flags alone.** `LDA` changes only Z. `STA`, `SIN` and `SDE` change nothing. 16-bit `INC` and `DEC` change nothing. Pointer steps can therefore sit between an `ADC` and the next `ADC`, or between a compare and its branch.
  - `UM*` and `UM/MOD` rely on this: their loop counter is `DEC Y` followed by `LDA YL`, which keeps the carry that links one iteration to the next.
- **Only documented behaviour is used.** The manual says nothing about V and H after shifts, so no primitive reads them there. This follows the project rule that the CPU model is the Sharp manual and nothing more.

## DO-loops

The loop words keep CamelForth's (F83's) trick:

- **`(do)`** pushes a *fudge factor*, `0x8000 − limit`, and then the index plus that fudge. In this form, the loop boundary sits exactly at the signed-overflow point.
- **`(loop)`** adds 1 to the stored index (`SEC`, then `ADC` with 0). **`(+loop)`** adds n. Both test **V**: overflow means the boundary was crossed, so the loop ends. This works in either direction and for any step.
- **`I`** subtracts the fudge back out. **`J`** does the same 4 bytes further up the return stack.

## DOES>

`CREATE` gives a word the code field `SJP DOCREATE`. `DOES>` compiles `(DOES>)`, followed by a code fragment `SJP DODOES` and then the high-level code after `DOES>`.

At run time:

1. `(DOES>)` patches the latest word's code field to `SJP fragment`.
2. When that word later executes, its `SJP` pushes the word's PFA.
3. The fragment's `SJP DODOES` pushes the address of the high-level code.
4. `DODOES` pops both. It puts the PFA on the data stack, saves IP, and continues in the high-level code.

`CONSTANT` and `USER` use the same mechanism with hand-written fragments (`DOCON`, `DOUSER`).

## Why FIND is in assembly

The v1.2 `FIND` is high-level. For each dictionary entry it calls `S=`, `NFA>LFA`, `@` and more, about 300 instructions per entry. With about 216 kernel words, every lookup cost around 70 000 instructions.

Two things made that a problem here:

- **The simulator is slow.** It runs about 170 000 instructions per second, so each unknown word or number took about 0.4 s in ucsim. The Hayes suite would have run for about an hour.
- **The real machine would be slow too.** On a 1.3 MHz PC-1500, it is about 0.4 s per word typed.

`FIND` is therefore a code word now. Its contract is the original's:

- it compares the count byte too, so a word hidden by `HIDE` never matches;
- it walks the same links;
- it returns `xt 1` for an immediate word, `xt -1` for any other word, and `c-addr 0` when the word is not found.

The high-level definition remains as a comment above it.

## Two bugs fixed from v1.2

Running the Hayes core suite exposed two errors in the original high-level source. The Z80 build would show them too.

- **`FM/MOD`.** v1.2 corrected the symmetric quotient whenever *the quotient* was negative. The correct test is: remainder non-zero, and remainder and divisor of different signs. So `-1 S>D 1 FM/MOD` returned `1 -2` instead of `0 -1`.
- **`WHILE` / `REPEAT`.** v1.2 defined `WHILE` as plain `IF` and put the `SWAP` in `REPEAT`. That works for one `WHILE`. ANS allows several, as in `BEGIN … WHILE … WHILE … REPEAT … ELSE … THEN`, and requires `WHILE` to place its forward reference *under* the loop start. Moving the `SWAP` into `WHILE` does that.

Both changes are marked with "LH5801 port" comments in `camel58h.asm`.

## Console I/O, batch and interactive

There is no real terminal yet. Characters go through ucsim's simulator interface (simif), a single memory cell at 0x8000. `'p'` prints a character, `'f'` asks whether input is available, `'r'` reads a character, and `'s'` stops the simulator. The input is a file or device given to ucsim.

simif answers `'f'` with 0 both when nothing has been typed yet and at end of file. A program cannot tell the two cases apart, so there are two images:

- **Batch** (`camel58.ihx`). An answer of 0 is taken as end of input and `KEY` runs `BYE`. This suits scripts and tests: the run ends by itself.
- **Console** (`camel58c.ihx`, built with `INTERACTIVE`). `KEY` waits until input arrives, and you leave with `BYE`. `console.sh` points simif at the terminal and turns off terminal echo, because `ACCEPT` already echoes.

`KEY` returns LF as CR, because `ACCEPT` ends a line on CR (0x0D) while host files and terminals deliver LF. `CR` prints LF only, so transcripts are clean Unix text and can be compared byte for byte.

## The PC-1500 keyboard and display

On the PC-1500, the five terminal words and `ACCEPT` are rewritten in `camel58p.asm` on top of the system ROM.

- `KEY` calls the ROM's "key scan II", which already handles the keyboard matrix, debouncing and auto power-off.
- `EMIT` calls "one character display", which draws the 5×7 font on the LCD.

Because the ROM routines use X, Y and U freely, each call saves the IP (Y) and data-stack pointer (U) around it.

The interesting part is the **display: one line of 26 characters**. CamelForth assumes a scrolling terminal: it echoes input, prints results, then `ok`, and uses `CR` freely. On one line, a naive mapping would wipe each result as soon as the next `CR` or `ok` arrived. `camel58p.asm` uses these rules instead:

- **Each line waits for ENTER, as after `PRINT` in BASIC.** A `CR` only records that a new line is due. When the next output comes, Forth holds the line until ENTER, then clears it. So you can read every line, and the last one stays as the result without a wait. Output without `CR` stays on one line: `7 SQ . 8 .` leaves `49 8` on the LCD.
- **ENTER clears it.** When you press ENTER at the end of an input line, `ACCEPT` clears the LCD. So the output of the line starts at column 0, and `QUIT` prints no space after `ACCEPT`.
- **No `ok`: the RUN mode of BASIC.** `QUIT` prints no `ok`. The output of a line stays on the LCD as the result of a BASIC statement does: `1 2 + .` leaves `3`. A line without output, such as `: SQ DUP * ;`, shows the `>` prompt of BASIC.
- **Typing clears it.** The first character that you type after program output clears the line. You therefore see the result of your last command until you start the next one. In `ACCEPT` the ROM editor does this. For a program that echoes `KEY` with `EMIT`, `KEY` marks the key as about to be echoed, and the echo clears the line.
- **ON stops a program that waits.** The wait reads the keys itself, so it can run the word in `ONBREAK` when it sees ON. By default that is `BREAK`, which shows `BREAK` and returns to the keyboard as an error does. ON does not stop a program that is running without a wait.
- **A full line waits too.** When program output goes past column 26, Forth holds the line until ENTER, then goes on at column 0. Spaces that follow a full line are dropped, so the space that `.` prints does not cause a wait. Typing never waits. `0 MORE !` turns both waits off, like `WAIT 0` in BASIC, for example around `WORDS`.
- **Forth keeps its own column.** The ROM cursor wraps to 0 after the last column, so it cannot tell a full line from an empty one.

### Why ACCEPT runs the line editor of BASIC

A user of the PC-1500 knows the BASIC input line: `_` on the empty cell at the end, a blinking block on a character that the next key replaces, ◀ and ▶, INS, DEL, CL, a window that scrolls over a line of up to 80 characters, and ◀ or ▶ after ENTER to get the last line back. Forth must behave the same, and the safest way is to run the ROM code itself, not a copy of it.

The ROM has no line-input routine that a program can call. The editor is a part of the BASIC main loop (CA7DH–CCC1H): it draws the line (PRGMDISP, E8CAH), waits for a key, and jumps to the handler of the key, which jumps back to the top of the loop. On ENTER, the loop runs the line as BASIC. So `ACCEPT` enters the loop and takes the keys before the loop sees them:

1. `ACCEPT` saves the Forth registers and puts the address of `KHOOK` in the key hook of key scan II (79D4H = 55H, address at 785BH). The expansion module of the PC-1500 uses the same hook for its command history.
2. After output, it jumps into the loop at CA80H, just after the line is drawn, in the mode that BASIC has after it shows a result (7880H = 20H). So the LCD keeps the Forth output until the first key. After a line without output, it sets the line to `>` and the mode to 00H, as BASIC does after a statement such as `CLEAR`, and jumps to CA7DH, where the loop draws the line.
3. The loop calls key scan II, which jumps to `KHOOK`. `KHOOK` reads the key with the rest of key scan II (E24AH) and gives the edit keys back to the ROM. The ROM edits the buffer 7BB0H, draws it, and blinks the cursor.
4. On ENTER, `KHOOK` does not return to the ROM. It removes the hook, puts the Forth registers back, copies the line from 7BB0H, clears the LCD and returns to Forth.

Three details keep it the same as BASIC and safe for Forth:

- After a result, BASIC goes on with the result when the first key is an operator (`+ - * / ^ = < >`): `PRINT 5`, then `+`, gives `5+`. The ROM takes the result from its own number register, so it would put a BASIC number into a Forth line. So for the first character `KHOOK` clears bit 5 of 7880H, and every key starts a new line, an operator too. Only a space is different, because Forth words are separated by spaces. A space as the first key puts the Forth result in the line: the text of the LCD line, without the spaces at its start and end, then the space, with the cursor after it. `5 4 . .` shows `4 5`. Then a space gives the line `4 5 `, and `+ .` and ENTER show `9`. To keep the text, `EMIT` and `TYPE` write each character that they show into `OUTBUF` too.
- `KHOOK` drops the keys that start BASIC actions: ↑, ↓, OFF, F1–F6, RCL, DEF and MODE. A program can ask for some of them with `EXITKEYS`: they then end `ACCEPT`, and `ENDKEY` tells which key it was. `forthsh` uses this for RCL and F5.
- The loop sets S to 784FH, where the return address of BASIC's `CALL` is. Forth's own stacks are at the top of its RAM, so they are safe. But `BYE` must find BASIC as it was, so `RESET` saves the system stack, 7880H–789FH and the buffer 7BB0H, and `BYE` puts them back.

The PC-1500 editor of the ROM is described in more detail in [the PC-1500 line editor](pc1500-editor.md). `tools/cmp_editor.py` types the same keys at the BASIC prompt and in Forth, on the real ROM in Sail, and compares the LCD and the editor state of the ROM.

### TYPE and SYSCALL

`TYPE` is a code word on the PC-1500. Instead of one ROM call per character, it hands each run of printable characters to the ROM's "n character display" (`ED00H`), cut at the end of the line, so the same rules apply at a fraction of the calls.

The other documented routines are reachable through `SYSCALL`. The LH5801 can jump to a computed address only through X (`STX P`), but X is also one of the registers being passed. So `SYSCALL` writes the target into the operand of a `JMP` in RAM, and calls that with `SJP`. The ROM's `RTN` then comes back to `SYSCALL`, which collects A, X, Y, U and the T flags.

These rules are tested on ucsim against a fake ROM (`tests/pcstub.asm`) that implements the documented routine contracts and prints the LCD line. The image also runs on the **real system ROM** in the Sail PC-1500 emulator (`make sail`): `CALL &3800`, interactive definitions, `BYE` back to BASIC and a second `CALL`. Running on a real PC-1500, or on PockEmul, is the remaining check.

## Strictness

The kernel is assembled with `.lh5801`, so only instructions from the Sharp manual are available. It does not use the V register that the SDCC port relies on, or the VEJ F8–FE extensions, even though the project's ucsim build enables V. The image is therefore expected to run unchanged on real hardware and on the project's HDL models.

## PC-1500 status and open points

The PC-1500 build reuses the register model, the threading and every high-level word unchanged. Only configuration and the terminal words differ:

- **Memory.** `KORG` = 3800H and `EM` = 6000H fit a CE-155 module (RAM 3800H–5FFFH). Other modules only need other values.
- **I/O.** `camel58p.asm`: keyboard and LCD through the system ROM, the line editor of BASIC for `ACCEPT`, plus `PAGE`, `AT-XY`, `LCD-COL`, `POWER-OFF`, `SYSCALL` and `CARET`.
- **Entry and exit.** BASIC starts Forth with `CALL &3800`, and `BYE` returns to it.
- **Ports.** `PC@` and `PC!` address the ME1 bank, where the LH5810 and the other peripherals live.

Checked on the real system ROM, in the Sail PC-1500 emulator (`make sail`):

- **Start, use and exit.** The cold start of BASIC (`NEW0?`, then DEL) leaves the kernel preloaded at 3800H intact. `CALL &3800` shows the banner, words run, `BYE` returns to BASIC, and `CALL &3800` enters again.
- **Shifted characters.** `:` and `;` (SHIFT then the key) work in a typed line: `: SQ DUP * ;` defines a word. For `KEY`, see SHIFT in the [key codes](reference.md#pc-1500-keyboard-and-display).
- **Line editor.** `tools/cmp_editor.py` gives the same LCD and the same editor state as BASIC for typing, scrolling, ◀ and ▶, INS, DEL, CL, ON, SHIFT, a full line of 80 characters, and the last line after ENTER.
- **BYE.** After `CALL &3800`, a session and `BYE`, the system RAM 7800H–7BFFH is the same as after a `CALL` of a bare `RTN`, except 7875H (the LCD column) and three bytes that BASIC writes later.
- **CE-155 RAM.** Stores into 4800H–5FFFH land in the module.

Still open:

- **A run on PockEmul and on a real machine.** The Sail emulator models the CPU, the keyboard and the LCD, but not the timing or the other peripherals.
- **Stack.** The return stack (S) lies at the top of Forth's RAM, and the ROM and its interrupt handlers push onto it. The depth they need is not documented.
- **BASIC coexistence.** The kernel overwrites the start of the BASIC program area.
- **Loading.** On the Sail emulator, `--load` writes `camel58pc.bin` into the CE-155 RAM before the CPU starts. On PockEmul (a memory load) or a real machine (a tape image for `CLOAD M`), the way is still to be settled.
