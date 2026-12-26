# forthsh

A Forth development UI for a **26×1 character display** and a standard
keyboard. On the PC-1500 it runs on **CamelForth/5801** ([../cam5801](../cam5801/README.lh5801.md)).
It was written for CamelForth/Z80 v1.2 (cam80-12), and the tests on a PC
still model that kernel. It provides a
one-line RUN shell and a block editor that views a 64-character source
line through an 18-character window, so you can edit, save, load and test
without a terminal.

| Document | Audience |
|----------|----------|
| [USER_GUIDE.md](USER_GUIDE.md) | How to use RUN, editor, blocks, and keys (with diagrams) |
| [RATIONALE.md](RATIONALE.md) | Why the UI is shaped this way. Proposal vs shipped features |
| [PLAN.md](PLAN.md) | Layout constants, modules, implementation status |
| [docs/REFERENCE-VIEWPORT.md](docs/REFERENCE-VIEWPORT.md) | Historical CamelForth sample (not loaded) |
| [note.txt](note.txt) | Redirect stub (content moved to the files above) |

To run it on the PC-1500 in the Sail emulator: `make sail` (see
[Running on the PC-1500](#running-on-the-pc-1500-sail-emulator)).

## Loading

Load the sources in this order (each file uses words from the previous ones):

```
constants catch blocks line26 vp-core vp-show vp-edit vp-nav vp-keys shell capture
```

`tools/bundle.sh` (on Windows, `powershell -File tools\bundle.ps1`) writes them, in that order, to a single
`forthsh.fs`. Then start the UI:

```
FORTH-SHELL
```

The dictionary grows by about 19 KB. About 7 KB of that is buffers: the
4 KiB RAM disk, a 1 KiB undo copy, the 1 KiB block buffer, and the line
buffers. To save memory, shrink `RAM-BLOCKS` in `blocks.fs` once real
storage is attached.

## What camel80d must provide

forthsh uses only these kernel words for I/O:

- **Output** (`EMIT`, `TYPE`, `CR`, `PAGE`, `AT-XY`, `LCD-LINE`, `MORE`,
  `ONBREAK`): the
  one-line display of cam5801 on the PC-1500. Each refresh is `0 0 AT-XY`
  followed by exactly 26 characters, which must not wait or scroll. Output
  of a program waits for ENTER before a new line (see
  [reference](../cam5801/doc/reference.md#pc-1500-keyboard-and-display)).
- **`KEY`**: returns ASCII for normal keys, plus these bytes for special keys:

  | Key | Byte | Key | Byte |
  |---|---|---|---|
  | Up | 128 | End | 133 |
  | Down | 129 | PgUp | 134 |
  | Left | 130 | PgDn | 135 |
  | Right | 131 | Del | 136 |
  | Home | 132 | Ins | 137 |

  It must also deliver Enter 13, Esc 27, Backspace 8 (or rubout 127),
  Tab 9, Ctrl-E 5 and Ctrl-S 19.
- **`KEY?`**: returns true when a key is waiting. It is polled to blink the
  cursor. Set `0 BLINK-RATE !` for a steady cursor. Otherwise tune the
  value (polls per blink phase) to the CPU speed.

- **`ACCEPT`**: the line editor of the RUN line. It must keep the display
  until the first key, and follow the variables `EXITKEYS`, `ENDKEY` and
  `RESULT`, as in cam5801
  ([reference](../cam5801/doc/reference.md#pc-1500-build-only-camel58pasm)).

To check the keyboard mapping, run `KEY-TEST`. It shows the byte value of
each key you press. Esc ends it.

## Block storage

cam80-12 has no `BLOCK`, so `blocks.fs` provides `BLOCK`, `BUFFER`,
`UPDATE`, `SAVE-BUFFERS`, `EMPTY-BUFFERS` and `FLUSH`, with a single
1 KiB buffer that is written back when it is dirty. `LOAD` and `THRU`
are in `shell.fs`. Blocks are numbered from 1 to `#BLOCKS`. Any other
number gives error -35.

By default, storage is a RAM disk of 4 blocks, lost at power-off. To use
real storage, install two words, each `( a-addr u -- )`, that read or write
the 1 KiB buffer at a-addr for block u:

```
' EE-READ 'BLK-READ !   ' EE-WRITE 'BLK-WRITE !   64 #BLOCKS !
```

To clear a block, use `1 BLOCK 1024 BL FILL UPDATE`, because the kernel has
no `ERASE`.

## RUN line

Step-by-step usage: [USER_GUIDE.md: RUN line](USER_GUIDE.md#run-line-type-run-see-the-stack).

```
3     7 25                  the stack, then the output of the last line
0       >                   no output
0       ]                   no output, inside a definition
5 SQUARE ._                 typing: the line editor of the PC-1500
 -13 SQUAR ?                error: code, offending word, message
?SQUAR? near SQUARE         help
```

- Columns 0–6 are the stack: the depth (`+` if 10 or more), then the top
  item right-justified in 6 characters (`######` if it doesn't fit).
- Program output shows on the whole display while the program runs. As with
  `PRINT` in BASIC, each line stays until ENTER when more output follows.
  `0 MORE !` turns the waiting off. ON stops the program (error -28), and
  the stack is as it was before the line.
- The last line of the output then shows from column 8, after the stack. If
  it is longer than 18 characters, it has the whole display, and F5 shows
  the stack instead.
- The first key you type clears all this, and the line has the whole
  display. The kernel `ACCEPT` reads it. On the PC-1500 that is the line
  editor of the ROM, so the cursor, the keys, the limit of 80 characters
  and the scrolling are those of the RUN mode of BASIC (see
  [the PC-1500 line editor](../cam5801/doc/pc1500-editor.md)).

| Key | Action |
|---|---|
| ENTER | interpret the line |
| ◀ ▶ | move the cursor. As the first key: bring back the last line |
| SHIFT ▶ (INS), SHIFT ◀ (DEL) | insert a space, delete the character at the cursor |
| CL | clear the line |
| Space, as the first key | go on with the output of the last line |
| F5 | show the next stack item, with its index (`#1`) |
| RCL | open the editor (at a LOAD error, or at a definition shown by HELP) |
| H, as the first key | on the ERR line: help for the word that failed |

RCL and F5 do not run what you have typed. ◀ or ▶ brings it back afterwards.

Words for the RUN line:

- `HELP name` shows the source line of a block definition (`: name` in any
  block), or what the dictionary knows about a kernel word, or the nearest
  name if the word is unknown.
- `E` opens the editor at its last position. `n VP-EDIT` opens it at block n.
- `n LOAD` and `a b THRU` load blocks.
- `EXIT-SHELL` returns to the kernel prompt.

## Editor

```
E*01:03 : SQUARE DUP * ;
```

- Column 0 is the mode: `E` for commands, `I` for insert, `O` for
  overwrite.
- Column 1 is `*` when the block has unsaved changes.
- Columns 2–6 show block:line, or `#nnnn` while a count is being typed.
- The window scrolls horizontally to keep the cursor visible.
- **Command mode** uses **arrow keys** for motion and **upper-case**
  letters for commands (hold Shift). Lower-case command letters are
  ignored. In **I** / **O** you still type source with normal case.

Full workflows and tables: [USER_GUIDE.md](USER_GUIDE.md#block-editor-one-line-many-commands).

| Key | Action | Key | Action |
|---|---|---|---|
| ← ↓ ↑ → | left, down, up, right | **I** / **R** | insert / overwrite text (Esc ends) |
| 0 | line start | **A** | append at the end of the line |
| **D** | delete the character | **X** | delete to the end of the line |
| **O** | open a new line below | **K** | kill the line into the yank buffer |
| **Y** | yank the line | **P** | put the yank buffer below the line |
| **U** | undo (U again redoes) | **S** or Ctrl-S | save |
| **+** / **-** | next / previous block | digits **G** | go to line *n* |
| digits **B** | go to block *n* | **M** / **'** | set mark / go to mark |
| **/** | search for text | **W** | find the definition `: word` |
| **N** | repeat the search | **H** | help for the word under the cursor |
| **L** | save, load this block, go to RUN | **Q**, Esc, Ctrl-E | back to RUN |

- Arrows, Home, End, PgUp, PgDn, Del, Ins (which toggles insert and
  overwrite) and Ctrl-S work in every mode.
- Moving up from line 0 or down from line 15 continues into the
  neighbouring block.
- Undo restores the line as it was when you started editing it, or the
  block as it was before the last line insert or delete.

If a LOAD fails, the ERR line shows the error, and Ctrl-E opens the editor
on the failing line, with the cursor on the word that failed.

## Limitations

- **Kernel words compiled before forthsh still call the kernel `ABORT`.**
  `capture.fs` makes `ABORT`, `ABORT"` and `'` throw, so errors in your
  code stay in the shell. But a kernel-internal abort, for example inside
  the kernel's own `INTERPRET` or `'`, returns to the kernel `QUIT` and
  clears the data stack. Type `FORTH-SHELL` straight away to resume;
  blocks and the editor position are kept.
- `capture.fs` shadows `U. . .S ABORT ABORT" ' [']`. Code compiled before it
  loaded keeps using the kernel versions.
- In `HEX`, the word `E` hides the hexadecimal number E. Type `0E` instead.
- Errors inside a definition leave it unfinished, and smudged. Redefine it.

## Running on the PC-1500 (Sail emulator)

`make sail` runs forthsh on the real PC-1500 ROM in the project's Sail
emulator (`sail5801`), on CamelForth/5801 (`../cam5801`):

```sh
cd forth5801/forthsh
make sail      # then: ON (F12), DEL, and type  CALL &0  in BASIC
```

forthsh needs about 18 KB of dictionary, more than a CE-155 module holds,
so Sail runs with its extended RAM (`XRAM=1`, a development option, not a
real module). That puts RAM at 0000H-3FFFH, 4800H-6FFFH and 8000H-BFFFH.

The build is done once and kept:

1. `make -C ../cam5801 pc1500x` builds `camel58px` (kernel at 0000H,
   `CALL &0`, source text at 8000H interpreted by `COLD`) and
   `camel58pxb` (the same kernel on a fake ROM, for ucsim).
2. `tools/pc1500img.py` compiles forthsh on `camel58pxb` with ucsim (about
   1.5 minutes). The sources are loaded in the usual order, with
   `src/pc1500.fs` right after `constants.fs`. It writes `forthsh.img`
   (kernel + dictionary, for 0000H) and `forthsh.boot` (the line
   `FORTH-SHELL`, for 8000H). It stops if a line of the source
   gives an error. `forthsh.log` holds the LCD of each line.
3. Sail loads both files before the first instruction, so `CALL &0`
   starts the RUN line at once.

`make test-pc1500` runs the image on ucsim with the fake ROM, types
`tests/pc1500.keys` and compares the LCD with `tests/pc1500.expected`.

`src/pc1500.fs` adapts forthsh to the PC-1500 without changing the other
sources:

- **Keys.** The cam5801 `KEY` returns every code of the ROM key scan
  (manual 4-4, key code chart). SHIFT (01H) and the next key arrive
  separately: forthsh reads them as a pair. SHIFT and a key with a shifted
  legend gives that character. SHIFT and any other control key gives 100H
  plus its code (DEL and INS). The `K-*` constants use these codes (see
  the table in USER_GUIDE.md).

## Testing on a PC

`tools/camelsim.py` models the parts of CamelForth/Z80 v1.2 that forthsh
uses: the header layout, the memory stacks, `WORD`/`FIND`/`?NUMBER`, a
26-column display, and scripted keys. It fills RAM with garbage, so a
variable that is used without being initialized shows up the way it would
on hardware. `tests/test_forthsh.py` drives the shell and editor with key
scripts and checks the display:

```
python -m unittest discover tests
```
