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
