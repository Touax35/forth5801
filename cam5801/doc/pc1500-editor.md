# The PC-1500 line editor and ACCEPT

This page describes the line editor of the PC-1500 ROM, as far as `ACCEPT` uses it. The addresses are from `lhconf/rom/pc1500/PC-1500.ROM`. Get a listing with:

```sh
lhTools/lhdump -O C000 -c C000 -o rom.lst lhconf/rom/pc1500/PC-1500.ROM
```

The listing uses Z80-like names for the LH5801 registers: BC is X, DE is Y, HL is U. Each fact below was also checked at the BASIC prompt in the Sail PC-1500 emulator.

## The editor is the BASIC main loop

The ROM has no routine that reads a line and returns. The editor is a part of the BASIC main loop:

| Address | What it does |
|---|---|
| CA7DH | Calls PRGMDISP (E8CAH): draws the line and the cursor |
| CA80H | Clears 789CH/789DH (the line number) and bit 0 of 764EH |
| CA8CH | Sets S = 784FH |
| CA8FH | Calls key scan II (E243H) |
| CAAEH | A character (20H and up): CE4AH puts it in the buffer, then back to CA7DH |
| CADFH | A control key: jumps through the table at C38BH, one address for each code 00H–0FH. Codes 10H–1FH use the same table (1CH as 04H, 1DH as 05H, 18H as 00H) |

Each handler ends with a jump to CA7DH. ENTER (0DH, CCC1H) runs the line as BASIC.

## The state of the editor

| Address | Meaning |
|---|---|
| 7BB0H–7BFFH | The input buffer, 80 bytes. The line ends with 0DH |
| Y | The cursor: an address in 7BB0H. It stays in Y from one pass of the loop to the next |
| 7880H | The input mode. 00H at the `>` prompt. 40H while a line is typed. 50H after ◀ or ▶ brought back the last line. 20H after a statement such as `A=5` or `PRINT 5` showed a result. 14H after a calculator line such as `1+2` |
| 7A08H–7A21H | The 26 characters that PRGMDISP put on the LCD. 00H after the end of the line |
| 787BH | The cursor cell: the low byte of its address in 7A08H. The column is 787BH − 08H |
| 787CH | Bit 0: the cursor blinks. Bit 7: the block is shown now |
| 787DH | The character under the cursor |
| 787EH/787FH | The LCD address of the cursor cell |

## The cursor and the window

PRGMDISP (E8CAH) draws the line from 7BB0H into 7A08H, then on the LCD with ED00H. Its end (E9F9H) draws the cursor:

- At the end of the line (on the 0DH), a steady `_` (5FH). Bits 0 and 7 of 787CH are cleared.
- On a character, a black block (7FH). Bits 0 and 7 of 787CH are set, and key scan II blinks the cell in its wait loop (E315H–E338H). When the count in 7B0DH runs over, it shows 7FH or the character in 787DH, at the address in 787EH.

The window follows the cursor. Its start is the cursor index − 25, or 0 if that is less than 0. So the cursor cell is at most in column 25.

## The keys

| Key | Code | Handler | In a typed line (7880H bit 6 set) |
|---|---|---|---|
| A character | 20H and up | CE4AH, CE10H | Puts it at the cursor, over the old character, and moves the cursor right. A full buffer (80 characters) takes no more |
| ◀ | 08H | CC22H | Cursor left. Sets bit 6 of 7B0EH (key repeat) |
| ▶ | 0CH | CBE4H | Cursor right, not past the end. Sets bit 6 of 7B0EH |
| INS | 1CH | CBC7H | Inserts a space at the cursor |
| DEL | 1DH | CBCFH, CE38H | Deletes the character at the cursor |
| CL | 18H | CA64H | Clears the line |
| ENTER | 0DH | CCC1H | Runs the line |

After a result (7880H bit 5 set):

- A character starts a new line (CE4AH clears the buffer with D02BH). But an operator first puts the result in front: `PRINT 5`, then `+`, gives `5+` (CE5DH–CE77H).
- ◀ brings back the last line with the cursor after its end (Y is after the 0DH when BASIC has run a line).
- ▶ brings back the last line with the cursor on its first character.

