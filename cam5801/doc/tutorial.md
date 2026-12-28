# Tutorial: your first CamelForth/5801 session

This tutorial builds the Forth system, starts it, has you type a few words, shows the PC-1500 version on the simulator, and then runs the test suite. It takes about 15 minutes, most of it the test run at the end. You need no Forth experience.

**Before you start.** You need the toolchain of the sibling repositories: `sdaslh5801` and `sdld` (`sdcc-pc1500/sdcc/bin/`, built) and `ucsim_lh5801` (`ucsim5801/build/src/sims/lh5801.src/`, built). If they are missing, build those repositories first. You also need `python3` and GNU-compatible `make`. The system `make` 3.81 is fine here.

All commands run from the port's directory:

```sh
cd forth5801/cam5801
```

## 1. Build

```sh
make
```

This assembles two images from the same sources:

- `camel58.ihx` is the **batch** image. It reads a file and stops at the end of it.
- `camel58c.ihx` is the **console** image. It waits for you to type.

Check the size:

```sh
make size
```
```
6009 bytes (without reset vector)
```

The exact number changes as the kernel changes.

## 2. Start an interactive session

```sh
make console
```

After a moment you see the banner:

```
LH5801 CamelForth v1.2 (2026)
```

Type a line and press Enter:

```
1 2 + .
```

Forth echoes what you typed and prints the result:

```
1 2 + . 3
ok
```

Here is what happened. `1` and `2` were pushed on the data stack, `+` added them, and `.` printed the top of the stack. `ok` means the line was processed without error. CamelForth prints it at the start of the next line.

> **Words are UPPER CASE.** CamelForth is case-sensitive: `dup` is unknown, `DUP` works.

## 3. Define a word

```
: SQUARE DUP * ;
7 SQUARE .
```

The screen shows:

```
: SQUARE DUP * ;
ok 7 SQUARE . 49
ok
```

`:` starts a definition named `SQUARE` and `;` ends it. The new word is used like any built-in word.

Now try a loop:

```
: COUNTDOWN 0 SWAP DO I . -1 +LOOP ;
5 COUNTDOWN
```

The screen shows:

```
: COUNTDOWN 0 SWAP DO I . -1 +LOOP ;
ok 5 COUNTDOWN 5 4 3 2 1 0
ok
```

A few more things to try:

```
HEX FF . DECIMAL         \ prints FF: BASE is now 16, then back to 10
1 2 3 .S                 \ shows the stack: 1 2 3
WORDS                    \ lists every word in the dictionary
```

Do not type the `\ …` comments: the kernel has no `\` word (see the [reference](reference.md#not-in-the-kernel)).

If you type a word that does not exist, for example `FOO`, Forth prints `FOO?`. It then empties the stack and waits for the next line.

## 4. Leave

```
BYE
```

`BYE` stops the simulator and returns you to the shell. If something hangs, press Ctrl-C. The terminal settings are restored either way.

## 5. Run a program from a file

Create a file `hello.fth`:

```forth
: HELLO ." Hello from the LH5801" CR ;
HELLO
3 4 * .
```

Run it with the batch image:

```sh
make run IN=hello.fth
```
```
LH5801 CamelForth v1.2 (2026)
: HELLO ." Hello from the LH5801" CR ;
ok HELLO Hello from the LH5801

ok 3 4 * . 12
ok
```

The batch image echoes each input line, so the output is a transcript. When the file ends, Forth stops by itself.

## 6. Try the PC-1500 version on the simulator

On the PC-1500 there is no host terminal. Forth talks to the keyboard and to the one-line, 26-character LCD through the machine's ROM routines. You can watch that behaviour on ucsim with an image that includes a **fake ROM**. Its keys come from a file, and it prints the LCD line, between `[` and `]`, each time Forth waits for your next line.

```sh
make camel58pt.ihx
printf '1 2 + .\n: SQUARE DUP * ;\n7 SQUARE .\nPAGE 10 0 AT-XY 42 EMIT\nBYE\n' > lcd.txt
tools/runforth.sh ../../ucsim5801/build/src/sims/lh5801.src/ucsim_lh5801 camel58pt.ihx lcd.txt
```
```
[3                         ]
[>                         ]
[49                        ]
[          *               ]
[back in BASIC]
```

Each line is the 26-character display. ENTER clears the line that you typed, and its result stays visible until you start typing the next line. There is no `ok`. A line without output, such as the definition of `SQUARE`, shows the `>` prompt. `PAGE` cleared the display, and `AT-XY` moved to column 10.

`BYE` returns to BASIC. Here the fake ROM stands in for BASIC.

To try it on the **real ROM**, run `make sail`. It opens the Sail PC-1500 emulator with the kernel already in a CE-155 module. Press ON (F12), then DEL, then type `CALL &3800` and ENTER. See [On the Sail PC-1500 emulator](howto.md#on-the-sail-pc-1500-emulator). To run on a real PC-1500, see [Run Forth on a PC-1500](howto.md#run-forth-on-a-pc-1500).

## 7. Run the tests

The quick suite takes about 30 seconds:

```sh
make quick
```
```
PASS  smoke
PASS  sanity
PASS  pc1500 (LCD/keyboard on fake ROM)
PASS  autoload (source text at COLD)
PASS  case defining
PASS  case divide
PASS  case loops
PASS  case stack
PASS  case strings
```

The full suite takes about 10 minutes, because the simulator is slow. It also needs the Sail emulator (`make build` in `sail5801`) and the PC-1500 ROM:

```sh
make test
```
```
PASS  smoke
PASS  sanity
PASS  pc1500 (LCD/keyboard on fake ROM)
PASS  autoload (source text at COLD)
PASS  case defining
PASS  case divide
PASS  case loops
PASS  case stack
PASS  case strings
PASS  sail add
PASS  sail bye
PASS  sail emit
PASS  sail sq
PASS  sail typed
PASS  arith
PASS  core (Hayes)
```

`core (Hayes)` is the standard ANS Forth core-word test suite. Passing it means the port behaves like a standard Forth.

## Where next

- To get specific jobs done, read the [how-to guides](howto.md).
- To look up a word, a file or an address, use the [reference](reference.md).
- To learn how it works inside and why it is built this way, read the [explanation](explanation.md).
