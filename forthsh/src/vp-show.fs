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
