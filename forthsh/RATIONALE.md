# forthsh: design rationale

Why this project exists, what problem it solves, and how early ideas map to
the code in `src/`. For using the product, see [USER_GUIDE.md](USER_GUIDE.md).
For constants and modules, see [PLAN.md](PLAN.md).

## Problem

Develop Forth on **one display row** and a normal keyboard: browse **16×64**
block source, edit, save, **LOAD**, and test on a **RUN** line: without a
serial terminal or full-screen editor.

## Core idea

One physical line is a **viewport** into a virtual block screen (16 lines × 64
characters per 1024-byte block). The interpreter never disappears: RUN, EDIT,
HELP, and ERR are **modes** on the same loop, driven by Forth words (`E`,
`FORTH-SHELL`, `LOAD`, …).

```mermaid
flowchart TB
  subgraph modes [Display modes on one row]
    RUN[RUN interpret]
    EDIT[EDIT viewport]
    HELP[HELP lookup]
    ERR[ERR diagnostic]
  end
  RUN <-->|Ctrl-E E L Q| EDIT
  RUN --> ERR
  ERR --> HELP
  HELP --> RUN
  EDIT --> RUN
```

The user is not “inside another program”: editing, loading, testing, and help
stay in the Forth dictionary.

## Modal layout (26×1)

All modes share one **26-character** row: a **fixed prefix** (6–8 columns) and
a sliding **content** field (see [USER_GUIDE.md](USER_GUIDE.md)).

| Mode | Shipped pattern |
|------|-----------------|
| RUN | Depth digit + 6-char stack field + output, `>` or `]`. The typed line has the whole display |
| EDIT | `E*01:03 : SQUARE …` (8-char prefix + 18-char window) |
| HELP | `?` + name field + help text |
| ERR | Code + offending word + short message |

Values in the prefix do not reflow when the tail changes.

## Line-first editing

Editing is **line-oriented**, matching classic block screens, not a
character-only TUI. Commands do one small thing. **S** persists only when
asked. **\*** shows unsaved block data.

| Principle | In forthsh |
|-----------|------------|
| One reversible step where possible | **U** toggles block snapshot undo |
| Explicit save | **S** / Ctrl-S. Dirty `*` in prefix |
| Leave and return | **Q**, Esc, Ctrl-E. **E** on RUN restores position |
| Tight edit–load–test | **L** = save + `LOAD` block + RUN |

### Example loop (shipped wording)

1. Ctrl-E → **I** → type `: SQUARE DUP * ;` → Esc  
2. **S** → **L**  
3. On RUN: `6 SQUARE .` → see `36`  
4. **E** or Ctrl-E → back to the same block/line  

## Navigation and blocks

State: block number, line 0..15, column 0..63 (variables in `vp-core.fs`).

| Intent | Design | forthsh |
|--------|--------|---------|
| Line up/down | Arrows. Wrap at block boundaries | `VP-UP` / `VP-DOWN` in `vp-nav.fs` |
| Column motion | Arrows | `VP-GLOBAL` + arrow key bytes |
| Block ± | PgUp/PgDn or +/- | Same |
| Go to line | Digits then **G** | `VP-COUNT` + **G** |
| Go to block | Digits then **B** | `VP-COUNT` + **B** |
| Horizontal scroll | When cursor leaves window | `VP-HS`, 18-char `VIEW-WIDTH` |

**Command mode** uses **upper-case** letters and **arrow keys** only (see
`vp-keys.fs`). Lower-case command aliases from early sketches were dropped.

## Interpreter integration

- RUN reads a line with `ACCEPT`, the line editor of the PC-1500 ROM, and
  runs `SH-EVAL` / `SH-INTERPRET` (`shell.fs`).
- Output goes to the display, and each line waits for ENTER, as `PRINT` in
  BASIC. The last line is copied to the RUN line, after the stack.
- Errors **throw** to the shell instead of kernel `ABORT` where possible
  (`catch.fs`).

Classic workflow preserved: define → test → inspect stack (Tab) → re-edit
→ test again.

## Stack and error display

Space is scarce, so the stack is **selective**, not a full `.S` dump on one row:

| Element | forthsh |
|---------|---------|
| Depth | Column 0 (`+` if ≥ 10) |
| One item | 6-char field. Tab cycles index (up to 9 items) |
| Error | ERR prefix: numeric code + word + short text |
| Help from error | **H** on ERR line, as the first key |

See [USER_GUIDE.md](USER_GUIDE.md#help-and-err-in-plain-language) for
user-facing behavior. Numeric codes are defined in `shell.fs` (`E-UNDEFINED`,
`E-UNDERFLOW`, `E-BLOCK`, …).

## Search and extra commands (wishlist vs built)

Early notes proposed a larger command set. Current sources:

| Proposed | forthsh status |
|----------|----------------|
| `/` forward search | Yes: all blocks, forward (`vp-nav.fs`) |
| `?` backward search | **Not implemented** |
| `n` / `N` next/prev match | **N** = next match only |
| `W word` find `: name` | Yes |
| `L` list whole block on one line | **No**: **L** = save + LOAD + RUN |
| `M` / `'` mark and return | Yes |
| `LIST` | **No** dedicated UI word |
| Yank / kill / put / open line | Yes (`vp-edit.fs`) |

`LOAD` / `THRU` on RUN remain the primary “see it run” anchors.

## Minimal viable set (achieved)

The first useful loop required: RUN / EDIT / HELP / ERR, arrows, **I A R D X**,
**U S Q**, search/find, **+ -**, Enter. forthsh adds yank/put, block undo,
numeric **G**/**B**, **L** load shortcut, and PC tests via `camelsim.py`.

## Recommended defaults (updated for this repo)

| Topic | Choice in forthsh |
|-------|-------------------|
| Display | **26×1** characters (`DISPLAY-WIDTH` in `constants.fs`) |
| Content window | **18** characters into 64-char line |
| Keys | **Arrow** keys required from `camel80d` |
| Persistence | Explicit **S**. `*` dirty flag |
| Undo | One block-level snapshot + redo via **U** |

## Reference implementation vs `src/`

[docs/REFERENCE-VIEWPORT.md](docs/REFERENCE-VIEWPORT.md) holds a **standalone
CamelForth sample** (wider `VIEW-WIDTH`, `h/j/k/l`, serial `CR`). It is for
comparison and porting: **not** loaded on the target. The product is
`src/vp-*.fs`, `line26.fs`, and `shell.fs`.

### Portability (from the sample notes)

- No `BLOCK` in the image → RAM 1 KiB buffer + custom save (see `blocks.fs`).
- Dialect words (`CMOVE`, `KEY?`, …): verify on your CamelForth build.
- **VP-CACHE** pattern: copy the current line before `TYPE`/`EMIT` so buffer
  addresses stay valid: kept in `vp-core.fs`.

## Document map

| File | Contents |
|------|----------|
| [USER_GUIDE.md](USER_GUIDE.md) | Operator manual |
| [README.md](README.md) | Load, bundle, driver contract, limitations |
| [PLAN.md](PLAN.md) | Architecture and implementation status |
| [docs/REFERENCE-VIEWPORT.md](docs/REFERENCE-VIEWPORT.md) | Historical CamelForth sample |
| [note.txt](note.txt) | Pointer only (content moved) |