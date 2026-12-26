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
