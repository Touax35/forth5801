; SPDX-License-Identifier: GPL-3.0-or-later
; Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
; Generated from camel80h.azm by tools/azm2asx.py, then edited by hand.
;
; ===============================================
; CamelForth for the Sharp LH5801
; Port of CamelForth/80 v1.2
; Copyright (c) 1994,1995 Bradford J. Rodriguez
;
; This program is free software; you can redistribute it and/or modify
; it under the terms of the GNU General Public License as published by
; the Free Software Foundation; either version 3 of the License, or
; (at your option) any later version.
;
; This program is distributed in the hope that it will be useful,
; but WITHOUT ANY WARRANTY; without even the implied warranty of
; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
; GNU General Public License for more details.
;
; You should have received a copy of the GNU General Public License
; along with this program.  If not, see <http://www.gnu.org/licenses/>.

; Commercial inquiries should be directed to the author at
; 115 First St., #105, Collingwood, Ontario L9Y 4W3 Canada
; or via email to bj@camelforth.com
;
; ===============================================
; CAMEL58H.ASM: High Level Words
;   Source code is for sdaslh5801 (ASxxxx).
;   Forth words are documented as follows:
;*   NAME     stack -- stack    description
;   Word names in upper case are from the ANS
;   Forth Core word set.  Names in lower case are
;   "internal" implementation words & extensions.
; ===============================================

; SYSTEM VARIABLES & CONSTANTS ==================

;C BL      -- char            an ASCII space
	HEAD	0
	.db	2
	.ascii	"BL"
BL:
	SJP	DOCON
	.dw	0x20

;Z tibsize  -- n         size of TIB
	HEAD	0
	.db	7
	.ascii	"TIBSIZE"
TIBSIZE:
	SJP	DOCON
	.dw	124	; 2 chars safety zone

;X tib     -- a-addr     Terminal Input Buffer
;  HEX 82 CONSTANT TIB   CP/M systems: 126 bytes
;                        (LH5801 port: USER TIB)
;  HEX -80 USER TIB      others: below user area
	HEAD	0
	.db	3
	.ascii	"TIB"
TIB:
	SJP	DOUSER
	.dw	-0x80

;Z u0      -- a-addr       current user area adrs
;  0 USER U0
	HEAD	0
	.db	2
	.ascii	"U0"
U0:
	SJP	DOUSER
	.dw	0

;C >IN     -- a-addr        holds offset into TIB
;  2 USER >IN
	HEAD	0
	.db	3
	.ascii	">IN"
TOIN:
	SJP	DOUSER
	.dw	2

;C BASE    -- a-addr       holds conversion radix
;  4 USER BASE
	HEAD	0
	.db	4
	.ascii	"BASE"
BASE:
	SJP	DOUSER
	.dw	4

;C STATE   -- a-addr       holds compiler state
;  6 USER STATE
	HEAD	0
	.db	5
	.ascii	"STATE"
STATE:
	SJP	DOUSER
	.dw	6

;Z dp      -- a-addr       holds dictionary ptr
;  8 USER DP
	HEAD	0
	.db	2
	.ascii	"DP"
DP:
	SJP	DOUSER
	.dw	8

;Z 'source  -- a-addr      two cells: len, adrs
; 10 USER 'SOURCE
;    head TICKSOURCE,7,'SOURCE,douser
	HEAD	0		; hand-expanded header
	.db	7,0x27	; tick character
	.ascii	"SOURCE"
TICKSOURCE:
	SJP	DOUSER	; in name!
	.dw	10

;Z latest    -- a-addr     last word in dict.
;   14 USER LATEST
	HEAD	0
	.db	6
	.ascii	"LATEST"
LATEST:
	SJP	DOUSER
	.dw	14

;Z hp       -- a-addr     HOLD pointer
;   16 USER HP
	HEAD	0
	.db	2
	.ascii	"HP"
HP:
	SJP	DOUSER
	.dw	16

;Z LP       -- a-addr     Leave-stack pointer
;   18 USER LP
	HEAD	0
	.db	2
	.ascii	"LP"
LP:
	SJP	DOUSER
	.dw	18

;Z s0       -- a-addr     end of parameter stack
	HEAD	0
	.db	2
	.ascii	"S0"
S0:
	SJP	DOUSER
	.dw	0x100

;X PAD       -- a-addr    user PAD buffer
;                         = end of hold area!
	HEAD	0
	.db	3
	.ascii	"PAD"
PAD:
	SJP	DOUSER
	.dw	0x128

;Z l0       -- a-addr     bottom of Leave stack
	HEAD	0
	.db	2
	.ascii	"L0"
L0:
	SJP	DOUSER
	.dw	0x180

;Z r0       -- a-addr     end of return stack
	HEAD	0
	.db	2
	.ascii	"R0"
R0:
	SJP	DOUSER
	.dw	0x200

;Z uinit    -- addr  initial values for user area
	HEAD	0
	.db	5
	.ascii	"UINIT"
UINIT:
	SJP	DOCREATE
	.dw	0,0,10,0	; reserved,>IN,BASE,STATE
	.dw	ENDDICT	; DP
	.dw	0,0	; SOURCE init'd elsewhere
	.dw	LASTWORD	; LATEST
	.dw	0	; HP init'd elsewhere

;Z #init    -- n    #bytes of user area init data
	HEAD	0
	.db	5
	.ascii	"#INIT"
NINIT:
	SJP	DOCON
	.dw	18

; ARITHMETIC OPERATORS ==========================

;C S>D    n -- d          single -> double prec.
;   DUP 0< ;
	HEAD	0
	.db	3
	.ascii	"S>D"
STOD:
	SJP	DOCOLON
	.dw	DUP,ZEROLESS,EXIT

;Z ?NEGATE  n1 n2 -- n3  negate n1 if n2 negative
;   0< IF NEGATE THEN ;        ...a common factor
	HEAD	0
	.db	7
	.ascii	"?NEGATE"
QNEGATE:
	SJP	DOCOLON
	.dw	ZEROLESS,QBRANCH,QNEG1,NEGATE
QNEG1:
	.dw	EXIT

;C ABS     n1 -- +n2     absolute value
;   DUP ?NEGATE ;
	HEAD	0
	.db	3
	.ascii	"ABS"
ABS:
	SJP	DOCOLON
	.dw	DUP,QNEGATE,EXIT

;X DNEGATE   d1 -- d2     negate double precision
;   SWAP INVERT SWAP INVERT 1 M+ ;
	HEAD	0
	.db	7
	.ascii	"DNEGATE"
DNEGATE:
	SJP	DOCOLON
	.dw	SWOP,INVERT,SWOP,INVERT,LIT,1,MPLUS
	.dw	EXIT

;Z ?DNEGATE  d1 n -- d2   negate d1 if n negative
;   0< IF DNEGATE THEN ;       ...a common factor
	HEAD	0
	.db	8
	.ascii	"?DNEGATE"
QDNEGATE:
	SJP	DOCOLON
	.dw	ZEROLESS,QBRANCH,DNEG1,DNEGATE
DNEG1:
	.dw	EXIT

;X DABS     d1 -- +d2    absolute value dbl.prec.
;   DUP ?DNEGATE ;
	HEAD	0
	.db	4
	.ascii	"DABS"
DABS:
	SJP	DOCOLON
	.dw	DUP,QDNEGATE,EXIT

;C M*     n1 n2 -- d    signed 16*16->32 multiply
;   2DUP XOR >R        carries sign of the result
;   SWAP ABS SWAP ABS UM*
;   R> ?DNEGATE ;
	HEAD	0
	.db	2
	.ascii	"M*"
MSTAR:
	SJP	DOCOLON
	.dw	TWODUP,LXOR,TOR
	.dw	SWOP,ABS,SWOP,ABS,UMSTAR
	.dw	RFROM,QDNEGATE,EXIT

