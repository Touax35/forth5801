\ PC-1500 keyboard and LCD on cam5801 -- load right after constants.fs
\ (tools/pc1500img.py does; the PC build does not load this file).
\ cam5801 KEY returns every code of the ROM key scan (manual 4-4, key code
\ chart). SHIFT (01H) and the next key arrive separately: the KEY below reads
\ them as a pair. SHIFT and a key with a shifted legend gives that character
\ (SHIFT * = :, SHIFT + = ;, SHIFT F1 = ! ...); SHIFT and any other control
\ key gives 100H + its code (SHIFT left = DEL, SHIFT right = INS).

\ LCD: cam5801 EMIT takes 0Dh as a pending new line; forthsh wants
\ column 0 (LINE26). The line is repainted whole, so no "more" pause.
: EMIT ( c -- )  DUP 13 = IF DROP 0 0 AT-XY ELSE EMIT THEN ;
0 MORE !

HEX
: PC-SHIFT ( c -- c' )           \ the key that followed SHIFT
  DUP 11 = IF DROP [CHAR] ! EXIT THEN    \ F1
  DUP 12 = IF DROP [CHAR] " EXIT THEN    \ F2
  DUP 13 = IF DROP [CHAR] # EXIT THEN    \ F3
  DUP 14 = IF DROP [CHAR] $ EXIT THEN    \ F4
  DUP 15 = IF DROP [CHAR] % EXIT THEN    \ F5
  DUP 16 = IF DROP [CHAR] & EXIT THEN    \ F6
  DUP [CHAR] ( = IF DROP [CHAR] < EXIT THEN
  DUP [CHAR] ) = IF DROP [CHAR] > EXIT THEN
  DUP [CHAR] / = IF DROP [CHAR] ? EXIT THEN
  DUP [CHAR] * = IF DROP [CHAR] : EXIT THEN
  DUP [CHAR] - = IF DROP [CHAR] , EXIT THEN
  DUP [CHAR] + = IF DROP [CHAR] ; EXIT THEN
  DUP [CHAR] = = IF DROP [CHAR] @ EXIT THEN
  DUP BL = IF DROP [CHAR] ^ EXIT THEN
  DUP BL < IF 100 OR THEN ;              \ other control keys: 100H + code

: KEY ( -- c )  KEY DUP 1 = IF DROP KEY PC-SHIFT THEN ;

\ forthsh actions on PC-1500 keys (codes from the key code chart)
 0A CONSTANT K-UP                \ up arrow
 0B CONSTANT K-DOWN              \ down arrow
 08 CONSTANT K-LEFT              \ left arrow
 0C CONSTANT K-RIGHT             \ right arrow
108 CONSTANT K-DEL               \ SHIFT left (DEL)
10C CONSTANT K-INS               \ SHIFT right (INS)
 18 CONSTANT K-ESC               \ CL
 0D CONSTANT K-ENTER             \ ENTER
 19 CONSTANT K-CTRL-E            \ RCL: editor
 1B CONSTANT K-CTRL-S            \ DEF: save
 11 CONSTANT K-HOME              \ F1
 12 CONSTANT K-END               \ F2
 13 CONSTANT K-PGUP              \ F3
 14 CONSTANT K-PGDN              \ F4
 15 CONSTANT K-TAB               \ F5
 1F CONSTANT K-BS                \ MODE: backspace
DECIMAL
