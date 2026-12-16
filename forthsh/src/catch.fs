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