;C SM/REM   d1 n1 -- n2 n3   symmetric signed div
;   2DUP XOR >R              sign of quotient
;   OVER >R                  sign of remainder
;   ABS >R DABS R> UM/MOD
;   SWAP R> ?NEGATE
;   SWAP R> ?NEGATE ;
; Ref. dpANS-6 section 3.2.2.1.
	HEAD	0
	.db	6
	.ascii	"SM/REM"
SMSLASHREM:
	SJP	DOCOLON
	.dw	TWODUP,LXOR,TOR,OVER,TOR
	.dw	ABS,TOR,DABS,RFROM,UMSLASHMOD
	.dw	SWOP,RFROM,QNEGATE,SWOP,RFROM,QNEGATE
	.dw	EXIT

;C FM/MOD   d1 n1 -- n2 n3   floored signed div'n
;   DUP >R              save divisor
;   SM/REM
;   OVER DUP 0= 0=      if remainder nonzero
;   SWAP 0< R@ 0< XOR   and its sign differs
;   AND IF                from the divisor's,
;       1- SWAP           decrement quotient
;       R> + SWAP         add divisor to rem'dr
;   ELSE R> DROP THEN ;
; Ref. dpANS-6 section 3.2.2.1.
; LH5801 port: v1.2 tested "DUP 0< IF" (quotient
; negative), which is wrong when the remainder is
; zero, e.g. -1 S>D 1 FM/MOD gave 1 -2.  Fixed so
; the Hayes core tests pass.
	HEAD	0
	.db	6
	.ascii	"FM/MOD"
FMSLASHMOD:
	SJP	DOCOLON
	.dw	DUP,TOR,SMSLASHREM
	.dw	OVER,DUP,ZEROEQUAL,ZEROEQUAL
	.dw	SWOP,ZEROLESS,RFETCH,ZEROLESS,LXOR
	.dw	LAND,QBRANCH,FMMOD1
	.dw	ONEMINUS,SWOP,RFROM,PLUS,SWOP
	.dw	BRANCH,FMMOD2
FMMOD1:
	.dw	RFROM,DROP
FMMOD2:
	.dw	EXIT

;C *      n1 n2 -- n3       signed multiply
;   M* DROP ;
	HEAD	0
	.db	1
	.ascii	"*"
STAR:
	SJP	DOCOLON
	.dw	MSTAR,DROP,EXIT

;C /MOD   n1 n2 -- n3 n4    signed divide/rem'dr
;   >R S>D R> FM/MOD ;
	HEAD	0
	.db	4
	.ascii	"/MOD"
SLASHMOD:
	SJP	DOCOLON
	.dw	TOR,STOD,RFROM,FMSLASHMOD,EXIT

;C /      n1 n2 -- n3       signed divide
;   /MOD nip ;
	HEAD	0
	.db	1
	.ascii	"/"
SLASH:
	SJP	DOCOLON
	.dw	SLASHMOD,NIP,EXIT

;C MOD    n1 n2 -- n3       signed remainder
;   /MOD DROP ;
	HEAD	0
	.db	3
	.ascii	"MOD"
MOD:
	SJP	DOCOLON
	.dw	SLASHMOD,DROP,EXIT

;C */MOD  n1 n2 n3 -- n4 n5    n1*n2/n3, rem&quot
;   >R M* R> FM/MOD ;
	HEAD	0
	.db	5
	.ascii	"*/MOD"
SSMOD:
	SJP	DOCOLON
	.dw	TOR,MSTAR,RFROM,FMSLASHMOD,EXIT

;C */     n1 n2 n3 -- n4        n1*n2/n3
;   */MOD nip ;
	HEAD	0
	.db	2
	.ascii	"*/"
STARSLASH:
	SJP	DOCOLON
	.dw	SSMOD,NIP,EXIT

;C MAX    n1 n2 -- n3       signed maximum
;   2DUP < IF SWAP THEN DROP ;
	HEAD	0
	.db	3
	.ascii	"MAX"
MAX:
	SJP	DOCOLON
	.dw	TWODUP,LESS,QBRANCH,MAX1,SWOP
MAX1:
	.dw	DROP,EXIT

;C MIN    n1 n2 -- n3       signed minimum
;   2DUP > IF SWAP THEN DROP ;
	HEAD	0
	.db	3
	.ascii	"MIN"
MIN:
	SJP	DOCOLON
	.dw	TWODUP,GREATER,QBRANCH,MIN1,SWOP
MIN1:
	.dw	DROP,EXIT

; DOUBLE OPERATORS ==============================

;C 2@    a-addr -- x1 x2    fetch 2 cells
;   DUP CELL+ @ SWAP @ ;
;   the lower address will appear on top of stack
	HEAD	0
	.db	2
	.ascii	"2@"
TWOFETCH:
	SJP	DOCOLON
	.dw	DUP,CELLPLUS,FETCH,SWOP,FETCH,EXIT

;C 2!    x1 x2 a-addr --    store 2 cells
;   SWAP OVER ! CELL+ ! ;
;   the top of stack is stored at the lower adrs
	HEAD	0
	.db	2
	.ascii	"2!"
TWOSTORE:
	SJP	DOCOLON
	.dw	SWOP,OVER,STORE,CELLPLUS,STORE,EXIT

;C 2DROP  x1 x2 --          drop 2 cells
;   DROP DROP ;
	HEAD	0
	.db	5
	.ascii	"2DROP"
TWODROP:
	SJP	DOCOLON
	.dw	DROP,DROP,EXIT

;C 2DUP   x1 x2 -- x1 x2 x1 x2   dup top 2 cells
;   OVER OVER ;
	HEAD	0
	.db	4
	.ascii	"2DUP"
TWODUP:
	SJP	DOCOLON
	.dw	OVER,OVER,EXIT

;C 2SWAP  x1 x2 x3 x4 -- x3 x4 x1 x2  per diagram
;   ROT >R ROT R> ;
	HEAD	0
	.db	5
	.ascii	"2SWAP"
TWOSWAP:
	SJP	DOCOLON
	.dw	ROT,TOR,ROT,RFROM,EXIT

;C 2OVER  x1 x2 x3 x4 -- x1 x2 x3 x4 x1 x2
;   >R >R 2DUP R> R> 2SWAP ;
	HEAD	0
	.db	5
	.ascii	"2OVER"
TWOOVER:
	SJP	DOCOLON
	.dw	TOR,TOR,TWODUP,RFROM,RFROM
	.dw	TWOSWAP,EXIT

; INPUT/OUTPUT ==================================

;C COUNT   c-addr1 -- c-addr2 u  counted->adr/len
;   DUP CHAR+ SWAP C@ ;
	HEAD	0
	.db	5
	.ascii	"COUNT"
COUNT:
	SJP	DOCOLON
	.dw	DUP,CHARPLUS,SWOP,CFETCH,EXIT

	.ifndef	PC1500		; PC-1500: CR is in camel58p.asm
;C CR      --               output newline
;   0D EMIT 0A EMIT ;
	HEAD	0
	.db	2
	.ascii	"CR"
CR:
	SJP	DOCOLON
	.dw	LIT,0xA,EMIT,EXIT	; LH5801/ucsim: LF only

;C SPACE   --               output a space
;   BL EMIT ;
	.endif

	HEAD	0
	.db	5
	.ascii	"SPACE"
SPACE:
	SJP	DOCOLON
	.dw	BL,EMIT,EXIT

;C SPACES   n --            output n spaces
;   BEGIN DUP WHILE SPACE 1- REPEAT DROP ;
	HEAD	0
	.db	6
	.ascii	"SPACES"
SPACES:
	SJP	DOCOLON
