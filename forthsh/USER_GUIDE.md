# forthsh: User Guide

**forthsh** is a complete Forth development environment on a **single 26-character display** and a normal keyboard. You type and run Forth on the **RUN** line, edit source in **blocks** (16 lines × 64 characters each), save to storage, and load again: without a serial terminal or full-screen editor.

This guide is for **you**, the person at the keyboard.

| Doc | Use it for |
|-----|------------|
| [README.md](README.md) | Load order, bundling `forthsh.fs`, `KEY` byte codes, limitations |
| [PLAN.md](PLAN.md) | Architecture, constants, file map, implementation status |
| [RATIONALE.md](RATIONALE.md) | Design goals and deferred features |
| [docs/REFERENCE-VIEWPORT.md](docs/REFERENCE-VIEWPORT.md) | Sample CamelForth viewport (reference only) |

---

## What you see

Everything happens on **one physical row** of 26 characters. The row is always padded to full width. A blinking `_` marks where the next character will go (when the UI shows a cursor). On the RUN line, the cursor is that of the PC-1500: a steady `_` at the end of the line, a blinking block on a character.

```text
|<---------- 26 characters ----------->|
| prefix | visible source or I/O text  |
| 6–8 ch |        18–20 ch             |
```

Behind the scenes, each **block** holds up to **16 lines** of **64 characters** of source. The editor shows one line at a time through an **18-character window** that scrolls horizontally as you move the cursor.

```mermaid
flowchart LR
  subgraph block["Block N (1024 bytes)"]
    L0["Line 0 · 64 chars"]
    L1["Line 1"]
    dots["…"]
    L15["Line 15"]
  end
  subgraph screen["26-char display"]
    P["Status prefix"]
    V["18-char viewport"]
  end
  L0 --> V
  P --> screen
```

---

## Starting a session

After the forthsh sources are loaded on your board, start the UI with:

```forth
FORTH-SHELL
```

You land on the **RUN** line. To leave the shell and return to the raw kernel prompt:

```forth
EXIT-SHELL
```

(Type that on the RUN line.)

---

## On the PC-1500

On the PC-1500 (`make sail`, see README.md), forthsh starts by itself
after `CALL &0`. The keyboard has no Esc, Tab or Ctrl keys, so the
actions use these PC-1500 keys. SHIFT is pressed and released before the
key, as in BASIC.

| Action | PC-1500 key | Sail (host) key |
|---|---|---|
| ↑ ↓ ← → | ↑ ↓ ◀ ▶ | arrows |
| Del | SHIFT ◀ (DEL) | Delete |
| Ins | SHIFT ▶ (INS) | Insert |
| Esc | CL | F7 |
| Backspace (editor only) | MODE | F8 |
| Ctrl-E (editor) | RCL | F11 |
| Ctrl-S (save) | DEF | F9 |
| Home / End | F1 / F2 | F1 / F2 |
| PgUp / PgDn | F3 / F4 | F3 / F4 |
| Tab (next stack item) | F5 | F5 |
| Enter | ENTER | Return |

Characters that are printed above a key need SHIFT first:
`! " # $ % &` are SHIFT F1-F6, `<` `>` SHIFT ( ), `?` SHIFT /, `:` SHIFT *,
`,` SHIFT -, `;` SHIFT +, `@` SHIFT =, `^` SHIFT SPACE. Sail sends
SHIFT for you when you type these characters on the host keyboard.

---

## The four faces of the display

The shell switches between four layouts on the same 26 columns:

| Mode | Prefix (left) | Rest of the line |
|------|---------------|------------------|
| **RUN** | Stack depth + top value | Output, `>` or `]`. What you type takes the whole line |
| **EDIT** | `E`/`I`/`O`, dirty `*`, block:line | Sliding view into the current 64-char line |
| **ERR** | Error code | Unknown word or short message |
| **HELP** | `?` + name | Definition text or dictionary hint |

```mermaid
stateDiagram-v2
  [*] --> RUN
  RUN --> EDIT: Ctrl-E or E
  RUN --> ERR: bad interpret
  RUN --> HELP: HELP word
  ERR --> RUN: Esc / Enter
  ERR --> HELP: H or ?
  ERR --> EDIT: Ctrl-E
  HELP --> RUN: Esc / Enter
  HELP --> EDIT: Ctrl-E
  EDIT --> RUN: Esc Q Ctrl-E L
```

---

## RUN line: type, run, see the stack

### Reading the line

After ENTER, the display shows the stack and the output:

```text
0       25                    after "5 SQUARE ."
3    20 #1                    F5: showing the 2nd stack item
0       >                     no output
0       ]                     inside a definition, after : FOO ...
3     3 1 2 3                 after "1 2 3 .S"
```

