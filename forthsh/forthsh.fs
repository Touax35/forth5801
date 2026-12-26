( forthsh constants -- load first: CamelForth/Z80 v1.2 has no \ )
: \ ( -- )  SOURCE NIP >IN ! ; IMMEDIATE

DECIMAL

\ Display geometry: one physical line of 26 characters
26 CONSTANT DISPLAY-WIDTH
 8 CONSTANT PREFIX-WIDTH        \ EDIT: "E*01:03 "
DISPLAY-WIDTH PREFIX-WIDTH - CONSTANT VIEW-WIDTH
 7 CONSTANT RUN-PREFIX          \ RUN:  depth digit + 6-char stack item
RUN-PREFIX 1+ CONSTANT RUN-OUT \ RUN:  column of the output, after a space
 5 CONSTANT ERR-PREFIX          \ ERR:  "-13 "  + space
 6 CONSTANT HELP-PREFIX         \ HELP: "?" + 5-char name

\ Block model: 16 lines of 64 characters
64 CONSTANT LINE-SIZE
16 CONSTANT #LINES
LINE-SIZE #LINES * CONSTANT BLOCK-SIZE

\ Key bytes delivered by KEY
  8 CONSTANT K-BS
  9 CONSTANT K-TAB
 13 CONSTANT K-ENTER
 27 CONSTANT K-ESC
  5 CONSTANT K-CTRL-E
 19 CONSTANT K-CTRL-S
127 CONSTANT K-RUBOUT

\ Extended keys: camel80d's KEY must translate keyboard scan codes
\ for these keys into the bytes below
128 CONSTANT K-UP
129 CONSTANT K-DOWN
130 CONSTANT K-LEFT
131 CONSTANT K-RIGHT
132 CONSTANT K-HOME
133 CONSTANT K-END
134 CONSTANT K-PGUP
135 CONSTANT K-PGDN
136 CONSTANT K-DEL
137 CONSTANT K-INS

\ Cursor: drawn by blinking one cell, EMIT has no cursor control
95 CONSTANT CURSOR-CHAR         \ _
VARIABLE BLINK-RATE  1500 BLINK-RATE !   \ KEY? polls per phase, 0 = steady
\ CATCH / THROW -- ANS reference implementation on SP@ SP! RP@ RP!
\ Errors raised with THROW reach the shell's ERR line; kernel ABORT
\ still goes straight to the kernel QUIT.

VARIABLE HANDLER   0 HANDLER !

: CATCH ( i*x xt -- j*x 0 | i*x n )
  SP@ >R  HANDLER @ >R  RP@ HANDLER !
  EXECUTE
  R> HANDLER !  R> DROP  0 ;

: THROW ( k*x n -- k*x | i*x n )
  ?DUP IF
    HANDLER @ 0= IF ABORT THEN
    HANDLER @ RP!  R> HANDLER !
    R> SWAP >R  SP! DROP  R>
  THEN ;
\ BLOCK UPDATE SAVE-BUFFERS on one 1 KiB buffer (absent from cam80-12).
\ Storage is reached through two vectors, both ( a-addr u -- ):
\   'BLK-READ   fill the 1 KiB buffer at a-addr from block u
\   'BLK-WRITE  write the 1 KiB buffer at a-addr to block u
\ The default backend is a RAM disk; install a real one with e.g.
\   ' EE-READ 'BLK-READ !  ' EE-WRITE 'BLK-WRITE !  64 #BLOCKS !

-35 CONSTANT E-BLOCK            \ ANS: invalid block number

VARIABLE #BLOCKS
VARIABLE 'BLK-READ
VARIABLE 'BLK-WRITE

CREATE BLK-BUF  BLOCK-SIZE ALLOT
VARIABLE BLK-CUR    0 BLK-CUR !         \ block held in BLK-BUF, 0 = none
VARIABLE BLK-DIRTY  0 BLK-DIRTY !

\ RAM disk: blocks 1..RAM-BLOCKS, lost at power-off
4 CONSTANT RAM-BLOCKS
CREATE RAMDISK  RAM-BLOCKS BLOCK-SIZE * ALLOT
RAMDISK RAM-BLOCKS BLOCK-SIZE * BL FILL

: RAM-BLOCK ( u -- a-addr )  1- BLOCK-SIZE * RAMDISK + ;
: RAM-READ ( a-addr u -- )  RAM-BLOCK SWAP BLOCK-SIZE CMOVE ;
: RAM-WRITE ( a-addr u -- )  RAM-BLOCK BLOCK-SIZE CMOVE ;

' RAM-READ 'BLK-READ !
' RAM-WRITE 'BLK-WRITE !
RAM-BLOCKS #BLOCKS !

: BLK-CHECK ( u -- u )
  DUP 1 #BLOCKS @ 1+ WITHIN 0= IF E-BLOCK THROW THEN ;

: SAVE-BUFFERS ( -- )
  BLK-DIRTY @ IF
    BLK-BUF BLK-CUR @ 'BLK-WRITE @ EXECUTE  0 BLK-DIRTY !
  THEN ;

: BLOCK ( u -- a-addr )
  BLK-CHECK
  DUP BLK-CUR @ <> IF
    SAVE-BUFFERS
    BLK-BUF OVER 'BLK-READ @ EXECUTE
    DUP BLK-CUR !
  THEN
  DROP BLK-BUF ;

: BUFFER ( u -- a-addr )  BLOCK ;
: UPDATE ( -- )  BLK-CUR @ IF -1 BLK-DIRTY ! THEN ;
: EMPTY-BUFFERS ( -- )  0 BLK-CUR !  0 BLK-DIRTY ! ;
: FLUSH ( -- )  SAVE-BUFFERS EMPTY-BUFFERS ;
\ One-line display: compose 26 characters in LN-BUF, paint with LINE26.
\ Output goes only through the kernel EMIT and TYPE.

\ A full line of 26 characters from column 0 never waits for ENTER.
: LINE-HOME ( -- )  0 0 AT-XY ;

: LINE26 ( c-addr u -- )
  LINE-HOME
  DISPLAY-WIDTH MIN 0 MAX  DUP >R TYPE
  DISPLAY-WIDTH R> - SPACES ;

\ Line composition
CREATE LN-BUF  DISPLAY-WIDTH ALLOT
VARIABLE LN-POS   0 LN-POS !    \ next column to write
VARIABLE LN-CUR  -1 LN-CUR !    \ column of the blinking cursor, -1 = none

