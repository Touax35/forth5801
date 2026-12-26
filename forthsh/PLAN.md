# forthsh: development plan

One-line (**26×1** display characters) Forth development UI: modal block
viewport on **CamelForth/Z80 v1.2 (cam80-12)**, **standard keyboard**,
design from [RATIONALE.md](RATIONALE.md). **User-facing manual:**
[USER_GUIDE.md](USER_GUIDE.md). **Build and driver contract:** [README.md](README.md).

## Summary

| Topic | Decision |
|-------|----------|
| Display | 26 columns × 1 line |
| Input | Standard keyboard via **`KEY`** / **`KEY?`**. Editor motion on **arrow keys** |
| Editor commands | **Upper-case** letters in command mode (`E`). See `src/vp-keys.fs` |
| Output | **`EMIT`**, **`TYPE`**, **`SPACES`** through `line26.fs`: no parallel I/O layer |
| Source model | 16 lines × 64 chars per 1024-byte block |
| Block API | **`BLOCK`**, **`UPDATE`**, **`SAVE-BUFFERS`** in **`src/blocks.fs`** |
| Shell | **`FORTH-SHELL`** in **`src/shell.fs`**. Errors via **`catch.fs`** + **`capture.fs`** |

## Goal

A compact edit–save–test loop: browse block source on the **26×1** display row,
edit with cursor keys, save to block storage, return to RUN and interpret
immediately: without a serial terminal UI.

```mermaid
flowchart LR
  subgraph display [PhysicalLine_26cols]
    prefix[StatusPrefix_6to8cols]
    viewport[SlidingWindow_rest]
  end
  block[Block_16x64] --> viewport
  kbd[StandardKeyboard] --> modes[RUN_EDIT_HELP_ERR]
  modes --> prefix
```

## Display layout (26 columns)

Fixed prefix + sliding window into the current 64-character source line.

| Mode | Prefix width | Content cols | Example |
|------|--------------|--------------|---------|
| EDIT | 8 | 18 | `E*01:03 ` + `: SQUARE DUP * ;` |
| RUN | 8 | 18 | `3     7 25` (before typing. The typed line has all 26) |
| HELP | 6 | 20 | `?SQUAR` + help text |
| ERR | 5 | 21 | `-13 SQUAR ?` |

**Constants** (`src/constants.fs`)

- `DISPLAY-WIDTH` = 26
- `PREFIX-WIDTH` = 8 (EDIT)
- `VIEW-WIDTH` = 18
- `LINE-SIZE` = 64, `#LINES` = 16

Horizontal scroll: when `VP-COL` moves past the 18-char window, adjust
`VP-HS` only (prefix stays fixed): `src/vp-core.fs` / `VP-CLAMP`.

## Repository layout

```text
forthsh/
  README.md
  USER_GUIDE.md
  PLAN.md                 # this file
  RATIONALE.md            # design goals and decisions
  docs/                   # REFERENCE-VIEWPORT
  note.txt                # redirect stub only
  src/
    constants.fs
    catch.fs
    blocks.fs
    line26.fs
    vp-core.fs
    vp-show.fs
    vp-edit.fs
    vp-nav.fs
    vp-keys.fs
    shell.fs
    capture.fs
  tools/
    bundle.ps1 / bundle.sh  # single-file image
    camelsim.py
  tests/
    test_forthsh.py
```

**Load order** (each file depends on earlier ones):

```text
constants catch blocks line26 vp-core vp-show vp-edit vp-nav vp-keys shell capture
```

Bundled by `tools/bundle.ps1` or `tools/bundle.sh` into `forthsh.fs`.

## CamelForth I/O contract (cam80-12)

| Layer | Role |
|-------|------|
| `camel80.azm` | `EMIT`, `KEY`, `KEY?`, `CMOVE`, `FILL`, `PC!`, `PC@`, … |
| `camel80h.azm` | `TYPE`, `CR`, `SPACE`, `SPACES`, `ACCEPT`, `INTERPRET`, `QUIT` |
| `camel80d.azm` | Hardware **`EMIT`** / **`KEY`** / **`KEY?`** (board-specific bytes for arrows) |
| `forthsh/src/` | Viewport + shell. No duplicate `KEY` or display driver |

### Words forthsh uses (do not reimplement in src)

- **Out:** `EMIT`, `TYPE`, `SPACE`, `SPACES`, `."`, `.`, stack print words (shadowed in `capture.fs` when in shell)
- **In:** `KEY`, `KEY?`. EDIT uses a **silent** line build (no per-key `EMIT` for typing). RUN uses `ACCEPT`, with `EXITKEYS`, `ENDKEY` and `RESULT`
- **Mem:** `C@`, `C!`, `CMOVE`, `FILL`, `VARIABLE`, `CREATE` … `ALLOT`
- **Run:** `INTERPRET`, `STATE`, `DEPTH`: shell uses `SH-EVAL` / `SH-INTERPRET`

### `LINE26`: paint exactly 26 characters

Implemented in `src/line26.fs`: row home (`0Dh` via `EMIT`), then `TYPE` +
pad to 26 columns. `LN-BUF` composes the line. `LN-KEY` blinks the cursor
using `KEY?` and `BLINK-RATE`.