SPCS1:
	.dw	DUP,QBRANCH,SPCS2
	.dw	SPACE,ONEMINUS,BRANCH,SPCS1
SPCS2:
	.dw	DROP,EXIT

;Z umin     u1 u2 -- u      unsigned minimum
;   2DUP U> IF SWAP THEN DROP ;
	HEAD	0
	.db	4
	.ascii	"UMIN"
UMIN:
	SJP	DOCOLON
	.dw	TWODUP,UGREATER,QBRANCH,UMIN1,SWOP
UMIN1:
	.dw	DROP,EXIT

;Z umax    u1 u2 -- u       unsigned maximum
;   2DUP U< IF SWAP THEN DROP ;
	HEAD	0
	.db	4
	.ascii	"UMAX"
UMAX:
	SJP	DOCOLON
	.dw	TWODUP,ULESS,QBRANCH,UMAX1,SWOP
UMAX1:
	.dw	DROP,EXIT

	.ifndef	PC1500		; PC-1500: ACCEPT is in camel58p.asm
;C ACCEPT  c-addr +n -- +n'  get line from term'l
;   OVER + 1- OVER      -- sa ea a
;   BEGIN KEY           -- sa ea a c
;   DUP 0D <> WHILE
;       DUP EMIT        -- sa ea a c
;       DUP 8 = IF  DROP 1-    >R OVER R> UMAX
;             ELSE  OVER C! 1+ OVER UMIN
;       THEN            -- sa ea a
;   REPEAT              -- sa ea a c
;   DROP NIP SWAP - ;
	HEAD	0
	.db	6
	.ascii	"ACCEPT"
ACCEPT:
	SJP	DOCOLON
	.dw	OVER,PLUS,ONEMINUS,OVER
ACC1:
	.dw	KEY,DUP,LIT,0xD,NOTEQUAL,QBRANCH,ACC5
	.dw	DUP,EMIT,DUP,LIT,8,EQUAL,QBRANCH,ACC3
	.dw	DROP,ONEMINUS,TOR,OVER,RFROM,UMAX
	.dw	BRANCH,ACC4
ACC3:
	.dw	OVER,CSTORE,ONEPLUS,OVER,UMIN
ACC4:
	.dw	BRANCH,ACC1
ACC5:
	.dw	DROP,NIP,SWOP,MINUS,EXIT
	.endif

	.ifndef	PC1500		; PC-1500: TYPE is in camel58p.asm
;C TYPE    c-addr +n --     type line to term'l
;   ?DUP IF
;     OVER + SWAP DO I C@ EMIT LOOP
;   ELSE DROP THEN ;
	HEAD	0
	.db	4
	.ascii	"TYPE"
TYPE:
	SJP	DOCOLON
	.dw	QDUP,QBRANCH,TYP4
	.dw	OVER,PLUS,SWOP,XDO
TYP3:
	.dw	II,CFETCH,EMIT,XLOOP,TYP3
	.dw	BRANCH,TYP5
TYP4:
	.dw	DROP
TYP5:
	.dw	EXIT

