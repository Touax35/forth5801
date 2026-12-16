\ Load last. These names shadow kernel words for code compiled from
\ here on. While the shell evaluates a line, output is collected for the
\ RUN line; otherwise it goes to the kernel words unchanged. Kernel
\ words compiled earlier (WORDS, kernel ABORT) are not affected.

: EMIT ( c -- )  OUT-ON @ IF OUT-C ELSE EMIT THEN ;
: TYPE ( c-addr u -- )
  OUT-ON @ IF
    BEGIN DUP WHILE OVER C@ OUT-C 1 /STRING REPEAT 2DROP
  ELSE TYPE THEN ;
: CR ( -- )  OUT-ON @ IF BL OUT-C ELSE CR THEN ;
: SPACE ( -- )  BL EMIT ;
: SPACES ( n -- )  BEGIN DUP 0 > WHILE SPACE 1- REPEAT DROP ;
: U. ( u -- )  0 <# #S #> TYPE SPACE ;
: . ( n -- )  N>S TYPE SPACE ;
: .S ( -- )  SP@ S0 - IF SP@ S0 2 - DO I @ U. -2 +LOOP THEN ;
: ." ( "text" -- )  POSTPONE S" POSTPONE TYPE ; IMMEDIATE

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