: LN-CLEAR ( -- )  LN-BUF DISPLAY-WIDTH BL FILL  0 LN-POS !  -1 LN-CUR ! ;
: LN-AT ( n -- )  LN-POS ! ;
: LN-C ( c -- )
  LN-POS @ DUP DISPLAY-WIDTH < IF LN-BUF + C! ELSE 2DROP THEN
  1 LN-POS +! ;
: LN-TYPE ( c-addr u -- )
  BEGIN DUP WHILE OVER C@ LN-C 1 /STRING REPEAT 2DROP ;
: LN-SPACES ( n -- )  BEGIN DUP 0 > WHILE BL LN-C 1- REPEAT DROP ;
: LN-TAIL ( c-addr u n -- )     \ last n characters
  OVER SWAP - 0 MAX /STRING LN-TYPE ;
: LN-FIELD ( c-addr u n -- )    \ exactly n characters, truncated or padded
  >R R@ MIN DUP R> SWAP - >R LN-TYPE R> LN-SPACES ;
: LN-RJUST ( c-addr u n -- )    \ right-justified in n, #### if too long
  2DUP SWAP U< IF
    NIP NIP BEGIN DUP WHILE [CHAR] # LN-C 1- REPEAT DROP EXIT
  THEN
  OVER - LN-SPACES LN-TYPE ;
: LN-SHOW ( -- )  LN-BUF DISPLAY-WIDTH LINE26 ;

\ Numbers
: N>S ( n -- c-addr u )  DUP ABS 0 <# #S ROT SIGN #> ;
: LN-2D ( u -- )  BASE @ >R DECIMAL 0 <# # # #> LN-TYPE R> BASE ! ;
: LN-DEC ( u width -- )  BASE @ >R DECIMAL >R 0 <# #S #> R> LN-RJUST R> BASE ! ;
: LN-SDEC ( n width -- )  BASE @ >R DECIMAL >R N>S R> LN-RJUST R> BASE ! ;

\ KEY with a blinking cursor cell at LN-CUR
VARIABLE LN-SAVED

: LN-WAIT ( -- f )
  BLINK-RATE @ 0 DO KEY? IF UNLOOP -1 EXIT THEN LOOP 0 ;
: LN-CELL ( -- c-addr )  LN-BUF LN-CUR @ + ;
: LN-PHASE ( c -- f )  LN-CELL C! LN-SHOW LN-WAIT ;
: LN-CUR? ( -- f )  LN-CUR @ 0 DISPLAY-WIDTH WITHIN ;

: LN-KEY ( -- c )
  LN-CUR? 0= IF LN-SHOW KEY EXIT THEN
  LN-CELL C@ LN-SAVED !
  BLINK-RATE @ 0= IF
    CURSOR-CHAR LN-CELL C! LN-SHOW
  ELSE
    BEGIN
      CURSOR-CHAR LN-PHASE
      DUP 0= IF DROP LN-SAVED @ LN-PHASE THEN
    UNTIL
  THEN
  LN-SAVED @ LN-CELL C!  KEY ;

\ Text entry field: buffer, capacity, and the variable holding its length
VARIABLE FLD-ADDR
VARIABLE FLD-MAX
VARIABLE FLD-LENA

: FLD-USE ( c-addr max len-var -- )  FLD-LENA ! FLD-MAX ! FLD-ADDR ! ;
: FLD-LEN ( -- n )  FLD-LENA @ @ ;
: FLD-STR ( -- c-addr u )  FLD-ADDR @ FLD-LEN ;

: FLD-KEY ( c -- c 0 | -1 )     \ -1 when c was consumed as text editing
  DUP K-BS = OVER K-RUBOUT = OR IF
    DROP FLD-LEN IF -1 FLD-LENA @ +! THEN -1 EXIT
  THEN
  DUP BL K-RUBOUT WITHIN IF
    FLD-LEN FLD-MAX @ < IF FLD-STR + C! 1 FLD-LENA @ +! ELSE DROP THEN
    -1 EXIT
  THEN
  0 ;

\ Shows the byte each key delivers; Esc ends. Use it to check camel80d.
: KEY-TEST ( -- )
  LN-CLEAR S" press keys, Esc ends" LN-TYPE
  BEGIN
    LN-SHOW KEY
    LN-CLEAR S" key " LN-TYPE DUP 4 LN-DEC
    DUP BL K-RUBOUT WITHIN IF S"  '" LN-TYPE DUP LN-C [CHAR] ' LN-C THEN
    K-ESC =
  UNTIL ;
\ Block viewport state: one 64-character source line seen through an
\ 18-character window

VARIABLE VP-SCR    1 VP-SCR !   \ current block
VARIABLE VP-LIN    0 VP-LIN !   \ current line 0..15
VARIABLE VP-COL    0 VP-COL !   \ cursor column 0..63
VARIABLE VP-HS     0 VP-HS !    \ first visible column
VARIABLE VP-TYPING 0 VP-TYPING ! \ 0 = command keys, else text entry
VARIABLE VP-INSERT  -1 VP-INSERT !
VARIABLE VP-COUNT  0 VP-COUNT ! \ numeric prefix for G and B
VARIABLE VP-QUIT   0 VP-QUIT !
VARIABLE VP-WANT   0 VP-WANT !  \ on exit: 1 = load block, 2 = help

CREATE VP-BUF  LINE-SIZE ALLOT
CREATE VP-MSG  2 CELLS ALLOT    0 0 VP-MSG 2!
CREATE HELP-NAME  32 ALLOT      0 HELP-NAME C!