## The key hook

Key scan II starts at E243H with a test: if (79D4H) = 55H, it jumps to the address in 785BH/785CH (E2B7H). Before the jump it disables interrupts, and it sets PV to bit 0 of the address. GETKEY at E24AH is the rest of key scan II, without the test. The expansion module of the PC-1500 uses this hook for its command history.

## How ACCEPT uses it

`ACCEPT` (in `camel58p.asm`) does these steps:

1. It saves the Forth registers, saves the old hook and sets the hook to `KHOOK`.
2. If the last line printed something, it sets 7880H = 20H (a result is shown) and Y = after the 0DH of the last line in 7BB0H. Then it jumps to CA80H, after PRGMDISP, so the LCD keeps the Forth output. If the last line printed nothing, it does what BASIC does after a statement without output: 7BB0H = `>` and 0DH, 7880H = 00H, Y = 7BB1H. Then it jumps to CA7DH, and PRGMDISP draws `>`. ◀ and ▶ then do not bring back the last line, as in BASIC.
3. `KHOOK` turns interrupts on, as key scan II without a hook leaves them, and calls GETKEY. If there was an old hook, it calls that instead, as key scan II would.
4. `KHOOK` gives the ROM these keys: characters, SHIFT, SML, ◀, ▶, ON, CL, INS and DEL. It drops the others, because they start BASIC actions. But a key in the `EXITKEYS` list ends the line, as in step 5, and `ENDKEY` holds its code. For the first character after a result, it clears bit 5 of 7880H, so that BASIC does not put its own last result into the Forth line. So an operator of the ROM table at C3ABH (`+ - * / ^ = < >`) starts a new line, as any other character does. If the character is a space, `KHOOK` puts the Forth result in 7BB0H: the text of the LCD line (a copy in `OUTBUF`), from the column in `RESULT`, without the spaces at its start and end. It sets 7880H = 40H and Y = after the result. The ROM then puts the space at Y, as it puts the operator after its own copy (CE77H–CE81H). This works because key scan II keeps Y, and the loop uses Y as the cursor.
5. On ENTER, it removes the hook and clears the blink bits of 787CH. It copies the line from 7BB0H to the Forth buffer. Then it clears the LCD and sets the Forth column to 0, so the output of the line starts on a blank line. BASIC keeps the line on the LCD after ENTER. Forth does not.

The line stays in 7BB0H, so ◀ or ▶ as the first key of the next line brings it back, as in BASIC.

The loop sets S to 784FH, which is where BASIC's `CALL` left its return address. Forth's stacks are elsewhere, so only BASIC needs care: `RESET` saves 7800H–784FH, 7880H–789FH and 7BB0H–7BFFH, and `BYE` puts them back.

## How it is checked

- `tools/cmp_editor.py` runs each key sequence twice in the Sail emulator on the real ROM: at the BASIC prompt, and in Forth after `CALL &3800`. The LCD line, 7A08H–7A21H, the cursor cell, the blink bit and the character under the cursor must be the same. The blink phase depends on timing, so the cursor cell is masked on the LCD. The cases cover typing (30, 36, 79 and 80 characters), ◀ and ▶ over the window edge, overwrite, INS, DEL, CL, ON, SHIFT, SML, and ◀ and ▶ after ENTER.
- `make quick` runs `ACCEPT` on ucsim, on a stand-in for the BASIC loop in `tests/pcstub.asm`. It checks the hook, the copy of the line and the Forth state, not the scrolling.

The checks found two limits of the emulator setup. `NEW0` clears the RAM that holds the Forth image, so the tests use `NEW`. With `NEW`, a BASIC line with `:` gives ERROR 1, so a line such as `CALL &3800:PRINT 42` could not be tested. Instead, a test compares the system RAM after `CALL &3800`, a session and `BYE` with the RAM after a `CALL` of a bare `RTN`.