;Z (S")     -- c-addr u   run-time code for S"
;   R> COUNT 2DUP + ALIGNED >R  ;
	.endif

	HEAD	0
	.db	4
	.ascii	/(S")/
XSQUOTE:
	SJP	DOCOLON
	.dw	RFROM,COUNT,TWODUP,PLUS,ALIGNED,TOR
	.dw	EXIT

;C S"       --         compile in-line string
;   COMPILE (S")  [ HEX ]
;   22 WORD C@ 1+ ALIGNED ALLOT ; IMMEDIATE
	HEAD	1
	.db	2
	.ascii	/S"/
SQUOTE:
	SJP	DOCOLON
	.dw	QCOMP,LIT,XSQUOTE,COMMAXT
	.dw	LIT,0x22,WORD,CFETCH,ONEPLUS
	.dw	ALIGNED,ALLOT,EXIT

;C ."       --         compile string to print
;   POSTPONE S"  POSTPONE TYPE ; IMMEDIATE
	HEAD	1
	.db	2
	.ascii	/."/
DOTQUOTE:
	SJP	DOCOLON
	.dw	QCOMP,SQUOTE
	.dw	LIT,TYPE,COMMAXT
	.dw	EXIT

; NUMERIC OUTPUT ================================
; Numeric conversion is done l.s.digit first, so
; the output buffer is built backwards in memory.

; Some double-precision arithmetic operators are
; needed to implement ANSI numeric conversion.

;Z UD/MOD   ud1 u2 -- u3 ud4   32/16->32 divide
;   >R 0 R@ UM/MOD  ROT ROT R> UM/MOD ROT ;
	HEAD	0
	.db	6
	.ascii	"UD/MOD"
UDSLASHMOD:
	SJP	DOCOLON
	.dw	TOR,LIT,0,RFETCH,UMSLASHMOD,ROT,ROT
	.dw	RFROM,UMSLASHMOD,ROT,EXIT

;Z UD*      ud1 d2 -- ud3      32*16->32 multiply
;   DUP >R UM* DROP  SWAP R> UM* ROT + ;
	HEAD	0
	.db	3
	.ascii	"UD*"
UDSTAR:
	SJP	DOCOLON
	.dw	DUP,TOR,UMSTAR,DROP
	.dw	SWOP,RFROM,UMSTAR,ROT,PLUS,EXIT

;C HOLD  char --        add char to output string
;   -1 HP +!  HP @ C! ;
	HEAD	0
	.db	4
	.ascii	"HOLD"
HOLD:
	SJP	DOCOLON
	.dw	LIT,-1,HP,PLUSSTORE
	.dw	HP,FETCH,CSTORE,EXIT

;C <#    --             begin numeric conversion
;   PAD HP ! ;          (initialize Hold Pointer)
	HEAD	0
	.db	2
	.ascii	"<#"
LESSNUM:
	SJP	DOCOLON
	.dw	PAD,HP,STORE,EXIT

;Z >digit   n -- c      convert to 0..9A..Z
;   [ HEX ] DUP 9 > 7 AND + 30 + ;
	HEAD	0
	.db	6
	.ascii	">DIGIT"
TODIGIT:
	SJP	DOCOLON
	.dw	DUP,LIT,9,GREATER,LIT,7,LAND,PLUS
	.dw	LIT,0x30,PLUS,EXIT

;C #     ud1 -- ud2     convert 1 digit of output
;   BASE @ UD/MOD ROT >digit HOLD ;
	HEAD	0
	.db	1
	.ascii	"#"
NUM:
	SJP	DOCOLON
	.dw	BASE,FETCH,UDSLASHMOD,ROT,TODIGIT
	.dw	HOLD,EXIT

;C #S    ud1 -- ud2     convert remaining digits
;   BEGIN # 2DUP OR 0= UNTIL ;
	HEAD	0
	.db	2
	.ascii	"#S"
NUMS:
	SJP	DOCOLON
NUMS1:
	.dw	NUM,TWODUP,LOR,ZEROEQUAL,QBRANCH,NUMS1
	.dw	EXIT

;C #>    ud1 -- c-addr u    end conv., get string
;   2DROP HP @ PAD OVER - ;
	HEAD	0
	.db	2
	.ascii	"#>"
NUMGREATER:
	SJP	DOCOLON
	.dw	TWODROP,HP,FETCH,PAD,OVER,MINUS,EXIT

;C SIGN  n --           add minus sign if n<0
;   0< IF 2D HOLD THEN ;
	HEAD	0
	.db	4
	.ascii	"SIGN"
SIGN:
	SJP	DOCOLON
	.dw	ZEROLESS,QBRANCH,SIGN1,LIT,0x2D,HOLD
SIGN1:
	.dw	EXIT

;C U.    u --           display u unsigned
;   <# 0 #S #> TYPE SPACE ;
	HEAD	0
	.db	2
	.ascii	"U."
UDOT:
	SJP	DOCOLON
	.dw	QEMPTY,LESSNUM,LIT,0,NUMS,NUMGREATER,TYPE
	.dw	SPACE,EXIT

;C .     n --           display n signed
;   <# DUP ABS 0 #S ROT SIGN #> TYPE SPACE ;
	HEAD	0
	.db	1
	.ascii	"."
DOT:
	SJP	DOCOLON
	.dw	QEMPTY,LESSNUM,DUP,ABS,LIT,0,NUMS
	.dw	ROT,SIGN,NUMGREATER,TYPE,SPACE,EXIT

;C DECIMAL  --      set number base to decimal
;   10 BASE ! ;
	HEAD	0
	.db	7
	.ascii	"DECIMAL"
DECIMAL:
	SJP	DOCOLON
	.dw	LIT,10,BASE,STORE,EXIT

;X HEX     --       set number base to hex
;   16 BASE ! ;
	HEAD	0
	.db	3
	.ascii	"HEX"
HEX:
	SJP	DOCOLON
	.dw	LIT,16,BASE,STORE,EXIT

; DICTIONARY MANAGEMENT =========================

;C HERE    -- addr      returns dictionary ptr
;   DP @ ;
	HEAD	0
	.db	4
	.ascii	"HERE"
HERE:
	SJP	DOCOLON
	.dw	DP,FETCH,EXIT

;C ALLOT   n --         allocate n bytes in dict
;   DP +! ;
	HEAD	0
	.db	5
	.ascii	"ALLOT"
ALLOT:
	SJP	DOCOLON
	.dw	DP,PLUSSTORE,EXIT

; Note: , and C, are only valid for combined
; Code and Data spaces.

;C ,    x --           append cell to dict
;   HERE ! 1 CELLS ALLOT ;
	HEAD	0
	.db	1
	.ascii	","
COMMA:
	SJP	DOCOLON
	.dw	HERE,STORE,LIT,1,CELLS,ALLOT,EXIT

;C C,   char --        append char to dict
;   HERE C! 1 CHARS ALLOT ;
	HEAD	0
	.db	2
	.ascii	"C,"
CCOMMA:
	SJP	DOCOLON
	.dw	HERE,CSTORE,LIT,1,CHARS,ALLOT,EXIT

; INTERPRETER ===================================
; Note that NFA>LFA, NFA>CFA, IMMED?, and FIND
; are dependent on the structure of the Forth
; header.  This may be common across many CPUs,
; or it may be different.

;C SOURCE   -- adr n    current input buffer
;   'SOURCE 2@ ;        length is at lower adrs
	HEAD	0
	.db	6
	.ascii	"SOURCE"
SOURCE:
	SJP	DOCOLON
	.dw	TICKSOURCE,TWOFETCH,EXIT

;X /STRING  a u n -- a+n u-n   trim string
;   ROT OVER + ROT ROT - ;
	HEAD	0
	.db	7
	.ascii	"/STRING"
SLASHSTRING:
	SJP	DOCOLON
	.dw	ROT,OVER,PLUS,ROT,ROT,MINUS,EXIT

;Z >counted  src n dst --     copy to counted str
;   2DUP C! CHAR+ SWAP CMOVE ;
	HEAD	0
	.db	8
	.ascii	">COUNTED"
TOCOUNTED:
	SJP	DOCOLON
	.dw	TWODUP,CSTORE,CHARPLUS,SWOP,CMOVE,EXIT

;C WORD   char -- c-addr n   word delim'd by char
;   DUP  SOURCE >IN @ /STRING   -- c c adr n
;   DUP >R   ROT SKIP           -- c adr' n'
;   OVER >R  ROT SCAN           -- adr" n"
;   DUP IF CHAR- THEN        skip trailing delim.
;   R> R> ROT -   >IN +!        update >IN offset
;   TUCK -                      -- adr' N
;   HERE >counted               --
;   HERE                        -- a
;   BL OVER COUNT + C! ;    append trailing blank
	HEAD	0
	.db	4
	.ascii	"WORD"
WORD:
	SJP	DOCOLON
	.dw	DUP,SOURCE,TOIN,FETCH,SLASHSTRING
	.dw	DUP,TOR,ROT,SKIP
	.dw	OVER,TOR,ROT,SCAN
	.dw	DUP,QBRANCH,WORD1,ONEMINUS	; char-
WORD1:
	.dw	RFROM,RFROM,ROT,MINUS,TOIN,PLUSSTORE
	.dw	TUCK,MINUS
	.dw	HERE,TOCOUNTED,HERE
	.dw	BL,OVER,COUNT,PLUS,CSTORE,EXIT

;Z NFA>LFA   nfa -- lfa    name adr -> link field
;   3 - ;
	HEAD	0
	.db	7
	.ascii	"NFA>LFA"
NFATOLFA:
	SJP	DOCOLON
	.dw	LIT,3,MINUS,EXIT

;Z NFA>CFA   nfa -- cfa    name adr -> code field
;   COUNT 7F AND + ;       mask off 'smudge' bit
	HEAD	0
	.db	7
	.ascii	"NFA>CFA"
NFATOCFA:
	SJP	DOCOLON
	.dw	COUNT,LIT,0x7F,LAND,PLUS,EXIT

;Z IMMED?    nfa -- f      fetch immediate flag
;   1- C@ ;                     nonzero if immed
	HEAD	0
	.db	6
	.ascii	"IMMED?"
IMMEDQ:
	SJP	DOCOLON
	.dw	ONEMINUS,CFETCH,EXIT

;C FIND   c-addr -- c-addr 0   if not found
;C                  xt  1      if immediate
;C                  xt -1      if "normal"
;   LATEST @ BEGIN             -- a nfa
;       2DUP OVER C@ CHAR+     -- a nfa a nfa n+1
;       S=                     -- a nfa f
;       DUP IF
;           DROP
;           NFA>LFA @ DUP      -- a link link
;       THEN
;   0= UNTIL                   -- a nfa  OR  a 0
;   DUP IF
;       NIP DUP NFA>CFA        -- nfa xt
;       SWAP IMMED?            -- xt iflag
;       0= 1 OR                -- xt 1/-1
;   THEN ;
	HEAD	0
	.db	4
	.ascii	"FIND"
; LH5801 port: FIND is a CODE word with exactly the
; semantics of the high-level version above (which
; spent ~70k instructions per lookup).  As with S=,
; the count byte is compared too, so a word hidden
; by HIDE (smudge bit 7 of count set) never matches.
FIND:	PSH	Y
	PSH	U
	LDA	(U)		; c-addr -> FINDADR
	STA	(FINDADR)
	INC	U
	LDA	(U)
	STA	(FINDADR+1)
	REC			; X = LATEST @  (user var 14)
	LDA	(UPTR+1)
	ADI	A,#14
	STA	XL
	LDA	(UPTR)
	ADI	A,#0
	STA	XH
	LIN	X
	PSH	A
	LDA	(X)
	STA	XL
	POP	A
	STA	XH		; X = nfa
FIND1:	CPI	XH,#0		; end of the chain?
	BZR	FIND2
	CPI	XL,#0
	BZS	FIND9
FIND2:	LDA	(FINDADR)	; Y = c-addr
	STA	YH
	LDA	(FINDADR+1)
	STA	YL
	LDA	(Y)		; compare count+1 bytes
	STA	UL
	PSH	X
FIND3:	LIN	Y
	CIN
	BZR	FIND4		; mismatch
	LOP	.+2-FIND3	; manual: LOP i, i = distance back
	POP	X		; match: X = nfa
	BCH	FIND5
FIND4:	POP	X		; next: X = (nfa-3) @
	DEC	X
	DEC	X
	DEC	X
	LIN	X
	PSH	A
	LDA	(X)
	STA	XL
	POP	A
	STA	XH
	JMP	FIND1
FIND5:	DEC	X		; immediate flag -> YL
	LDA	(X)
	STA	YL
	INC	X
	LDA	(X)		; xt = nfa + (count & 7F) + 1
	ANI	A,#0x7F
	INC	A
	ADR	X
	POP	U		; xt replaces c-addr
	LDA	XH
	SIN	U
	LDA	XL
	STA	(U)
	DEC	U
	DEC	U		; push flag: 1 if immediate,
	DEC	U		;           -1 otherwise
	LDI	A,#0
	CPI	YL,#0
	BZR	FIND6
	LDI	A,#0xFF
	STA	(U)
	INC	U
	BCH	FIND7
FIND6:	STA	(U)
	INC	U
	LDI	A,#1
FIND7:	STA	(U)
	DEC	U
	POP	Y
	NEXT
FIND9:	POP	U		; not found: c-addr 0
	DEC	U
	LDI	A,#0
	SDE	U
	STA	(U)
	POP	Y
	NEXT
FINDADR: .dw	0		; c-addr being searched

;C LITERAL  x --        append numeric literal
;   STATE @ IF ['] LIT ,XT , THEN ; IMMEDIATE
; This tests STATE so that it can also be used
; interpretively.  (ANSI doesn't require this.)
	HEAD	1
	.db	7
	.ascii	"LITERAL"
LITERAL:
	SJP	DOCOLON
	.dw	STATE,FETCH,QBRANCH,LITER1
	.dw	LIT,LIT,COMMAXT,COMMA
LITER1:
	.dw	EXIT

;Z DIGIT?   c -- n -1   if c is a valid digit
;Z            -- x  0   otherwise
;   [ HEX ] DUP 39 > 100 AND +     silly looking
;   DUP 140 > 107 AND -   30 -     but it works!
;   DUP BASE @ U< ;
	HEAD	0
	.db	6
	.ascii	"DIGIT?"
DIGITQ:
	SJP	DOCOLON
	.dw	DUP,LIT,0x39,GREATER,LIT,0x100,LAND,PLUS
	.dw	DUP,LIT,0x140,GREATER,LIT,0x107,LAND
	.dw	MINUS,LIT,0x30,MINUS
	.dw	DUP,BASE,FETCH,ULESS,EXIT

;Z ?SIGN   adr n -- adr' n' f  get optional sign
;Z  advance adr/n if sign; return NZ if negative
;   OVER C@                 -- adr n c
;   2C - DUP ABS 1 = AND    -- +=-1, -=+1, else 0
;   DUP IF 1+               -- +=0, -=+2
;       >R 1 /STRING R>     -- adr' n' f
;   THEN ;
	HEAD	0
	.db	5
	.ascii	"?SIGN"
QSIGN:
	SJP	DOCOLON
	.dw	OVER,CFETCH,LIT,0x2C,MINUS,DUP,ABS
	.dw	LIT,1,EQUAL,LAND,DUP,QBRANCH,QSIGN1
	.dw	ONEPLUS,TOR,LIT,1,SLASHSTRING,RFROM
QSIGN1:
	.dw	EXIT

;C >NUMBER  ud adr u -- ud' adr' u'
;C                      convert string to number
;   BEGIN
;   DUP WHILE
;       OVER C@ DIGIT?
;       0= IF DROP EXIT THEN
;       >R 2SWAP BASE @ UD*
;       R> M+ 2SWAP
;       1 /STRING
;   REPEAT ;
	HEAD	0
	.db	7
	.ascii	">NUMBER"
TONUMBER:
	SJP	DOCOLON
TONUM1:
	.dw	DUP,QBRANCH,TONUM3
	.dw	OVER,CFETCH,DIGITQ
	.dw	ZEROEQUAL,QBRANCH,TONUM2,DROP,EXIT
TONUM2:
	.dw	TOR,TWOSWAP,BASE,FETCH,UDSTAR
	.dw	RFROM,MPLUS,TWOSWAP
	.dw	LIT,1,SLASHSTRING,BRANCH,TONUM1
TONUM3:
	.dw	EXIT

;Z ?NUMBER  c-addr -- n -1      string->number
;Z                 -- c-addr 0  if convert error
;   DUP  0 0 ROT COUNT      -- ca ud adr n
;   ?SIGN >R  >NUMBER       -- ca ud adr' n'
;   IF   R> 2DROP 2DROP 0   -- ca 0   (error)
;   ELSE 2DROP NIP R>
;       IF NEGATE THEN  -1  -- n -1   (ok)
;   THEN ;
	HEAD	0
	.db	7
	.ascii	"?NUMBER"
QNUMBER:
	SJP	DOCOLON
	.dw	DUP,LIT,0,DUP,ROT,COUNT
	.dw	QSIGN,TOR,TONUMBER,QBRANCH,QNUM1
	.dw	RFROM,TWODROP,TWODROP,LIT,0
	.dw	BRANCH,QNUM3
QNUM1:
	.dw	TWODROP,NIP,RFROM,QBRANCH,QNUM2,NEGATE
QNUM2:
	.dw	LIT,-1
QNUM3:
	.dw	EXIT

;Z ?COMP   --      error ERR-COMP if not compiling
;   STATE @ 0= ABORT" ERR-COMP" ;
; At the start of each word that only works in a
; definition (IF, DO, LOOP, ; ...), so that it is
; not run outside one.
	HEAD	0
	.db	5
	.ascii	"?COMP"
QCOMP:
	SJP	DOCOLON
	.dw	STATE,FETCH,ZEROEQUAL,XSQUOTE
	.db	8
	.ascii	"ERR-COMP"
	.dw	QABORT,EXIT

;Z ?STACK  --      error ERR-EMTY if the stack
;Z                 went below empty
;   DEPTH 0< ABORT" ERR-EMTY" ;
; INTERPRET runs it after each word.  The HOLD area
; is just past the empty end of the parameter stack,
; so a word that took too much only wrote there.
	HEAD	0
	.db	6
	.ascii	"?STACK"
QSTACK:
	SJP	DOCOLON
	.dw	DEPTH,ZEROLESS
QSTK1:	.dw	XSQUOTE
	.db	8
	.ascii	"ERR-EMTY"
	.dw	QABORT,EXIT

;Z ?EMPTY  --      error ERR-EMTY if the stack
;Z                 is empty
;   DEPTH 0= ABORT" ERR-EMTY" ;
; For words that print the top of the stack (. U.):
; check before, so that no garbage number shows.
QEMPTY:
	SJP	DOCOLON
	.dw	DEPTH,ZEROEQUAL,BRANCH,QSTK1

;Z INTERPRET    i*x c-addr u -- j*x
;Z                      interpret given buffer
; This is a common factor of EVALUATE and QUIT.
; ref. dpANS-6, 3.4 The Forth Text Interpreter
;   'SOURCE 2!  0 >IN !
;   BEGIN
;   BL WORD DUP C@ WHILE        -- textadr
;       FIND                    -- a 0/1/-1
;       ?DUP IF                 -- xt 1/-1
;           1+ STATE @ 0= OR    immed or interp?
;           IF EXECUTE ELSE ,XT THEN
;       ELSE                    -- textadr
;           ?NUMBER
;           IF POSTPONE LITERAL     converted ok
;           ELSE COUNT TYPE 3F EMIT CR ABORT  err
;           THEN
;       THEN
;   REPEAT DROP ;
	HEAD	0
	.db	9
	.ascii	"INTERPRET"
INTERPRET:
	SJP	DOCOLON
	.dw	TICKSOURCE,TWOSTORE,LIT,0,TOIN,STORE
INTER1:
	.dw	BL,WORD,DUP,CFETCH,QBRANCH,INTER9
	.dw	FIND,QDUP,QBRANCH,INTER4
	.dw	ONEPLUS,STATE,FETCH,ZEROEQUAL,LOR
	.dw	QBRANCH,INTER2
	.dw	EXECUTE,BRANCH,INTER3
INTER2:
	.dw	COMMAXT
INTER3:
	.dw	BRANCH,INTER8
INTER4:
	.dw	QNUMBER,QBRANCH,INTER5
	.dw	LITERAL,BRANCH,INTER6
INTER5:
	.dw	COUNT,TYPE,LIT,0x3F,EMIT,CR,ABORT
INTER6:
INTER8:
	.dw	QSTACK,BRANCH,INTER1
INTER9:
	.dw	DROP,EXIT

;C EVALUATE  i*x c-addr u -- j*x  interprt string
;   'SOURCE 2@ >R >R  >IN @ >R
;   INTERPRET
;   R> >IN !  R> R> 'SOURCE 2! ;
	HEAD	0
	.db	8
	.ascii	"EVALUATE"
EVALUATE:
	SJP	DOCOLON
	.dw	TICKSOURCE,TWOFETCH,TOR,TOR
	.dw	TOIN,FETCH,TOR,INTERPRET
	.dw	RFROM,TOIN,STORE,RFROM,RFROM
	.dw	TICKSOURCE,TWOSTORE,EXIT

;C QUIT     --    R: i*x --    interpret from kbd
;   L0 LP !  R0 RP!   0 STATE !
;   BEGIN
;       TIB DUP TIBSIZE ACCEPT  SPACE
;       INTERPRET
;       STATE @ 0= IF CR ." OK" THEN
;   AGAIN ;
	HEAD	0
	.db	4
	.ascii	"QUIT"
QUIT:
	SJP	DOCOLON
	.dw	L0,LP,STORE
	.dw	R0,RPSTORE,LIT,0,STATE,STORE
QUIT1:
	.dw	TIB,DUP,TIBSIZE,ACCEPT
	.ifdef	PC1500		; PC-1500: as the RUN mode of BASIC,
	.dw	INTERPRET	;  no "ok": ACCEPT shows the output
	.else			;  as a result, or the > prompt
	.dw	SPACE
	.dw	INTERPRET
	.dw	STATE,FETCH,ZEROEQUAL,QBRANCH,QUIT2
	.dw	CR,XSQUOTE
	.db	3
	.ascii	"ok "
	.dw	TYPE
QUIT2:
	.endif
	.dw	BRANCH,QUIT1

;C ABORT    i*x --   R: j*x --   clear stk & QUIT
;   S0 SP!  QUIT ;
	HEAD	0
	.db	5
	.ascii	"ABORT"
ABORT:
	SJP	DOCOLON
	.dw	S0,SPSTORE,QUIT	; QUIT never returns

;Z ?ABORT   f c-addr u --      abort & print msg
;   ROT IF TYPE ABORT THEN 2DROP ;
	HEAD	0
	.db	6
	.ascii	"?ABORT"
QABORT:
	SJP	DOCOLON
	.dw	ROT,QBRANCH,QABO1,TYPE,ABORT
QABO1:
	.dw	TWODROP,EXIT

;C ABORT"  i*x 0  -- i*x   R: j*x -- j*x  x1=0
;C         i*x x1 --       R: j*x --      x1<>0
;   POSTPONE S" POSTPONE ?ABORT ; IMMEDIATE
	HEAD	1
	.db	6
	.ascii	/ABORT"/
ABORTQUOTE:
	SJP	DOCOLON
	.dw	QCOMP,SQUOTE
	.dw	LIT,QABORT,COMMAXT
	.dw	EXIT

;C '    -- xt           find word in dictionary
;   BL WORD FIND
;   0= ABORT" ?" ;
;    head TICK,1,',docolon
	HEAD	0		; hand-expanded header
	.db	1,0x27	; tick character
TICK:
	SJP	DOCOLON
	.dw	BL,WORD,FIND,ZEROEQUAL,XSQUOTE
	.db	1
	.ascii	"?"
	.dw	QABORT,EXIT

;C CHAR   -- char           parse ASCII character
;   BL WORD 1+ C@ ;
	HEAD	0
	.db	4
	.ascii	"CHAR"
CHAR:
	SJP	DOCOLON
	.dw	BL,WORD,ONEPLUS,CFETCH,EXIT

;C [CHAR]   --          compile character literal
;   CHAR  ['] LIT ,XT  , ; IMMEDIATE
	HEAD	1
	.db	6
	.ascii	"[CHAR]"
BRACCHAR:
	SJP	DOCOLON
	.dw	QCOMP,CHAR
	.dw	LIT,LIT,COMMAXT
	.dw	COMMA,EXIT

;C (    --                     skip input until )
;   [ HEX ] 29 WORD DROP ; IMMEDIATE
	HEAD	1
	.db	1
	.ascii	"("
PAREN:
	SJP	DOCOLON
	.dw	LIT,0x29,WORD,DROP,EXIT

; COMPILER ======================================

;C CREATE   --      create an empty definition
;   LATEST @ , 0 C,         link & immed field
;   HERE LATEST !           new "latest" link
;   BL WORD C@ 1+ ALLOT         name field
;   docreate ,CF                code field
	HEAD	0
	.db	6
	.ascii	"CREATE"
CREATE:
	SJP	DOCOLON
	.dw	LATEST,FETCH,COMMA,LIT,0,CCOMMA
	.dw	HERE,LATEST,STORE
	.dw	BL,WORD,CFETCH,ONEPLUS,ALLOT
	.dw	LIT,DOCREATE,COMMACF,EXIT

;Z (DOES>)  --      run-time action of DOES>
;   R>              adrs of headless DOES> def'n
;   LATEST @ NFA>CFA    code field to fix up
;   !CF ;
	HEAD	0
	.db	7
	.ascii	"(DOES>)"
XDOES:
	SJP	DOCOLON
	.dw	RFROM,LATEST,FETCH,NFATOCFA,STORECF
	.dw	EXIT

;C DOES>    --      change action of latest def'n
;   COMPILE (DOES>)
;   dodoes ,CF ; IMMEDIATE
	HEAD	1
	.db	5
	.ascii	"DOES>"
DOES:
	SJP	DOCOLON
	.dw	QCOMP,LIT,XDOES,COMMAXT
	.dw	LIT,DODOES,COMMACF,EXIT

;C RECURSE  --      recurse current definition
;   LATEST @ NFA>CFA ,XT ; IMMEDIATE
	HEAD	1
	.db	7
	.ascii	"RECURSE"
RECURSE:
	SJP	DOCOLON
	.dw	QCOMP,LATEST,FETCH,NFATOCFA,COMMAXT,EXIT

;C [        --      enter interpretive state
;   0 STATE ! ; IMMEDIATE
	HEAD	1
	.db	1
	.ascii	"["
LEFTBRACKET:
	SJP	DOCOLON
	.dw	LIT,0,STATE,STORE,EXIT

;C ]        --      enter compiling state
;   -1 STATE ! ;
	HEAD	0
	.db	1
	.ascii	"]"
RIGHTBRACKET:
	SJP	DOCOLON
	.dw	LIT,-1,STATE,STORE,EXIT

;Z HIDE     --      "hide" latest definition
;   LATEST @ DUP C@ 80 OR SWAP C! ;
	HEAD	0
	.db	4
	.ascii	"HIDE"
HIDE:
	SJP	DOCOLON
	.dw	LATEST,FETCH,DUP,CFETCH,LIT,0x80,LOR
	.dw	SWOP,CSTORE,EXIT

;Z REVEAL   --      "reveal" latest definition
;   LATEST @ DUP C@ 7F AND SWAP C! ;
	HEAD	0
	.db	6
	.ascii	"REVEAL"
REVEAL:
	SJP	DOCOLON
	.dw	LATEST,FETCH,DUP,CFETCH,LIT,0x7F,LAND
	.dw	SWOP,CSTORE,EXIT

;C IMMEDIATE   --   make last def'n immediate
;   1 LATEST @ 1- C! ;   set immediate flag
	HEAD	0
	.db	9
	.ascii	"IMMEDIATE"
IMMEDIATE:
	SJP	DOCOLON
	.dw	LIT,1,LATEST,FETCH,ONEMINUS,CSTORE
	.dw	EXIT

;C :        --      begin a colon definition
;   CREATE HIDE ] !COLON ;
	HEAD	0
	.db	1
	.ascii	":"
COLON:
	SJP	DOCOLON	; code fwd ref explicitly
	.dw	CREATE,HIDE,RIGHTBRACKET,STORCOLON
	.dw	EXIT

;C ;
;   REVEAL  ,EXIT
;   POSTPONE [  ; IMMEDIATE
	HEAD	1
	.db	1
	.ascii	";"
SEMICOLON:
	SJP	DOCOLON
	.dw	QCOMP,REVEAL,CEXIT
	.dw	LEFTBRACKET,EXIT

;C [']  --         find word & compile as literal
;   '  ['] LIT ,XT  , ; IMMEDIATE
; When encountered in a colon definition, the
; phrase  ['] xxx  will cause   LIT,xxt  to be
; compiled into the colon definition (where
; (where xxt is the execution token of word xxx).
; When the colon definition executes, xxt will
; be put on the stack.  (All xt's are one cell.)
;    immed BRACTICK,3,['],docolon
	HEAD	1		; hand-expanded header
	.db	3,0x5B,0x27,0x5D	; tick character
BRACTICK:
	SJP	DOCOLON
	.dw	QCOMP,TICK	; get xt of 'xxx'
	.dw	LIT,LIT,COMMAXT	; append LIT action
	.dw	COMMA,EXIT	; append xt literal

;C POSTPONE  --   postpone compile action of word
;   BL WORD FIND
;   DUP 0= ABORT" ?"
;   0< IF   -- xt  non immed: add code to current
;                  def'n to compile xt later.
;       ['] LIT ,XT  ,      add "LIT,xt,COMMAXT"
;       ['] ,XT ,XT         to current definition
;   ELSE  ,XT      immed: compile into cur. def'n
;   THEN ; IMMEDIATE
	HEAD	1
	.db	8
	.ascii	"POSTPONE"
POSTPONE:
	SJP	DOCOLON
	.dw	QCOMP,BL,WORD,FIND,DUP,ZEROEQUAL,XSQUOTE
	.db	1
	.ascii	"?"
	.dw	QABORT,ZEROLESS,QBRANCH,POST1
	.dw	LIT,LIT,COMMAXT,COMMA
	.dw	LIT,COMMAXT,COMMAXT,BRANCH,POST2
POST1:
	.dw	COMMAXT
POST2:
	.dw	EXIT

;Z COMPILE   --   append inline execution token
;   R> DUP CELL+ >R @ ,XT ;
; The phrase ['] xxx ,XT appears so often that
; this word was created to combine the actions
; of LIT and ,XT.  It takes an inline literal
; execution token and appends it to the dict.
;    head COMPILE,7,COMPILE,docolon
;        DW RFROM,DUP,CELLPLUS,TOR
;        DW FETCH,COMMAXT,EXIT
; N.B.: not used in the current implementation

; CONTROL STRUCTURES ============================

;C IF       -- adrs    conditional forward branch
;   ['] qbranch ,BRANCH  HERE DUP ,DEST ;
;   IMMEDIATE
	HEAD	1
	.db	2
	.ascii	"IF"
IF:
	SJP	DOCOLON
	.dw	QCOMP,LIT,QBRANCH,COMMABRANCH
	.dw	HERE,DUP,COMMADEST,EXIT

;C THEN     adrs --        resolve forward branch
;   HERE SWAP !DEST ; IMMEDIATE
	HEAD	1
	.db	4
	.ascii	"THEN"
THEN:
	SJP	DOCOLON
	.dw	QCOMP,HERE,SWOP,STOREDEST,EXIT

;C ELSE     adrs1 -- adrs2    branch for IF..ELSE
;   ['] branch ,BRANCH  HERE DUP ,DEST
;   SWAP  POSTPONE THEN ; IMMEDIATE
	HEAD	1
	.db	4
	.ascii	"ELSE"
ELSE:
	SJP	DOCOLON
	.dw	QCOMP,LIT,BRANCH,COMMABRANCH
	.dw	HERE,DUP,COMMADEST
	.dw	SWOP,THEN,EXIT

;C BEGIN    -- adrs        target for bwd. branch
;   HERE ; IMMEDIATE
	HEAD	1
	.db	5
	.ascii	"BEGIN"
BEGIN:
	SJP	DOCOLON
	.dw	QCOMP,HERE,EXIT

;C UNTIL    adrs --   conditional backward branch
;   ['] qbranch ,BRANCH  ,DEST ; IMMEDIATE
;   conditional backward branch
	HEAD	1
	.db	5
	.ascii	"UNTIL"
UNTIL:
	SJP	DOCOLON
	.dw	QCOMP,LIT,QBRANCH,COMMABRANCH
	.dw	COMMADEST,EXIT

;X AGAIN    adrs --      uncond'l backward branch
;   ['] branch ,BRANCH  ,DEST ; IMMEDIATE
;   unconditional backward branch
	HEAD	1
	.db	5
	.ascii	"AGAIN"
AGAIN:
	SJP	DOCOLON
	.dw	QCOMP,LIT,BRANCH,COMMABRANCH
	.dw	COMMADEST,EXIT

;C WHILE    -- adrs         branch for WHILE loop
;   POSTPONE IF SWAP ; IMMEDIATE
; LH5801 port: v1.2 had  POSTPONE IF  and REPEAT
; did the SWAP, which breaks BEGIN with several
; WHILEs (ANS: WHILE = IF 1 CS-ROLL).
	HEAD	1
	.db	5
	.ascii	"WHILE"
WHILE:
	SJP	DOCOLON
	.dw	QCOMP,IF,SWOP,EXIT

;C REPEAT   adrs1 adrs2 --     resolve WHILE loop
;   POSTPONE AGAIN POSTPONE THEN ; IMMEDIATE
;   (LH5801 port: the SWAP moved into WHILE)
	HEAD	1
	.db	6
	.ascii	"REPEAT"
REPEAT:
	SJP	DOCOLON
	.dw	QCOMP,AGAIN,THEN,EXIT

;Z >L   x --   L: -- x        move to leave stack
;   CELL LP +!  LP @ ! ;      (L stack grows up)
	HEAD	0
	.db	2
	.ascii	">L"
TOL:
	SJP	DOCOLON
	.dw	CELL,LP,PLUSSTORE,LP,FETCH,STORE,EXIT

;Z L>   -- x   L: x --      move from leave stack
;   LP @ @  CELL NEGATE LP +! ;
	HEAD	0
	.db	2
	.ascii	"L>"
LFROM:
	SJP	DOCOLON
	.dw	LP,FETCH,FETCH
	.dw	CELL,NEGATE,LP,PLUSSTORE,EXIT

;C DO       -- adrs   L: -- 0
;   ['] xdo ,XT   HERE     target for bwd branch
;   0 >L ; IMMEDIATE           marker for LEAVEs
	HEAD	1
	.db	2
	.ascii	"DO"
DO:
	SJP	DOCOLON
	.dw	QCOMP,LIT,XDO,COMMAXT,HERE
	.dw	LIT,0,TOL,EXIT

;Z ENDLOOP   adrs xt --   L: 0 a1 a2 .. aN --
;   ,BRANCH  ,DEST                backward loop
;   BEGIN L> ?DUP WHILE POSTPONE THEN REPEAT ;
;                                 resolve LEAVEs
; This is a common factor of LOOP and +LOOP.
	HEAD	0
	.db	7
	.ascii	"ENDLOOP"
ENDLOOP:
	SJP	DOCOLON
	.dw	COMMABRANCH,COMMADEST
LOOP1:
	.dw	LFROM,QDUP,QBRANCH,LOOP2
	.dw	THEN,BRANCH,LOOP1
LOOP2:
	.dw	EXIT

;C LOOP    adrs --   L: 0 a1 a2 .. aN --
;   ['] xloop ENDLOOP ;  IMMEDIATE
	HEAD	1
	.db	4
	.ascii	"LOOP"
LOOP:
	SJP	DOCOLON
	.dw	QCOMP,LIT,XLOOP,ENDLOOP,EXIT

;C +LOOP   adrs --   L: 0 a1 a2 .. aN --
;   ['] xplusloop ENDLOOP ;  IMMEDIATE
	HEAD	1
	.db	5
	.ascii	"+LOOP"
PLUSLOOP:
	SJP	DOCOLON
	.dw	QCOMP,LIT,XPLUSLOOP,ENDLOOP,EXIT

;C LEAVE    --    L: -- adrs
;   ['] UNLOOP ,XT
;   ['] branch ,BRANCH   HERE DUP ,DEST  >L
;   ; IMMEDIATE      unconditional forward branch
	HEAD	1
	.db	5
	.ascii	"LEAVE"
LEAVE:
	SJP	DOCOLON
	.dw	QCOMP,LIT,UNLOOP,COMMAXT
	.dw	LIT,BRANCH,COMMABRANCH
	.dw	HERE,DUP,COMMADEST,TOL,EXIT

; OTHER OPERATIONS ==============================

;X WITHIN   n1|u1 n2|u2 n3|u3 -- f   n2<=n1<n3?
;  OVER - >R - R> U< ;          per ANS document
	HEAD	0
	.db	6
	.ascii	"WITHIN"
WITHIN:
	SJP	DOCOLON
	.dw	OVER,MINUS,TOR,MINUS,RFROM,ULESS,EXIT

;C MOVE    addr1 addr2 u --     smart move
;             VERSION FOR 1 ADDRESS UNIT = 1 CHAR
;  >R 2DUP SWAP DUP R@ +     -- ... dst src src+n
;  WITHIN IF  R> CMOVE>        src <= dst < src+n
;       ELSE  R> CMOVE  THEN ;          otherwise
	HEAD	0
	.db	4
	.ascii	"MOVE"
MOVE:
	SJP	DOCOLON
	.dw	TOR,TWODUP,SWOP,DUP,RFETCH,PLUS
	.dw	WITHIN,QBRANCH,MOVE1
	.dw	RFROM,CMOVEUP,BRANCH,MOVE2
MOVE1:
	.dw	RFROM,CMOVE
MOVE2:
	.dw	EXIT

;C DEPTH    -- +n        number of items on stack
;   SP@ S0 SWAP - 2/ ;   16-BIT VERSION!
	HEAD	0
	.db	5
	.ascii	"DEPTH"
DEPTH:
	SJP	DOCOLON
	.dw	SPFETCH,S0,SWOP,MINUS,TWOSLASH,EXIT

;C ENVIRONMENT?  c-addr u -- false   system query
;                         -- i*x true
;   2DROP 0 ;       the minimal definition!
	HEAD	0
	.db	12
	.ascii	"ENVIRONMENT?"
ENVIRONMENTQ:
	SJP	DOCOLON
	.dw	TWODROP,LIT,0,EXIT

; UTILITY WORDS AND STARTUP =====================

;X WORDS    --          list all words in dict.
;   LATEST @ BEGIN
;       DUP COUNT TYPE SPACE
;       NFA>LFA @
;   DUP 0= UNTIL
;   DROP ;
	HEAD	0
	.db	5
	.ascii	"WORDS"
WORDS:
	SJP	DOCOLON
	.dw	LATEST,FETCH
WDS1:
	.dw	DUP,COUNT,TYPE,SPACE,NFATOLFA,FETCH
	.dw	DUP,ZEROEQUAL,QBRANCH,WDS1
	.dw	DROP,EXIT

;X .S      --           print stack contents
;   SP@ S0 - IF
;       SP@ S0 2 - DO I @ U. -2 +LOOP
;   THEN ;
	HEAD	0
	.db	2
	.ascii	".S"
DOTS:
	SJP	DOCOLON
	.dw	SPFETCH,S0,MINUS,QBRANCH,DOTS2
	.dw	SPFETCH,S0,LIT,2,MINUS,XDO
DOTS1:
	.dw	II,FETCH,UDOT,LIT,-2,XPLUSLOOP,DOTS1
DOTS2:
	.dw	EXIT

;Z COLD     --      cold start Forth system
;   UINIT U0 #INIT CMOVE      init user area
;   ." LH5801 CamelForth etc."
;   ABORT ;
	HEAD	0
	.db	4
	.ascii	"COLD"
COLD:
	SJP	DOCOLON
	.dw	UINIT,U0,NINIT,CMOVE
	.dw	XSQUOTE
	.ifdef	PC1500		; 26-character LCD
	.db	21
	.ascii	"CamelForth/5801 v1.2"
	.else
	.db	30
	.ascii	"LH5801 CamelForth v1.2 (2026)"
	.endif
	.db	0xA
	.dw	TYPE
	.ifdef	AUTOLOAD	; source text at AUTOLOAD?
	.dw	LIT,AUTOLOAD,FETCH,QDUP,QBRANCH,COLD1
	.dw	LIT,AUTOLOAD+2,SWOP,EVALLINES
COLD1:
	.endif
	.dw	ABORT		; ABORT never returns

	.ifdef	AUTOLOAD
;Z EVAL-LINES  i*x c-addr u -- j*x   interpret text
;   one line at a time (each line ends with LF,
;   the last one too, so that \ ends at the line).
;   The rest of the text is kept on the return
;   stack, so each line starts with the data stack
;   it had before EVAL-LINES.
;   BEGIN DUP WHILE
;     OVER DUP BEGIN DUP C@ 0A <> WHILE 1+ REPEAT
;     OVER -                     -- a n a len
;     ROT OVER 1+ - >R           -- a a len   R: n'
;     ROT OVER + 1+ >R           -- a len     R: n' a'
;     EVALUATE R> R>             -- a' n'
;   REPEAT 2DROP ;
; AUTOLOAD holds the length (a cell), then the
; text: COLD interprets it when the length is not 0.
	HEAD	0
	.db	10
	.ascii	"EVAL-LINES"
EVALLINES:
	SJP	DOCOLON
EVL1:	.dw	DUP,QBRANCH,EVL9
	.dw	OVER,DUP
EVL2:	.dw	DUP,CFETCH,LIT,0x0A,NOTEQUAL,QBRANCH,EVL3
	.dw	ONEPLUS,BRANCH,EVL2
EVL3:	.dw	OVER,MINUS
	.dw	ROT,OVER,ONEPLUS,MINUS,TOR
	.dw	ROT,OVER,PLUS,ONEPLUS,TOR
	.dw	EVALUATE,RFROM,RFROM
	.dw	BRANCH,EVL1
EVL9:	.dw	TWODROP,EXIT
	.endif