: CLAMP ( n lo hi -- n' )  ROT MIN MAX ;

: -TRAILING ( c-addr u -- c-addr u' )
  BEGIN DUP IF 2DUP + 1- C@ BL = ELSE 0 THEN WHILE 1- REPEAT ;

: VP-LINE ( -- c-addr )  VP-SCR @ BLOCK VP-LIN @ LINE-SIZE * + ;
: VP-CACHE ( -- )  VP-LINE VP-BUF LINE-SIZE CMOVE ;
: VP-DIRTY? ( -- f )  BLK-CUR @ VP-SCR @ = BLK-DIRTY @ AND ;
: VP-EOL ( -- n )  VP-LINE LINE-SIZE -TRAILING NIP ;
: VP-SAY ( c-addr u -- )  VP-MSG 2! ;

: LINE-ADDR ( lin -- c-addr )  LINE-SIZE * VP-SCR @ BLOCK + ;
: LINE-BLANK? ( lin -- f )  LINE-ADDR LINE-SIZE -TRAILING NIP 0= ;

: VP-CLAMP ( -- )
  VP-SCR @ 1 #BLOCKS @ CLAMP VP-SCR !
  VP-LIN @ 0 #LINES 1- CLAMP VP-LIN !
  VP-COL @ 0 LINE-SIZE 1- CLAMP VP-COL !
  VP-COL @ VP-HS @ < IF VP-COL @ VP-HS ! THEN
  VP-COL @ VP-HS @ VIEW-WIDTH + < 0= IF VP-COL @ VIEW-WIDTH - 1+ VP-HS ! THEN ;

\ One-level undo: snapshot of the whole block before the first change
\ on a line, or before every line insert/delete
CREATE VP-UNDO  BLOCK-SIZE ALLOT
VARIABLE VP-UNDO-SCR   0 VP-UNDO-SCR !
VARIABLE VP-UNDO-KEY  -1 VP-UNDO-KEY !

: VP-SNAP ( -- )
  VP-SCR @ BLOCK VP-UNDO BLOCK-SIZE CMOVE  VP-SCR @ VP-UNDO-SCR ! ;
: VP-POS-KEY ( -- n )  VP-SCR @ #LINES * VP-LIN @ + ;
: VP-BEGIN-EDIT ( -- )
  VP-POS-KEY VP-UNDO-KEY @ <> IF VP-SNAP VP-POS-KEY VP-UNDO-KEY ! THEN ;
: VP-BEGIN-BLOCK-EDIT ( -- )  VP-SNAP -1 VP-UNDO-KEY ! ;
\ EDIT line:  E*01:03 : SQUARE DUP * ;
\   col 0     E = commands, I = inserting, O = overwriting
\   col 1     * = block has unsaved changes
\   col 2-6   block:line, or #nnnn while a count is typed
\   col 8-25  18-character window into the 64-character line

: VP-MODE-CHAR ( -- c )
  VP-TYPING @ IF
    VP-INSERT @ IF [CHAR] I ELSE [CHAR] O THEN
  ELSE [CHAR] E THEN ;

: VP-PREFIX ( -- )
  VP-MODE-CHAR LN-C
  VP-DIRTY? IF [CHAR] * ELSE BL THEN LN-C
  VP-COUNT @ IF
    [CHAR] # LN-C  VP-COUNT @ 4 LN-DEC
  ELSE
    VP-SCR @ LN-2D  [CHAR] : LN-C  VP-LIN @ LN-2D
  THEN
  PREFIX-WIDTH LN-AT ;

: VP-SHOW ( -- )
  VP-CLAMP VP-CACHE
  LN-CLEAR VP-PREFIX
  VP-MSG 2@ ?DUP IF VIEW-WIDTH LN-FIELD 0 0 VP-MSG 2! EXIT THEN DROP
  VP-BUF VP-HS @ + VIEW-WIDTH LN-TYPE
  PREFIX-WIDTH VP-COL @ VP-HS @ - + LN-CUR ! ;
\ Editing the current line and block. Every change calls UPDATE;
\ SAVE-BUFFERS writes it out.

: VP-AT ( -- c-addr )  VP-LINE VP-COL @ + ;
: VP-REST ( -- u )  LINE-SIZE VP-COL @ - ;

: VP-PUT ( c -- )                \ insert or overwrite, then advance
  VP-BEGIN-EDIT
  VP-INSERT @ IF
    VP-LINE LINE-SIZE + 1- C@ BL <> IF DROP S" line full" VP-SAY EXIT THEN
    VP-AT DUP 1+ VP-REST 1- CMOVE>
  THEN
  VP-AT C! UPDATE
  VP-COL @ 1+ LINE-SIZE 1- MIN VP-COL ! ;

: VP-DELETE ( -- )               \ delete under cursor, pull rest left
  VP-BEGIN-EDIT
  VP-AT DUP 1+ SWAP VP-REST 1- CMOVE
  BL VP-LINE LINE-SIZE + 1- C!  UPDATE ;

: VP-BACKSPACE ( -- )
  VP-COL @ IF
    -1 VP-COL +!
    VP-INSERT @ IF VP-DELETE ELSE VP-BEGIN-EDIT BL VP-AT C! UPDATE THEN
  THEN ;

: VP-KILL-EOL ( -- )  VP-BEGIN-EDIT VP-AT VP-REST BL FILL UPDATE ;

CREATE VP-YANK  LINE-SIZE ALLOT   VP-YANK LINE-SIZE BL FILL

: VP-YANK-LINE ( -- )  VP-LINE VP-YANK LINE-SIZE CMOVE  S" yanked" VP-SAY ;

: VP-OPEN-BELOW ( -- f )         \ blank line after the current one
  VP-LIN @ #LINES 1- = IF S" last line" VP-SAY 0 EXIT THEN
  #LINES 1- LINE-BLANK? 0= IF S" block full" VP-SAY 0 EXIT THEN
  VP-BEGIN-BLOCK-EDIT
  VP-LIN @ 1+ LINE-ADDR  DUP LINE-SIZE +
  #LINES 2 - VP-LIN @ - LINE-SIZE *  CMOVE>
  VP-LIN @ 1+ LINE-ADDR LINE-SIZE BL FILL  UPDATE
  1 VP-LIN +!  0 VP-COL !  -1 ;

: VP-KILL-LINE ( -- )            \ delete line into the yank buffer
  VP-BEGIN-BLOCK-EDIT
  VP-LINE VP-YANK LINE-SIZE CMOVE
  VP-LIN @ 1+ LINE-ADDR  VP-LIN @ LINE-ADDR
  #LINES 1- VP-LIN @ - LINE-SIZE *  CMOVE
  #LINES 1- LINE-ADDR LINE-SIZE BL FILL  UPDATE
  0 VP-COL ! ;

: VP-PUT-LINE ( -- )
  VP-OPEN-BELOW IF VP-YANK VP-LINE LINE-SIZE CMOVE UPDATE THEN ;

: CSWAP ( c-addr1 c-addr2 -- )  2DUP C@ SWAP C@ ROT C! SWAP C! ;

: VP-UNDO! ( -- )                \ swap block and snapshot: U again redoes
  VP-UNDO-SCR @ VP-SCR @ <> IF S" no undo" VP-SAY EXIT THEN
  VP-SCR @ BLOCK
  BLOCK-SIZE 0 DO DUP I + VP-UNDO I + CSWAP LOOP DROP
  UPDATE  -1 VP-UNDO-KEY !  S" undone" VP-SAY ;

: VP-SAVE ( -- )  SAVE-BUFFERS S" saved" VP-SAY ;
\ Moving through lines and blocks, marks, and text search

: VP-LEFT ( -- )   -1 VP-COL +! VP-CLAMP ;
: VP-RIGHT ( -- )   1 VP-COL +! VP-CLAMP ;
: VP-HOME ( -- )  0 VP-COL ! ;
: VP-END ( -- )  VP-EOL LINE-SIZE 1- MIN VP-COL ! ;

: VP-GOTO ( blk lin -- )
  SWAP 1 #BLOCKS @ CLAMP
  DUP VP-SCR @ <> IF SAVE-BUFFERS -1 VP-UNDO-KEY ! THEN
  VP-SCR !  0 #LINES 1- CLAMP VP-LIN !  VP-CLAMP ;

: VP-UP ( -- )                   \ line 0 continues at line 15 of the previous block
  VP-LIN @ IF -1 VP-LIN +! EXIT THEN
  VP-SCR @ 1 > IF VP-SCR @ 1- #LINES 1- VP-GOTO THEN ;
: VP-DOWN ( -- )                 \ line 15 continues at line 0 of the next block
  VP-LIN @ #LINES 1- < IF 1 VP-LIN +! EXIT THEN
  VP-SCR @ #BLOCKS @ < IF VP-SCR @ 1+ 0 VP-GOTO THEN ;
: VP-NEXT-BLOCK ( -- )  VP-SCR @ 1+ 0 VP-GOTO ;
: VP-PREV-BLOCK ( -- )  VP-SCR @ 1- 0 VP-GOTO ;

VARIABLE VP-MARK-SCR   1 VP-MARK-SCR !
VARIABLE VP-MARK-LIN   0 VP-MARK-LIN !
: VP-MARK ( -- )
  VP-SCR @ VP-MARK-SCR !  VP-LIN @ VP-MARK-LIN !  S" marked" VP-SAY ;
: VP-TO-MARK ( -- )  VP-MARK-SCR @ VP-MARK-LIN @ VP-GOTO ;

\ Search all blocks forward from FS-BLK/FS-LIN/FS-COL, wrapping once
CREATE FS-PAT  LINE-SIZE ALLOT
VARIABLE FS-LEN   0 FS-LEN !
VARIABLE FS-BLK   1 FS-BLK !
VARIABLE FS-LIN   0 FS-LIN !
VARIABLE FS-COL   0 FS-COL !

: FS-SET ( c-addr u -- )  LINE-SIZE MIN DUP FS-LEN ! FS-PAT SWAP CMOVE ;

: FS-HERE? ( -- f )              \ match in FS-LIN at FS-COL or later
  FS-LEN @ 0= IF 0 EXIT THEN
  LINE-SIZE FS-LEN @ - 1+  FS-COL @
  2DUP > 0= IF 2DROP 0 EXIT THEN
  DO
    FS-BLK @ BLOCK FS-LIN @ LINE-SIZE * + I +  FS-PAT FS-LEN @ S=
    0= IF I FS-COL ! UNLOOP -1 EXIT THEN
  LOOP 0 ;

: FS-NEXT-LINE ( -- )
  0 FS-COL !  1 FS-LIN +!
  FS-LIN @ #LINES = IF
    0 FS-LIN !  1 FS-BLK +!
    FS-BLK @ #BLOCKS @ > IF 1 FS-BLK ! THEN
  THEN ;

: FS-SEARCH ( -- f )
  #BLOCKS @ #LINES * 1+ 0 DO
    FS-HERE? IF UNLOOP -1 EXIT THEN  FS-NEXT-LINE
  LOOP 0 ;

: FS-DEF-PATTERN ( -- )          \ FS-PAT holds a name; make it ": name "
  FS-LEN @ LINE-SIZE 3 - MIN FS-LEN !
  FS-PAT FS-PAT 2 + FS-LEN @ CMOVE>
  [CHAR] : FS-PAT C!  BL FS-PAT 1+ C!
  BL FS-PAT FS-LEN @ 2 + + C!  3 FS-LEN +! ;

: FS-FROM-START ( -- )  1 FS-BLK !  0 FS-LIN !  0 FS-COL ! ;

: FIND-DEF ( c-addr u -- f )     \ locate ": name " in any block
  FS-SET FS-DEF-PATTERN FS-FROM-START FS-SEARCH ;

: VP-JUMP ( f -- )               \ go to the match left by FS-SEARCH
  IF FS-BLK @ FS-LIN @ VP-GOTO FS-COL @ VP-COL ! VP-CLAMP
  ELSE S" not found" VP-SAY THEN ;

: VP-FIND-NEXT ( -- )
  VP-SCR @ FS-BLK !  VP-LIN @ FS-LIN !  VP-COL @ 1+ FS-COL !
  FS-SEARCH VP-JUMP ;

\ Prompt on the display line; the text lands in FS-PAT
CREATE PR-STR  2 CELLS ALLOT

: PR-SHOW ( -- )
  LN-CLEAR PR-STR 2@ LN-TYPE
  FLD-STR DISPLAY-WIDTH 1- LN-POS @ - LN-TAIL
  LN-POS @ DISPLAY-WIDTH 1- MIN LN-CUR ! ;

: VP-PROMPT ( c-addr u -- f )    \ false when Esc cancels
  PR-STR 2!  FS-PAT LINE-SIZE FS-LEN FLD-USE  0 FS-LEN !
  BEGIN
    PR-SHOW LN-KEY
    FLD-KEY 0= IF
      DUP K-ENTER = IF DROP FS-LEN @ 0= 0= EXIT THEN
      K-ESC = IF 0 EXIT THEN
    THEN
  AGAIN ;

: VP-SEARCH ( -- )  S" /" VP-PROMPT IF VP-FIND-NEXT THEN ;
: VP-FIND-WORD ( -- )
  S" W:" VP-PROMPT IF FS-DEF-PATTERN FS-FROM-START FS-SEARCH VP-JUMP THEN ;

: VP-WORD ( -- c-addr u )        \ the word under the cursor
  VP-CACHE VP-COL @
  BEGIN DUP IF DUP 1- VP-BUF + C@ BL <> ELSE 0 THEN WHILE 1- REPEAT
  VP-BUF +  LINE-SIZE OVER VP-BUF - -
  2DUP BL SCAN NIP - ;
\ Editor keys. In command mode (E) use arrow keys for movement; command
\ letters are upper case (H help, K kill line, L save and load).
\ In text entry (mode I or O) printable keys are text and Esc returns
\ to command keys. Arrows, Home/End, PgUp/PgDn, Del, Ins, Ctrl-S and
\ Ctrl-E work in both.

: VP-LEAVE ( -- )  0 VP-TYPING !  -1 VP-QUIT ! ;
: VP-START-TEXT ( insert? -- )  VP-INSERT !  -1 VP-TYPING ! ;
: VP-APPEND ( -- )  VP-END -1 VP-START-TEXT ;
: VP-LOAD ( -- )  SAVE-BUFFERS 1 VP-WANT ! VP-LEAVE ;

: VP-HELP ( -- )
  VP-WORD ?DUP IF
    31 MIN HELP-NAME >COUNTED  2 VP-WANT ! VP-LEAVE
  ELSE DROP S" no word" VP-SAY THEN ;

: VP-GLOBAL ( c -- c 0 | -1 )
  DUP K-UP     = IF DROP VP-UP         -1 EXIT THEN
  DUP K-DOWN   = IF DROP VP-DOWN       -1 EXIT THEN
  DUP K-LEFT   = IF DROP VP-LEFT       -1 EXIT THEN
  DUP K-RIGHT  = IF DROP VP-RIGHT      -1 EXIT THEN
  DUP K-HOME   = IF DROP VP-HOME       -1 EXIT THEN
  DUP K-END    = IF DROP VP-END        -1 EXIT THEN
  DUP K-PGUP   = IF DROP VP-PREV-BLOCK -1 EXIT THEN
  DUP K-PGDN   = IF DROP VP-NEXT-BLOCK -1 EXIT THEN
  DUP K-DEL    = IF DROP VP-DELETE     -1 EXIT THEN
  DUP K-INS    = IF DROP VP-INSERT @ 0= VP-INSERT ! -1 EXIT THEN
  DUP K-CTRL-S = IF DROP VP-SAVE       -1 EXIT THEN
  DUP K-CTRL-E = IF DROP VP-LEAVE      -1 EXIT THEN
  0 ;

: VP-TEXT-KEY ( c -- )
  DUP K-ESC = IF DROP 0 VP-TYPING ! EXIT THEN
  DUP K-ENTER = IF DROP VP-DOWN VP-HOME EXIT THEN
  DUP K-BS = OVER K-RUBOUT = OR IF DROP VP-BACKSPACE EXIT THEN
  DUP BL K-RUBOUT WITHIN IF VP-PUT EXIT THEN
  DROP ;

: VP-DIGIT ( c -- )              \ 0 with no count pending = line start
  [CHAR] 0 -
  DUP 0= VP-COUNT @ 0= AND IF DROP VP-HOME EXIT THEN
  VP-COUNT @ 10 * + 9999 MIN VP-COUNT ! ;

: VP-NAV-CMD ( c -- )
  DUP [CHAR] I = IF DROP -1 VP-START-TEXT EXIT THEN
  DUP [CHAR] R = IF DROP  0 VP-START-TEXT EXIT THEN
  DUP [CHAR] A = IF DROP VP-APPEND    EXIT THEN
  DUP [CHAR] D = IF DROP VP-DELETE    EXIT THEN
  DUP [CHAR] X = IF DROP VP-KILL-EOL  EXIT THEN
  DUP [CHAR] O = IF DROP VP-OPEN-BELOW IF -1 VP-START-TEXT THEN EXIT THEN
  DUP [CHAR] K = IF DROP VP-KILL-LINE EXIT THEN
  DUP [CHAR] Y = IF DROP VP-YANK-LINE EXIT THEN
  DUP [CHAR] P = IF DROP VP-PUT-LINE  EXIT THEN
  DUP [CHAR] U = IF DROP VP-UNDO!     EXIT THEN
  DUP [CHAR] S = IF DROP VP-SAVE      EXIT THEN
  DUP [CHAR] Q = IF DROP VP-LEAVE     EXIT THEN
  DUP [CHAR] L = IF DROP VP-LOAD      EXIT THEN
  DUP [CHAR] H = IF DROP VP-HELP      EXIT THEN
  DUP [CHAR] M = IF DROP VP-MARK      EXIT THEN
  DUP [CHAR] ' = IF DROP VP-TO-MARK   EXIT THEN
  DUP [CHAR] W = IF DROP VP-FIND-WORD EXIT THEN
  DUP [CHAR] / = IF DROP VP-SEARCH    EXIT THEN
  DUP [CHAR] N = IF DROP VP-FIND-NEXT EXIT THEN
  DUP [CHAR] + = IF DROP VP-NEXT-BLOCK EXIT THEN
  DUP [CHAR] - = IF DROP VP-PREV-BLOCK EXIT THEN
  DUP [CHAR] G = IF DROP VP-SCR @ VP-COUNT @ VP-GOTO EXIT THEN
  DUP [CHAR] B = IF
    DROP VP-COUNT @ ?DUP 0= IF VP-SCR @ THEN 0 VP-GOTO EXIT
  THEN
  DUP K-ESC   = IF DROP VP-LEAVE EXIT THEN
  DUP K-ENTER = IF DROP VP-DOWN VP-HOME EXIT THEN
  DROP ;

: VP-NAV-KEY ( c -- )
  DUP [CHAR] 0 [CHAR] 9 1+ WITHIN IF VP-DIGIT EXIT THEN
  VP-NAV-CMD  0 VP-COUNT ! ;

: VP-DO-KEY ( c -- )              \ leaving a line ends its undo snapshot
  VP-POS-KEY >R
  VP-GLOBAL 0= IF VP-TYPING @ IF VP-TEXT-KEY ELSE VP-NAV-KEY THEN THEN
  VP-POS-KEY R> <> IF -1 VP-UNDO-KEY ! THEN ;

: VP-LOOP ( -- )                 \ edit until Esc, Q, Ctrl-E, L or H
  0 VP-QUIT !  0 VP-WANT !  0 VP-TYPING !  0 VP-COUNT !
  BEGIN VP-SHOW LN-KEY VP-DO-KEY VP-QUIT @ UNTIL ;
\ FORTH-SHELL: the RUN line. ACCEPT reads the line: on the PC-1500 it is
\ the line editor of the ROM, so typing works as in the RUN mode of BASIC.
\ SH-EVAL interprets the line and reports errors through THROW instead of
\ the kernel ABORT.

 -1 CONSTANT E-ABORT
 -2 CONSTANT E-ABORTQ
 -4 CONSTANT E-UNDERFLOW
-13 CONSTANT E-UNDEFINED
-28 CONSTANT E-BREAK           \ ON while output waits for ENTER
-256 CONSTANT E-NEST            \ LOAD nested deeper than LOAD-MAX

VARIABLE SH-ACTIVE   0 SH-ACTIVE !
VARIABLE SH-STATE    0 SH-STATE !    \ 0 = RUN, 1 = ERR, 2 = HELP
VARIABLE SH-REQ      0 SH-REQ !      \ 1 = open the editor
VARIABLE SH-EXIT     0 SH-EXIT !
VARIABLE SH-ERR      0 SH-ERR !
VARIABLE SH-ONBREAK  0 SH-ONBREAK !  \ the ONBREAK of the kernel
VARIABLE SH-HELPREQ  0 SH-HELPREQ !
CREATE SH-ERRWORD  32 ALLOT     0 SH-ERRWORD C!
CREATE ABORT-MSG  2 CELLS ALLOT  0 0 ABORT-MSG 2!
VARIABLE ERR-BLK     0 ERR-BLK !     \ block and line of a LOAD error, 0 = none
VARIABLE ERR-LIN     0 ERR-LIN !

\ The last line that the evaluated code put on the display, without the
\ spaces at its end. The kernel shows the output and holds each line until
\ ENTER. The last line is copied here, to show it as the result.
CREATE OUT-BUF  DISPLAY-WIDTH ALLOT
VARIABLE OUT-LEN     0 OUT-LEN !

: OUT-CLEAR ( -- )  0 OUT-LEN ! ;
: OUT-TAKE ( -- )
  LCD-LINE -TRAILING DUP OUT-LEN !  OUT-BUF SWAP CMOVE ;
: OUT-HOLD ( -- )  CR [CHAR] - EMIT ;   \ hold it until ENTER

\ Interpreter
: SH-NOTE ( c-addr -- c-addr )  DUP COUNT 31 MIN SH-ERRWORD >COUNTED ;

: SH-WORD ( c-addr -- )
  SH-NOTE FIND ?DUP IF
    1+ STATE @ 0= OR IF EXECUTE ELSE COMPILE, THEN
  ELSE
    ?NUMBER 0= IF DROP E-UNDEFINED THROW THEN
    POSTPONE LITERAL
  THEN
  DEPTH 0< IF E-UNDERFLOW THROW THEN ;

: SH-INTERPRET ( -- )
  BEGIN BL WORD DUP C@ WHILE SH-WORD REPEAT DROP ;

: SH-EVAL ( i*x c-addr u -- j*x )
  'SOURCE 2@ >R >R  >IN @ >R
  'SOURCE 2!  0 >IN !
  ['] SH-INTERPRET CATCH
  R> >IN !  R> R> 'SOURCE 2!
  THROW ;

\ LOAD interprets a block line by line from a private copy, so \ ends
\ at the line end and BLOCK calls inside the block cannot disturb it
4 CONSTANT LOAD-MAX
CREATE LOAD-BUFS  LOAD-MAX LINE-SIZE * ALLOT
CREATE LOAD-BLKS  LOAD-MAX CELLS ALLOT
VARIABLE LOAD-DEPTH  0 LOAD-DEPTH !

: LOAD-BUF ( -- c-addr )  LOAD-DEPTH @ 1- LINE-SIZE * LOAD-BUFS + ;
: LOAD-BLK ( -- a-addr )  LOAD-DEPTH @ 1- CELLS LOAD-BLKS + ;

: LOAD-LINE ( i*x blk lin -- j*x )
  2DUP >R >R
  LINE-SIZE * SWAP BLOCK +  LOAD-BUF LINE-SIZE CMOVE
  LOAD-BUF LINE-SIZE ['] SH-EVAL CATCH
  R> R> ROT
  ?DUP IF
    ERR-BLK @ 0= IF >R ERR-LIN ! ERR-BLK ! R> ELSE NIP NIP THEN
    >R 2DROP R> THROW
  THEN
  2DROP ;

: LOAD-ALL ( i*x -- j*x )  #LINES 0 DO LOAD-BLK @ I LOAD-LINE LOOP ;

: LOAD ( i*x u -- j*x )
  LOAD-DEPTH @ LOAD-MAX = IF DROP E-NEST THROW THEN
  BLK-CHECK  1 LOAD-DEPTH +!  LOAD-BLK !
  ['] LOAD-ALL CATCH  -1 LOAD-DEPTH +!  THROW ;

: THRU ( i*x u1 u2 -- j*x )
  1+ SWAP 2DUP > IF DO I LOAD LOOP ELSE 2DROP THEN ;

\ Top-level evaluation of one RUN line
: SH-FAILED ( n -- )
  SH-ERR !  0 STATE !  0 LOAD-DEPTH !  1 SH-STATE !
  ERR-BLK @ IF
    ERR-BLK @ ERR-LIN @ VP-GOTO  0 VP-COL !
    SH-ERRWORD COUNT FS-SET
    ERR-BLK @ FS-BLK !  ERR-LIN @ FS-LIN !  0 FS-COL !
    FS-HERE? IF FS-COL @ VP-COL ! THEN
  THEN ;

: SH-RUN ( i*x c-addr u -- j*x )
  0 ERR-BLK !  0 SH-HELPREQ !  0 SH-STATE !  OUT-CLEAR
  PAGE  ['] SH-EVAL CATCH  OUT-TAKE
  ?DUP IF >R 2DROP R> SH-FAILED THEN
  SH-HELPREQ @ SH-STATE @ 0= AND IF 2 SH-STATE ! THEN
  \ the display goes to an error, help or the editor: show the output first
  \ (ON ends this wait as ENTER does)
  OUT-LEN @ IF SH-STATE @ SH-REQ @ OR IF ['] OUT-HOLD CATCH DROP THEN THEN ;

\ HELP: the definition line in the blocks, else what the dictionary knows
CREATE HELP-BUF  20 ALLOT
VARIABLE HELP-LEN    0 HELP-LEN !
VARIABLE HELP-BLK    0 HELP-BLK !    \ where the definition was found, 0 = nowhere
VARIABLE HELP-LIN    0 HELP-LIN !

: HELP-ADD ( c-addr u -- )
  20 HELP-LEN @ - MIN 0 MAX >R  HELP-BUF HELP-LEN @ + R@ CMOVE  R> HELP-LEN +! ;
: HELP-SET ( c-addr u -- )  0 HELP-LEN ! HELP-ADD ;

: HELP-FROM-SOURCE ( -- f )
  HELP-NAME COUNT FIND-DEF 0= IF 0 EXIT THEN
  FS-BLK @ HELP-BLK !  FS-LIN @ HELP-LIN !
  FS-BLK @ BLOCK FS-LIN @ LINE-SIZE * +
  FS-COL @ FS-LEN @ + DUP >R +  LINE-SIZE R> -
  BL SKIP -TRAILING HELP-SET  -1 ;

VARIABLE CP-A
VARIABLE CP-B
: CPL ( c-addr1 c-addr2 n -- k )   \ length of the common prefix
  >R CP-B ! CP-A ! R> 0
  BEGIN
    2DUP > IF DUP CP-A @ + C@ OVER CP-B @ + C@ = ELSE 0 THEN
  WHILE 1+ REPEAT
  NIP ;

VARIABLE NEAR-A
VARIABLE NEAR-U
VARIABLE NEAR-NFA
VARIABLE NEAR-LEN
: NEAREST ( c-addr u -- )        \ dictionary name sharing the longest prefix
  NEAR-U ! NEAR-A !  0 NEAR-NFA !  0 NEAR-LEN !
  LATEST @ BEGIN DUP WHILE
    DUP COUNT 127 AND  NEAR-A @ SWAP NEAR-U @ MIN  CPL
    DUP NEAR-LEN @ > IF NEAR-LEN ! DUP NEAR-NFA ! ELSE DROP THEN
    NFA>LFA @
  REPEAT DROP ;

: HELP-COMPUTE ( -- )
  0 HELP-BLK !  0 HELP-LEN !
  HELP-FROM-SOURCE IF EXIT THEN
  HELP-NAME FIND ?DUP IF
    NIP 1 = IF S" immediate, no source" ELSE S" word, no source" THEN
    HELP-SET EXIT
  THEN
  DROP HELP-NAME COUNT NEAREST
  NEAR-LEN @ IF
    S" ? near " HELP-SET  NEAR-NFA @ COUNT 127 AND HELP-ADD
  ELSE S" ? not found" HELP-SET THEN ;

\ Display before a line is typed. The first key clears it.
\           RUN:  3     7 25             ERR: -13 SQUAR ?
\           HELP: ?SQUA( n -- n*n ) DUP *
VARIABLE RUN-D       0 RUN-D !       \ user stack depth at display time
VARIABLE RUN-PICK    0 RUN-PICK !    \ stack item shown, 0 = top
80 CONSTANT RUN-MAX
CREATE RUN-BUF  RUN-MAX ALLOT
VARIABLE RUN-LEN     0 RUN-LEN !

\ Keys that end ACCEPT without running the line, for EXITKEYS. H is only
\ on the ERR line, where it gives help as the first key.
CREATE RUN-EXITS  2 C, K-CTRL-E C, K-TAB C,
CREATE ERR-EXITS  3 C, K-CTRL-E C, K-TAB C, CHAR H C,

: RUN-ITEM ( k -- x )  RUN-D @ SWAP - CELLS S0 SWAP - @ ;

: RUN-PREFIX ( -- )
  RUN-D @ DUP 10 < IF [CHAR] 0 + ELSE DROP [CHAR] + THEN LN-C
  RUN-PICK @ RUN-D @ < IF
    RUN-PICK @ RUN-ITEM N>S RUN-PREFIX 1- LN-RJUST
  ELSE RUN-PREFIX 1- LN-SPACES THEN ;

\ After the stack, one space, then the last line of the output. If it does
\ not fit there, it has the whole display, and F5 shows the stack. Without
\ output: the > prompt, ] inside a definition, or #n for stack item n.
: RUN-RESULT? ( -- f )           \ true when the output is shown
  OUT-LEN @ 0= 0=  RUN-PICK @ 0= AND ;

: RUN-WIDE? ( -- f )             \ true when the output hides the stack
  RUN-RESULT? OUT-LEN @ DISPLAY-WIDTH RUN-OUT - > AND ;

: RUN-SHOW-LINE ( -- )
  RUN-WIDE? IF OUT-BUF OUT-LEN @ LN-TYPE EXIT THEN
  RUN-PREFIX BL LN-C
  RUN-RESULT? IF OUT-BUF OUT-LEN @ LN-TYPE EXIT THEN
  RUN-PICK @ ?DUP IF [CHAR] # LN-C [CHAR] 0 + LN-C EXIT THEN
  STATE @ IF [CHAR] ] ELSE [CHAR] > THEN LN-C ;

: ERR-MSG ( n -- c-addr u )
  DUP E-UNDEFINED = IF DROP S" ?" EXIT THEN
  DUP E-UNDERFLOW = IF DROP S" stack?" EXIT THEN
  DUP E-ABORTQ    = IF DROP ABORT-MSG 2@ EXIT THEN
  DUP E-ABORT     = IF DROP S" abort" EXIT THEN
  DUP E-BLOCK     = IF DROP S" block?" EXIT THEN
  DUP E-BREAK     = IF DROP S" break" EXIT THEN
  DUP E-NEST      = IF DROP S" load nesting" EXIT THEN
  DROP S" error" ;

: ERR-SHOW-LINE ( -- )
  SH-ERR @ ERR-PREFIX 1- LN-SDEC BL LN-C
  SH-ERR @ E-ABORTQ <> IF SH-ERRWORD COUNT LN-TYPE BL LN-C THEN
  SH-ERR @ ERR-MSG LN-TYPE ;

: HELP-SHOW-LINE ( -- )
  [CHAR] ? LN-C  HELP-NAME COUNT HELP-PREFIX 1- LN-FIELD
  HELP-LEN @ IF HELP-BUF HELP-LEN @ LN-TYPE EXIT THEN
  HELP-BLK @ IF
    S" defined at " LN-TYPE HELP-BLK @ LN-2D [CHAR] : LN-C HELP-LIN @ LN-2D
  THEN ;

: SH-SHOW ( -- )                 \ must be entered with only user data stacked
  DEPTH RUN-D !  LN-CLEAR
  SH-STATE @ 1 = IF ERR-SHOW-LINE EXIT THEN
  SH-STATE @ 2 = IF HELP-SHOW-LINE EXIT THEN
  RUN-SHOW-LINE ;

\ Words for the RUN line
: HELP ( "name" -- )
  BL WORD COUNT 31 MIN HELP-NAME >COUNTED  HELP-COMPUTE  -1 SH-HELPREQ !
  SH-ACTIVE @ 0= IF LN-CLEAR HELP-SHOW-LINE LN-SHOW THEN ;

: E ( -- )                       \ back to the editor at the last position
  SH-ACTIVE @ IF 1 SH-REQ ! EXIT THEN
  VP-LOOP VP-WANT @ 1 = IF VP-SCR @ LOAD THEN ;

: VP-EDIT ( blk -- )  0 VP-GOTO  0 VP-COL !  E ;
: EXIT-SHELL ( -- )  -1 SH-EXIT ! ;

\ Reading and running a line
: RUN-RESULT-COL ( -- n )        \ where a space as the first key finds the
  SH-STATE @ 0= RUN-RESULT? AND  \ result to go on with, 26 = no result
  IF RUN-WIDE? IF 0 ELSE RUN-OUT THEN ELSE DISPLAY-WIDTH THEN ;

\ The settings are for this ACCEPT only: a program may use ACCEPT too.
: RUN-READ ( -- c )              \ the line to RUN-BUF; c = the key that ended it
  SH-STATE @ 1 = IF ERR-EXITS ELSE RUN-EXITS THEN EXITKEYS !
  RUN-RESULT-COL RESULT !
  RUN-BUF RUN-MAX ACCEPT RUN-LEN !
  0 EXITKEYS !  0 RESULT !  ENDKEY @ ;

: RUN-ENTER ( -- )
  0 SH-STATE !  0 RUN-PICK !
  RUN-LEN @ 0= IF EXIT THEN
  RUN-BUF RUN-LEN @  0 RUN-LEN !
  SH-RUN ;

: RUN-NEXT-PICK ( -- )           \ F5 or Tab: show the next stack item, up to 9
  RUN-WIDE? IF OUT-CLEAR EXIT THEN
  DEPTH 10 MIN RUN-PICK @ 1+ TUCK > AND RUN-PICK ! ;

: SH-OPEN-EDITOR ( -- )
  SH-STATE @ 2 = HELP-BLK @ AND IF
    HELP-BLK @ HELP-LIN @ VP-GOTO  0 VP-COL !
  THEN
  0 SH-STATE !  1 SH-REQ ! ;

: SH-HELP-ERROR ( -- )
  SH-ERRWORD COUNT HELP-NAME >COUNTED  HELP-COMPUTE  2 SH-STATE ! ;

\ RUN-LEN counts the line typed so far when a key other than ENTER ends
\ ACCEPT. It is not run; LEFT or RIGHT brings it back.
: RUN-KEY ( c -- )
  DUP K-CTRL-E = IF DROP SH-OPEN-EDITOR EXIT THEN
  DUP K-TAB    = IF DROP 0 SH-STATE ! RUN-NEXT-PICK EXIT THEN
  K-ENTER      = IF RUN-ENTER EXIT THEN
  SH-HELP-ERROR ;                \ H on the ERR line

\ The editor runs between two lines; L and H in the editor come back here
: SH-LOAD-SCR ( -- )             \ type "n LOAD" into the RUN line and run it
  VP-SCR @ 0 <# #S #>  DUP RUN-LEN !  RUN-BUF SWAP CMOVE
  S"  LOAD" RUN-BUF RUN-LEN @ + SWAP DUP RUN-LEN +! CMOVE
  RUN-ENTER ;

: SH-EDIT ( -- )
  VP-LOOP
  VP-WANT @ 1 = IF SH-LOAD-SCR THEN
  VP-WANT @ 2 = IF HELP-COMPUTE 2 SH-STATE ! THEN ;

: SH-SERVE ( -- )  BEGIN SH-REQ @ WHILE 0 SH-REQ ! SH-EDIT REPEAT ;

: SH-STEP ( i*x -- j*x )  SH-SERVE SH-SHOW LN-SHOW RUN-READ RUN-KEY ;

VARIABLE SH-RP  0 SH-RP !        \ RP@ at entry; deeper means nested

: SH-BREAK ( -- )  E-BREAK THROW ;

: FORTH-SHELL ( -- )             \ also restarts after a kernel ABORT
  SH-ACTIVE @ IF RP@ SH-RP @ U< IF EXIT THEN THEN
  RP@ SH-RP !  0 HANDLER !  0 LOAD-DEPTH !  0 STATE !
  -1 SH-ACTIVE !  0 SH-EXIT !  0 SH-STATE !  0 SH-REQ !
  0 RUN-LEN !  0 RUN-PICK !  OUT-CLEAR
  ONBREAK @ SH-ONBREAK !  ['] SH-BREAK ONBREAK !
  BEGIN
    ['] SH-STEP CATCH
    ?DUP IF 0 ERR-BLK !  0 SH-ERRWORD C!  SH-FAILED THEN
  SH-EXIT @ UNTIL
  SH-ONBREAK @ ONBREAK !  0 SH-ACTIVE ! ;
\ Load last. These names shadow kernel words for code compiled from
\ here on. The kernel . and U. ABORT on an empty stack, which would leave
\ the shell. Here, SH-WORD reports it.
: U. ( u -- )  0 <# #S #> TYPE SPACE ;
: . ( n -- )  N>S TYPE SPACE ;
: .S ( -- )  SP@ S0 - IF SP@ S0 2 - DO I @ U. -2 +LOOP THEN ;

\ Errors as THROW codes, so the shell can show them on the ERR line
: ABORT ( -- )  E-ABORT THROW ;
: (ABORT") ( f c-addr u -- )
  ROT IF
    HANDLER @ 0= IF TYPE ABORT THEN
    ABORT-MSG 2! E-ABORTQ THROW
  THEN 2DROP ;
: ABORT" ( "text" -- )  POSTPONE S" POSTPONE (ABORT") ; IMMEDIATE
: ' ( "name" -- xt )  BL WORD SH-NOTE FIND 0= IF DROP E-UNDEFINED THROW THEN ;
: ['] ( "name" -- )  ' POSTPONE LITERAL ; IMMEDIATE
