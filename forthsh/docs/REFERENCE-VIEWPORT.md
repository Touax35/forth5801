# Reference: CamelForth one-line block viewport (sample)

Historical **self-contained** viewport sketch for CamelForth. It uses a larger
`VIEW-WIDTH` constant (36) and **h/j/k/l** on a serial-style driver, not the
**26×1** `LINE26` model in forthsh. **forthsh does not load this code** —
production sources are `src/vp-*.fs`, `line26.fs`, `shell.fs`.

Design background: [RATIONALE.md](../RATIONALE.md). Shipped behavior:
[USER_GUIDE.md](../USER_GUIDE.md).

## Requirements (sample)

- CamelForth with `KEY`, `EMIT`, `TYPE`, `CR`, `BLOCK`, `UPDATE`, `SAVE-BUFFERS`
- Case-sensitive definitions (enter in upper case as needed)
- A console driver that matches the sample’s `CR` + `EMIT` refresh (forthsh uses
  `line26.fs` and the contract in [README.md](../README.md))

## Core definitions

```forth
\ ONE-LINE BLOCK VIEWPORT FOR CAMELFORTH
\ Requires: KEY EMIT TYPE CR BLOCK UPDATE SAVE-BUFFERS
\ Navigation: h/j/k/l were used here; forthsh uses arrow keys instead.

16 CONSTANT #LINES
64 CONSTANT LINE-SIZE
36 CONSTANT VIEW-WIDTH

VARIABLE VP-SCR      \ current block number
VARIABLE VP-LIN      \ current line, 0..15
VARIABLE VP-COL      \ cursor column, 0..63
VARIABLE VP-INSERT   \ true while inserting
VARIABLE VP-DIRTY    \ -1 if unsaved edits exist

CREATE VP-BUF 64 ALLOT

: VP-CLAMP ( -- )
  VP-LIN @ 0< IF 0 VP-LIN ! THEN
  VP-LIN @ #LINES 1- > IF #LINES 1- VP-LIN ! THEN
  VP-COL @ 0< IF 0 VP-COL ! THEN
  VP-COL @ LINE-SIZE 1- > IF LINE-SIZE 1- VP-COL ! THEN ;

: VP-LINE ( -- c-addr )
  VP-SCR @ BLOCK VP-LIN @ LINE-SIZE * + ;

: VP-CACHE ( -- )
  VP-LINE VP-BUF 64 CMOVE ;

: VP-SPACES ( u -- )
  BEGIN DUP 0> WHILE 1- 32 EMIT REPEAT DROP ;

: VP-MIN ( a b -- c )
  OVER OVER > IF SWAP THEN DROP ;

: VP-START ( -- u )
  VP-COL @ VIEW-WIDTH 1- - DUP 0< IF DROP 0 THEN ;

: VP-VISIBLE ( -- u )
  LINE-SIZE VP-START - VIEW-WIDTH VP-MIN ;
```

## Display

```forth
: VP-SHOW ( -- )
  VP-CACHE
  CR
  ." E"
  VP-DIRTY @ IF ." *" ELSE ."  " THEN
  VP-LIN @ . ." /" #LINES . ." C" VP-COL @ . ."  "
  VP-INSERT @ IF ." I " ELSE ."   " THEN
  VP-START VP-BUF + VP-VISIBLE TYPE
  VIEW-WIDTH VP-VISIBLE - VP-SPACES ;
```

Example lines:

```text
E  3/16 C7     : SQUARE DUP * ;
E* 3/16 C9  I  : SQUARE DUP 2 * ;
```

## Movement

```forth
: VP-UP ( -- ) -1 VP-LIN +! VP-CLAMP ;
: VP-DOWN ( -- ) 1 VP-LIN +! VP-CLAMP ;
: VP-LEFT ( -- ) -1 VP-COL +! VP-CLAMP ;
: VP-RIGHT ( -- ) 1 VP-COL +! VP-CLAMP ;

: VP-HOME ( -- ) 0 VP-COL ! ;
: VP-END ( -- ) LINE-SIZE 1- VP-COL ! ;

: VP-NEXT-BLOCK ( -- )
  1 VP-SCR +!
  VP-SCR @ 1 < IF 1 VP-SCR ! THEN
  0 VP-LIN ! 0 VP-COL ! ;

: VP-PREV-BLOCK ( -- )
  -1 VP-SCR +!
  VP-SCR @ 1 < IF 1 VP-SCR ! THEN
  0 VP-LIN ! 0 VP-COL ! ;
```