| Columns | Meaning |
|---------|---------|
| 0 | Stack **depth** (`0`–`9`, or `+` if 10 or more) |
| 1–6 | One stack item, right-justified (`######` if it does not fit) |
| 8–25 | The last line of the program output, or `>`, or `]` while compiling |

While a program runs, its output has the whole display. As with `PRINT` in BASIC, each line stays until you press ENTER when more output follows. So does a line that is followed by an error or by the editor. ON stops the program instead. `0 MORE !` turns the waiting off, and `1 MORE !` turns it on.

If the last line is longer than 18 characters, it hides the stack. F5 then shows the stack.

The first key you type clears the display. The line then has all 26 columns, and you type it as in the RUN mode of BASIC.

### RUN keys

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

SML, SHIFT and a letter, and ON also work as in BASIC. MODE, ↑ and ↓ do nothing on the RUN line.

Forth on the RUN line is normal Forth: definitions with `: … ;`, numbers, `.`, `LOAD`, `THRU`, `HELP`, `E`, `n VP-EDIT`, and so on.

### Useful RUN words

| Word | What it does |
|------|----------------|
| `HELP name` | One-line help (from blocks, dictionary, or nearest name) |
| `E` | Editor at last position (same as finishing a previous edit session) |
| `n VP-EDIT` | Editor at block `n`, line 0 |
| `n LOAD` | Load block `n` |
| `a b THRU` | Load blocks `a` through `b` |

---

## Block editor: one line, many commands

Open the editor with **Ctrl-E** from RUN, or **`E`** / **`n VP-EDIT`** on the RUN line.

### Reading the EDIT line

Example:

```text
E*01:03 : SQUARE DUP * ;
 ^ ^^^^^ ^^^^^^^^^^^^^^^^^^^
 |   |         18-char window into 64-char line 0 of block 1
 |   block:line (or #1234 while typing a number prefix)
 * = unsaved changes in this block
E = command mode (not typing text)
```

| Char | Meaning |
|------|---------|
| **E** | **Command** mode: single-letter commands (and digits for counts) |
| **I** | **Insert**: characters shift the rest of the line right |
| **O** | **Overwrite**: characters replace in place |
| **\*** (column 2) | This block has edits not yet written to storage |
| **`01:03`** | Block 1, line 3 (zero-based line 3 = 4th line) |
| **`#  12`** | You typed `1` `2` as a numeric prefix (used with **G** or **B**) |

Long lines scroll: only 18 characters are visible. **Home** / **End** and **←** / **→** move the cursor and the window follows.

### Two editing sub-modes

```mermaid
flowchart TB
  CMD["Command mode E"]
  INS["Insert mode I"]
  OVR["Overwrite mode O"]
  CMD -->|"I"| INS
  CMD -->|"R"| OVR
  INS -->|"Esc"| CMD
  OVR -->|"Esc"| CMD
```

- In **I** or **O**, printable keys edit text. **Esc** returns to **E**.
- **Enter** in text mode: move to the **next line**, cursor at column 0 (handy for multi-line definitions).
- Command letters are **upper case** (use Shift). Lowercase command letters are ignored in command mode.
- **Arrows**, **Home**, **End**, **PgUp**, **PgDn**, **Del**, **Ins**, **Ctrl-S**, and **Ctrl-E** work in **both** command and text modes.

### Movement (always available)

| Key | Action |
|-----|--------|
| **← → ↑ ↓** | Left, right. Up/down **line** (wraps to prev/next block at edges) |
| **Home** | Start of line |
| **End** | End of meaningful text on the line |
| **PgUp** / **PgDn** | Previous / next **block** (line 0) |
| **Del** | Delete character under cursor |
| **Ins** | Toggle insert vs overwrite |
| **0** (no count pending) | Home |

### Command mode: letters (upper case)

