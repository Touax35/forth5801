( forthsh constants -- load first: CamelForth/Z80 v1.2 has no \ )
: \ ( -- )  SOURCE NIP >IN ! ; IMMEDIATE

DECIMAL

\ Display geometry: one physical line of 26 characters
26 CONSTANT DISPLAY-WIDTH
 8 CONSTANT PREFIX-WIDTH        \ EDIT: "E*01:03 "
DISPLAY-WIDTH PREFIX-WIDTH - CONSTANT VIEW-WIDTH
 7 CONSTANT RUN-PREFIX          \ RUN:  depth digit + 6-char stack item
RUN-PREFIX 1+ CONSTANT RUN-OUT \ RUN:  column of the output, after a space
 5 CONSTANT ERR-PREFIX          \ ERR:  "-13 "  + space
 6 CONSTANT HELP-PREFIX         \ HELP: "?" + 5-char name

\ Block model: 16 lines of 64 characters
64 CONSTANT LINE-SIZE
16 CONSTANT #LINES
LINE-SIZE #LINES * CONSTANT BLOCK-SIZE

\ Key bytes delivered by KEY
  8 CONSTANT K-BS
  9 CONSTANT K-TAB
 13 CONSTANT K-ENTER
 27 CONSTANT K-ESC
  5 CONSTANT K-CTRL-E
 19 CONSTANT K-CTRL-S
127 CONSTANT K-RUBOUT

\ Extended keys: camel80d's KEY must translate keyboard scan codes
\ for these keys into the bytes below
128 CONSTANT K-UP
129 CONSTANT K-DOWN
130 CONSTANT K-LEFT
131 CONSTANT K-RIGHT
132 CONSTANT K-HOME
133 CONSTANT K-END
134 CONSTANT K-PGUP
135 CONSTANT K-PGDN
136 CONSTANT K-DEL
137 CONSTANT K-INS

\ Cursor: drawn by blinking one cell, EMIT has no cursor control
95 CONSTANT CURSOR-CHAR         \ _
VARIABLE BLINK-RATE  1500 BLINK-RATE !   \ KEY? polls per phase, 0 = steady
