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