| Key | Action |
|-----|--------|
| **I** / **R** | Enter insert / overwrite text mode |
| **A** | Append at end of line (starts insert) |
| **D** | Delete one character under cursor |
| **X** | Delete from cursor to end of line |
| **K** | Kill whole line (saved for yank) |
| **Y** | Copy current line to yank buffer |
| **P** | Put yank buffer as new line below |
| **O** | Open blank line below and edit |
| **U** | Undo (toggle with last snapshot. **U** again can redo) |
| **S** | Save block to storage |
| **L** | Save, **load** this block on RUN, return to RUN |
| **H** | Help for word under cursor (then RUN HELP view) |
| **Q** | Quit to RUN (no load) |
| **M** / **'** | Set mark / jump to mark (block + line) |
| **/** | Search forward (prompt on display) |
| **N** | Repeat last search |
| **W** | Find definition `: name` |
| **+** / **-** | Next / previous block |
| **G** | Go to line **n** (type digits, then **G**, e.g. `3G`) |
| **B** | Go to block **n** (type digits, then **B**, or **B** alone = current block, line 0) |

| Key | Leave editor |
|-----|----------------|
| **Esc**, **Q**, **Ctrl-E** | Back to RUN |
| **L** | Save, load block, RUN |
| **H** | Help, then RUN |

**Ctrl-S** = save (same as **S**). **Ctrl-E** = back to RUN.

### Count prefix

Type digits **0–9**, then **G** or **B**:

```text
12G     go to line 12 in current block
3B      go to block 3, line 0
B       go to line 0 of current block
```

The prefix shows as `# …` in columns 2–6 until you finish the command.

---

## Typical workflows

### Edit → save → test (the main loop)

```mermaid
sequenceDiagram
  participant You
  participant RUN
  participant EDIT
  participant Storage
  You->>RUN: FORTH-SHELL
  You->>EDIT: Ctrl-E
  You->>EDIT: I type source Esc
  You->>EDIT: S save
  You->>EDIT: L load + exit
  RUN->>Storage: LOAD block
  You->>RUN: 6 MYWORD .
  RUN-->>You: 0       36
```

1. **Ctrl-E**: open editor on last block/line (often block 1 after setup).
2. **I**: type your definition. **Esc** when done.
3. **S**: save to block storage (watch the `*` disappear after a successful save message).
4. **L**: save, run `n LOAD` on the RUN line, stay in the shell.
5. Type your test word and **Enter**.

### Fix a LOAD error

If **L** or `LOAD` fails, you see **ERR** (e.g. `-13 SQUAR ?`).

1. **H**, as the first key: see if the name is wrong or near another word.
2. **Ctrl-E**: editor opens on the failing line when the system knows where it is.
3. Fix, **S**, **L** again.

### Move around a big block

- **↓** / **↑**: lines 0–15 within the block. Past the end goes to the next block.
- **PgDn** / **PgUp**: jump blocks.
- **W** then type a word: jump to its `: name` definition.
- **/** then text: search. **N**: find next match.

### Copy and rearrange lines

1. Go to the line → **K** (kill into buffer) or **Y** (yank copy).
2. Move → **P** (paste as new line below) or **O** (open line and edit).

---

## Blocks and storage (what you need to know)

- Blocks are numbered **1 … #BLOCKS** (default RAM disk is small. See README).
- Each block = **16 lines × 64 characters** (classic Forth block screen).
- **S** / **Ctrl-S** / leaving with **L** persist changes. The `*` on the EDIT line means “this block’s buffer is dirty.”
- `1 BLOCK … UPDATE` and friends exist for low-level use. The editor handles **UPDATE** for you when you edit.

---

## HELP and ERR in plain language

**ERR** appears when interpretation fails. The left side is a **numeric code**. The rest is often the word that failed. Clear it with **Esc** or **Enter**, then keep typing on RUN.

| Code | Typical meaning (short text on line) |
|------|--------------------------------------|
| `-13` | Undefined word (`?`) |
| `-4` | Stack underflow (`stack?`) |
| `-2` | `ABORT"` message |
| `-1` | `ABORT` (`abort`) |
| `-35` | Bad block number (`block?`) |
| `-28` | Stopped with ON (`break`) |
| `-256` | `LOAD` nested too deep (`load nesting`) |

Other codes show as `error`. See `shell.fs` (`ERR-MSG`) for the full mapping.

**HELP** appears after `HELP name` on RUN, or **H** from the editor, or **H** from ERR. It fills the line with whatever was found: source from a block, “word, no source,” or `? near OTHERNAME`.

From HELP, **Ctrl-E** can open the editor on a located definition (when the system stored block/line info).

---

## Tips

| Topic | Tip |
|-------|-----|
| **Shift** | Editor commands are **upper case**. Movement uses **arrow keys**, not letter keys. |
| **HEX** | In hex, `E` still opens the editor. Type `0E` for the number. |
| **Cursor blink** | `0 BLINK-RATE !` for a steady cursor. The value is the number of `KEY?` polls per blink phase, so lower it on slow CPUs (see README). |
| **Undo** | **U** restores the block snapshot from before your last edit burst on that line. Use it before panicking. |
| **Line full** | A line cannot grow past 64 characters. Insert mode will say **line full**. |
| **Kernel abort** | A rare hard abort may drop you to the kernel `QUIT`. Type **`FORTH-SHELL`** again. Blocks and editor position are usually kept. |

---

## Quick reference card

```text
RUN                          EDIT (command mode E)
─────────────────────────    ─────────────────────────
Enter     run line           I/R      insert/overwrite
◀ ▶       move, last line    ←→↑↓     move
CL        clear line         Home/End line ends
F5        next stack item    PgUp/Dn  prev/next block
RCL       editor             S        save
H         help (on ERR)      L        save+load+RUN
                             Esc Q ^E exit
```

---

**forthsh** is meant to feel like a tiny workshop: one line of glass into your
source, arrow keys for motion, uppercase commands for actions, and the RUN line
always ready for the next experiment.