### Shell entry

**`FORTH-SHELL`** replaces CP/M **`QUIT`** for product use. After init,
start the UI with `FORTH-SHELL` (see README).

## `blocks.fs`

```forth
VP-SCR @ BLOCK VP-LIN @ LINE-SIZE * +
```

| Word | Stack | Behaviour |
|------|-------|-----------|
| `BLOCK` | `u -- a-addr` | Load block `u` into 1024-byte buffer. Current block |
| `UPDATE` | `--` | Mark buffer dirty |
| `SAVE-BUFFERS` | `--` | Write dirty buffer. Clear dirty |

Default: RAM disk (`RAM-BLOCKS`). Production: `BLK-READ` / `BLK-WRITE` hooks
(see README).

## Keyboard

### Extended key bytes (`src/constants.fs`)

Driver **`KEY`** must return ASCII for printable keys and these codes for
navigation (see README table): 128–137 for arrows, Home, End, PgUp/PgDn,
Del, Ins. Plus Enter 13, Esc 27, Tab 9, Backspace 8 / rubout 127, Ctrl-E 5,
Ctrl-S 19.

### RUN (`src/shell.fs` → `RUN-READ`, `RUN-KEY`)

`ACCEPT` edits the line. Enter interprets it. Tab (F5) cycles the stack
display and Ctrl-E (RCL) opens the editor: they end `ACCEPT` through
`EXITKEYS`. H on the ERR line, as the first key, gives help.

### EDIT (`src/vp-keys.fs` → `VP-GLOBAL` + `VP-NAV-CMD`)

| Input | Action |
|-------|--------|
| Arrow keys, Home, End, PgUp, PgDn | Line/column/block motion (always) |
| Del, Ins, Ctrl-S, Ctrl-E | Delete, toggle insert/overwrite, save, exit to RUN |
| Upper-case letters | Commands when mode `E` (I/R edit, S save, L save+load, …) |
| Digits 0–9 | Numeric prefix then **G** or **B**. Lone **0** → Home |
| Printable + Esc | Text entry in modes **I** / **O** |

Lower-case letters are **not** command aliases in command mode (unlike the
sample in [docs/REFERENCE-VIEWPORT.md](docs/REFERENCE-VIEWPORT.md)). Movement
is **not** bound to h/j/k/l.

## Implementation status

| Phase | Scope | Status |
|-------|--------|--------|
| 0 | `blocks.fs`, `LINE26` on hardware `EMIT` | Done in tree. Hardware verify per board |
| 1 | Viewport, `VP-DO-KEY`, `FORTH-SHELL`, edit/save | Done (`vp-*`, `shell.fs`) |
| 2 | RUN prefix, HELP, ERR, Ctrl-E from errors | Done (`shell.fs`) |
| 3 | Blinking cursor, capture output, `catch.fs` | Done (`line26.fs`, `capture.fs`) |
| 4 | Line editor commands, search, undo, yank | Done (`vp-edit.fs`, `vp-nav.fs`) |

**Smoke test** (simulator or target):

1. `FORTH-SHELL`
2. Ctrl-E → **I** → type `: SQUARE DUP * ;` → Esc
3. **S** → **L**
4. `6 SQUARE .` Enter → `36` on stack / display

PC regression: `python -m unittest discover tests`.

## `VP-SHOW` shape

`src/vp-show.fs`: `VP-PREFIX` (mode, dirty, block:line or `#count`) + 18-char
slice from `VP-BUF` at `VP-HS` → `LINE26` via `LN-SHOW`.

- Dirty marker: `*` in column 1
- Block-level undo: `VP-UNDO` + `VP-UNDO!` in `vp-edit.fs`

## Risks

| Risk | Mitigation |
|------|------------|
| 26 cols tight for RUN | Depth + one stack item + output, until the first key. Then the typed line has the whole display |
| Long source lines | Horizontal scroll via `VP-HS` |
| No BLOCK in cam80 | `blocks.fs` + `BLK-READ`/`BLK-WRITE` |
| Kernel `ABORT` vs shell | `catch.fs`. Re-enter with `FORTH-SHELL` (README limitations) |
| Driver wraps past column 25 | `EMIT` must not advance past the 26th character |

## Success criteria (met by current sources)

- Exactly **26** visible characters per refresh. Stable prefix
- **16×64** block browse/edit/save. Interpreter on RUN after **L** / Esc / **Q**
- UI via **`KEY`** and `line26.fs`. **`blocks.fs`** supplies block words
- Documented for humans in **USER_GUIDE.md**

## Assumptions

| Item | Status |
|------|--------|
| `EMIT`, `KEY`, `KEY?` | In cam80 image: board driver supplies arrow bytes |
| `BLOCK`, `UPDATE`, `SAVE-BUFFERS` | Provided by forthsh `blocks.fs` |
| Mass storage | RAM disk by default. `BLK-READ`/`BLK-WRITE` for production |

---

Reference: [CamelForth Z80 v1.2](https://www.camelforth.com/download.php?view.6=)