## Editing (sample)

```forth
: VP-TOGGLE-INSERT ( -- )
  VP-INSERT @ 0= VP-INSERT ! ;

: VP-INSERT-CHAR ( c -- )
  VP-INSERT @ IF
    VP-COL @ LINE-SIZE 1- < IF
      LINE-SIZE 1- VP-COL @ DO
        I 1- VP-LINE + C@ I VP-LINE + C!
      -1 +LOOP
      VP-COL @ VP-LINE + C!
      1 VP-COL +!
      -1 VP-DIRTY !
    ELSE DROP THEN
  ELSE
    VP-COL @ VP-LINE + C!
    VP-RIGHT
    -1 VP-DIRTY !
  THEN ;

: VP-DELETE-CHAR ( -- )
  VP-COL @ LINE-SIZE 1- < IF
    VP-COL @ LINE-SIZE 2 - DO
      I 1+ VP-LINE + C@ I VP-LINE + C!
    LOOP
    32 LINE-SIZE 1- VP-LINE + C!  -1 VP-DIRTY !
  THEN ;

: VP-BACKSPACE ( -- )
  VP-COL @ IF -1 VP-COL +! VP-DELETE-CHAR THEN ;

: VP-SAVE ( -- )  UPDATE SAVE-BUFFERS  0 VP-DIRTY ! ;
```

## Key dispatcher (sample — not forthsh)

```forth
: VP-DO-KEY ( c -- )
  DUP 5 = IF DROP EXIT THEN
  DUP 19 = IF DROP VP-SAVE ELSE
  DUP 13 = IF DROP VP-SAVE ELSE
  DUP 8 = IF DROP VP-BACKSPACE ELSE
  DUP 32 < IF DROP ELSE
  DUP 32 = IF DROP ELSE
  DUP 104 = IF DROP VP-LEFT ELSE
  DUP 108 = IF DROP VP-RIGHT ELSE
  DUP 107 = IF DROP VP-UP ELSE
  DUP 106 = IF DROP VP-DOWN ELSE
  DUP 105 = IF DROP VP-TOGGLE-INSERT ELSE
  DUP 120 = IF DROP VP-DELETE-CHAR ELSE
  DUP 43 = IF DROP VP-NEXT-BLOCK ELSE
  DUP 45 = IF DROP VP-PREV-BLOCK ELSE
    VP-INSERT-CHAR
  THEN THEN THEN THEN THEN THEN THEN THEN THEN THEN THEN THEN THEN THEN ;

: VP-KEYS ( -- )
  BEGIN VP-SHOW KEY VP-DO-KEY AGAIN ;

: VP-EDIT ( blk -- )
  VP-SCR !  0 VP-LIN !  0 VP-COL !
  0 VP-INSERT !  0 VP-DIRTY !  VP-KEYS ;
```

## Mapping sample → forthsh

| Sample | forthsh |
|--------|---------|
| `VIEW-WIDTH` 36 (sample) | `VIEW-WIDTH` 18 (`DISPLAY-WIDTH` 26) |
| `VP-START` | `VP-HS` in `vp-core.fs` |
| `VP-DO-KEY` numeric / h j k l | `vp-keys.fs` + `VP-GLOBAL` arrow bytes |
| `CR` + scattered `EMIT` | `LN-BUF` + `LINE26` |
| Always in editor loop | Modal `FORTH-SHELL` + `VP-LOOP` |

## Portability notes

1. No block support: use a RAM 1 KiB buffer and custom save (as in `blocks.fs`).
2. `CMOVE`, `KEY?`, etc. may be extensions — check `WORDS` on your build.
3. Re-cache the current line before printing (`VP-CACHE`) because block-buffer
   addresses may be invalidated by `TYPE` / `EMIT`.
4. On forthsh’s target, replace `CR` and scattered `EMIT` with `LINE26` and
   `camel80d` `EMIT` (see README).

## Example session (conceptual)

```forth
1 VP-EDIT
```

Edit `: SQUARE DUP * ;`, insert `2 *`, save, return to interpret, then:

```forth
5 SQUARE .
```

For the same flow with forthsh keys, see
[USER_GUIDE.md](../USER_GUIDE.md#edit--save--test-the-main-loop).