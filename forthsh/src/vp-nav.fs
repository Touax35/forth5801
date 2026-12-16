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
