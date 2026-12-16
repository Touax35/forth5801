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
