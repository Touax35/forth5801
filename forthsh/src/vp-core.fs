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
