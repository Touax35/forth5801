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
