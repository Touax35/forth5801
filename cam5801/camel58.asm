; SPDX-License-Identifier: GPL-3.0-or-later
; Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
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
;
; ===============================================
; CAMEL58.ASM: Code Primitives
;   Source code is for sdaslh5801 (ASxxxx), strict
;   Sharp-manual LH5801 instruction set (.lh5801).
;   Forth words are documented as follows:
;x   NAME     stack -- stack    description
;   where x=C for ANS Forth Core words, X for ANS
;   Extensions, Z for internal or private words.
;
; Direct-Threaded Forth model for the LH5801
; 16 bit cell, 8 bit char, 8 bit (byte) adrs unit
; Cells are BIG-ENDIAN (hi byte at the lower address),
; like .dw, JMP/SJP operands and PSH/POP of the CPU.
;
;    LH5801 Y  = IP   Interpreter Pointer
;           X  = W    working register (STX P is the
;                     only computed jump of the CPU)
;           U  = PSP  Param Stack Pointer.  Points at the
;                     high byte of the top of stack (TOS
;                     lives in memory), grows down.
;           S  = RSP  Return Stack Pointer (hardware
;                     stack; S = next free byte, so the
;                     top cell is at S+1,S+2).
;           uptr      User area Pointer, a RAM cell
;           A         temporary
;
; Code words may use X and A freely.  They may use
; Y and U as scratch only after PSH Y / PSH U, and
; must restore them before NEXT.
;
; Revision history:
;   2026  LH5801 port of the Z80 v1.2 source
; ===============================================

	.lh5801
	.title	CamelForth/5801

; MACHINE CONFIGURATION =========================
; EM = end of RAM used by Forth (see memory map)
; SIF = ucsim simulator interface cell

	.ifndef	EM
EM	=	0x8000
	.endif
	.ifndef	KORG
KORG	=	0x1000
	.endif
	.ifndef	SIF
SIF	=	0x8000
	.endif

DOCODE	=	0	; flag to indicate CODE words
link	=	0	; link to previous Forth word

; HEAD flag  -- start a Forth header
;   link field, immediate flag, then the caller
;   writes  .db len  and  .ascii /name/  and the
;   label of the code field.
	.macro	HEAD	f
	.dw	link
	.db	f
link	=	.
	.endm

; NEXT -- fetch the next xt at IP, jump to it (6 bytes)
	.macro	NEXT
	LIN	Y
	STA	XH
	LIN	Y
	STA	XL
	STX	P
	.endm

; POPX -- pop the top of stack into X
	.macro	POPX
	LIN	U
	STA	XH
	LIN	U
	STA	XL
	.endm

; PUSHX -- push X onto the parameter stack
	.macro	PUSHX
	DEC	U
	LDA	XL
	SDE	U
	LDA	XH
	STA	(U)
	.endm

	.area	FORTH (ABS)
	.org	KORG

; RESET =========================================
; Memory map:
;   KORG        Forth kernel, then dictionary
;   EM-280h     Terminal Input Buffer, 128 bytes
;   EM-200h     User area, 128 bytes
;   EM-180h     Parameter stack, 128B, grows down
;   EM-100h     HOLD area, 40 bytes, grows down
;   EM-0D8h     PAD buffer, 88 bytes
;   EM-80h      Leave stack grows up,
;               Return stack grows down from EM
;   EM          End of RAM
; See also the definitions of U0, S0, and R0
; in the "system variables & constants" area.

RESET:
	.ifdef	PC1500
	LDX	S		; started by CALL from BASIC:
	LDA	XH		;  keep S for BYE
	STA	(ENTRYS)
	LDA	XL
	STA	(ENTRYS+1)
	SJP	BASSAVE		;  and the BASIC state
	.endif
	LDI	S,#EM-1		; return stack: S = next free
	LDI	UH,#>(EM-0x100)	; parameter stack empty
	LDI	UL,#<(EM-0x100)
	LDI	A,#>(EM-0x200)	; user area
	STA	(UPTR)
	LDI	A,#<(EM-0x200)
	STA	(UPTR+1)
	.ifdef	TESTMAIN
	JMP	TESTMAIN
	.else
	JMP	COLD		; enter top-level Forth word
	.endif

UPTR:	.dw	0		; user area pointer

; INTERPRETER LOGIC =============================
; See also "defining words" at end of this file

;C EXIT     --      exit a colon definition
	HEAD	0
	.db	4
	.ascii	"EXIT"
EXIT:	POP	Y		; pop old IP from ret stk
	NEXT

;Z lit      -- x    fetch inline literal to stack
; This is the primtive compiled by LITERAL.
	HEAD	0
	.db	3
	.ascii	"lit"
LIT:	DEC	U		; make room for new TOS
	DEC	U
	LIN	Y		; copy cell at IP, advancing IP
	SIN	U
	LIN	Y
	STA	(U)
	DEC	U
	NEXT

;C EXECUTE   i*x xt -- j*x   execute Forth word
;C                           at 'xt'
	HEAD	0
	.db	7
	.ascii	"EXECUTE"
EXECUTE:
	POPX			; address of word -> X
	STX	P		; go do Forth word

; DEFINING WORDS ================================

; ENTER, a.k.a. DOCOLON, entered by SJP DOCOLON
; to enter a new high-level thread (colon def'n.)
; SJP has pushed the parameter field address.
; (internal code fragment, not a Forth word)
DOCOLON:
ENTER:	POP	X		; param field adrs -> X
	PSH	Y		; push old IP on ret stack
	STX	Y		; pfa -> IP
	NEXT

;C VARIABLE   --      define a Forth variable
;   CREATE 1 CELLS ALLOT ;
; Action of RAM variable is identical to CREATE,
; so we don't need a DOES> clause to change it.
	HEAD	0
	.db	8
	.ascii	"VARIABLE"
VARIABLE:
	SJP	DOCOLON
	.dw	CREATE,LIT,1,CELLS,ALLOT,EXIT
; DOVAR, code action of VARIABLE, entered by SJP
; DOCREATE, code action of newly created words
DOCREATE:
DOVAR:	; -- a-addr
	POP	X		; parameter field address
	PUSHX
	NEXT

;C CONSTANT   n --      define a Forth constant
;   CREATE , DOES> (machine code fragment)
	HEAD	0
	.db	8
	.ascii	"CONSTANT"
CONSTANT:
	SJP	DOCOLON
	.dw	CREATE,COMMA,XDOES
; DOCON, code action of CONSTANT,
; entered by SJP DOCON
DOCON:	; -- x
	POP	X		; parameter field address
	DEC	U
	DEC	U
	LIN	X		; copy parameter field -> TOS
	SIN	U
	LDA	(X)
	STA	(U)
	DEC	U
	NEXT

;Z USER     n --        define user variable 'n'
;   CREATE , DOES> (machine code fragment)
	HEAD	0
	.db	4
	.ascii	"USER"
USER:	SJP	DOCOLON
	.dw	CREATE,COMMA,XDOES
; DOUSER, code action of USER,
; entered by SJP DOUSER
DOUSER:	; -- a-addr
	POP	X		; parameter field address
	INC	X
	LDA	(X)		; offset lo
	REC
	ADC	(UPTR+1)	;  + user base lo
	DEC	U
	SDE	U
	DEC	X
	LDA	(X)		; offset hi
	ADC	(UPTR)		;  + user base hi + carry
	STA	(U)
	NEXT

; DODOES, code action of DOES> clause
; entered by        SJP fragment
;                   parameter field
;                       ...
;        fragment:  SJP DODOES
;                   high-level thread
; Enters high-level thread with address of
; parameter field on top of stack.
; (internal code fragment, not a Forth word)
DODOES:	; -- a-addr
	POP	X		; adrs of new thread
	DEC	U		; adrs of parameter field
	DEC	U		;   -> new TOS
	POP	A
	SIN	U
	POP	A
	STA	(U)
	DEC	U
	PSH	Y		; push old IP on ret stk
	STX	Y		; new thread -> IP
	NEXT

; TERMINAL I/O ==================================
	.ifdef	PC1500
	.include "camel58p.asm"	; PC-1500 keyboard + LCD (ROM)
	.else
	.include "camel58i.asm"	; ucsim simif
	.endif

; STACK OPERATIONS ==============================

;C DUP      x -- x x      duplicate top of stack
	HEAD	0
	.db	3
	.ascii	"DUP"
DUP:	LDX	U
PUSHTOS:			; push copy of cell at X
	DEC	U
	DEC	U
	LIN	X
	SIN	U
	LDA	(X)
	STA	(U)
	DEC	U
	NEXT

;C ?DUP     x -- 0 | x x    DUP if nonzero
	HEAD	0
	.db	4
	.ascii	"?DUP"
QDUP:	LDX	U
	LIN	X
	ORA	(X)
	DEC	X
	BZR	PUSHTOS
	NEXT

;C DROP     x --          drop top of stack
	HEAD	0
	.db	4
	.ascii	"DROP"
DROP:	INC	U
	INC	U
	NEXT

;C SWAP     x1 x2 -- x2 x1    swap top two items
	HEAD	0
	.db	4
	.ascii	"SWAP"
SWOP:	LDX	U		; X -> x1, U -> x2
	INC	X
	INC	X
SWAPXU:				; swap cells at (X) and (U)
	LDA	(U)		; hi bytes
	PSH	A
	LDA	(X)
	SIN	U
	POP	A
	SIN	X
	LDA	(U)		; lo bytes
	PSH	A
	LDA	(X)
	STA	(U)
	POP	A
	STA	(X)
	DEC	U
	NEXT

;C OVER    x1 x2 -- x1 x2 x1   per stack diagram
	HEAD	0
	.db	4
	.ascii	"OVER"
OVER:	LDX	U
	INC	X
	INC	X
	BCH	PUSHTOS

;C ROT    x1 x2 x3 -- x2 x3 x1  per stack diagram
	HEAD	0
	.db	3
	.ascii	"ROT"
ROT:	PSH	Y
	POPX			; x3
	PSH	X
	POPX			; x2
	LIN	U		; x1 -> Y
	STA	YH
	LIN	U
	STA	YL
	PUSHX			; x2
	POP	X
	PUSHX			; x3
	DEC	U		; x1
	LDA	YL
	SDE	U
	LDA	YH
	STA	(U)
	POP	Y
	NEXT

;X NIP    x1 x2 -- x2           per stack diagram
	HEAD	0
	.db	3
	.ascii	"NIP"
NIP:	SJP	DOCOLON
	.dw	SWOP,DROP,EXIT

;X TUCK   x1 x2 -- x2 x1 x2     per stack diagram
	HEAD	0
	.db	4
	.ascii	"TUCK"
TUCK:	SJP	DOCOLON
	.dw	SWOP,OVER,EXIT

;C >R    x --   R: -- x   push to return stack
	HEAD	0
	.db	2
	.ascii	">R"
TOR:	POPX
	PSH	X
	NEXT

;C R>    -- x    R: x --   pop from return stack
	HEAD	0
	.db	2
	.ascii	"R>"
RFROM:	POP	X
	PUSHX
	NEXT

;C R@    -- x     R: x -- x   fetch from rtn stk
	HEAD	0
	.db	2
	.ascii	"R@"
RFETCH:	LDX	S
	INC	X
	BCH	PUSHTOS

;Z SP@  -- a-addr       get data stack pointer
	HEAD	0
	.db	3
	.ascii	"SP@"
SPFETCH:
	LDX	U
	PUSHX
	NEXT

;Z SP!  a-addr --       set data stack pointer
	HEAD	0
	.db	3
	.ascii	"SP!"
SPSTORE:
	POPX
	STX	U
	NEXT

;Z RP@  -- a-addr       get return stack pointer
	HEAD	0
	.db	3
	.ascii	"RP@"
RPFETCH:
	LDX	S
	INC	X		; S+1 = address of top cell
	PUSHX
	NEXT

;Z RP!  a-addr --       set return stack pointer
	HEAD	0
	.db	3
	.ascii	"RP!"
RPSTORE:
	POPX
	DEC	X
	STX	S
	NEXT

; MEMORY AND I/O OPERATIONS =====================

;C !        x a-addr --   store cell in memory
	HEAD	0
	.db	1
	.ascii	"!"
STORE:	POPX			; address in X
	LIN	U
	SIN	X
	LIN	U
	STA	(X)
	NEXT

;C C!      char c-addr --    store char in memory
	HEAD	0
	.db	2
	.ascii	"C!"
CSTORE:	POPX
	INC	U
	LIN	U
	STA	(X)
	NEXT

;C @       a-addr -- x   fetch cell from memory
	HEAD	0
	.db	1
	.ascii	"@"
FETCH:	LDX	U		; X -> TOS
	LIN	X
	PSH	A
	LDA	(X)
	STA	XL
	POP	A
	STA	XH		; X = address
	LIN	X
	SIN	U
	LDA	(X)
	STA	(U)
	DEC	U
	NEXT

;C C@     c-addr -- char   fetch char from memory
	HEAD	0
	.db	2
	.ascii	"C@"
CFETCH:	LIN	U
	STA	XH
	LDA	(U)
	STA	XL
	LDA	(X)
	STA	(U)
	DEC	U
	LDI	A,#0
	STA	(U)
	NEXT

;Z PC!     char c-addr --    output char to port
;  LH5801: "port" = byte in memory bank ME1
	HEAD	0
	.db	3
	.ascii	"PC!"
PCSTORE:
	POPX
	INC	U
	LIN	U
	STA	#(X)
	NEXT

;Z PC@     c-addr -- char   input char from port
;  LH5801: "port" = byte in memory bank ME1
	HEAD	0
	.db	3
	.ascii	"PC@"
PCFETCH:
	LIN	U
	STA	XH
	LDA	(U)
	STA	XL
	LDA	#(X)
	STA	(U)
	DEC	U
	LDI	A,#0
	STA	(U)
	NEXT

; ARITHMETIC AND LOGICAL OPERATIONS =============

;C +       n1/u1 n2/u2 -- n3/u3     add n1+n2
	HEAD	0
	.db	1
	.ascii	"+"
PLUS:	LDX	U
	INC	X		; X -> n2 lo
	INC	U
	INC	U
	INC	U		; U -> n1 lo
	REC
	LDA	(X)
	ADC	(U)
	SDE	U
	DEC	X
	LDA	(X)
	ADC	(U)
	STA	(U)
	NEXT

;X M+       d n -- d         add single to double
	HEAD	0
	.db	2
	.ascii	"M+"
MPLUS:	LDX	U
	INC	X		; X -> n lo
	INC	U
	INC	U
	INC	U
	INC	U
	INC	U		; U -> d lo-cell lo
	REC
	LDA	(X)
	ADC	(U)
	SDE	U
	DEC	X
	LDA	(X)
	ADC	(U)
	SDE	U		; U -> d hi-cell lo
	LDI	A,#0		; propagate carry
	ADC	(U)
	SDE	U
	LDI	A,#0
	ADC	(U)
	STA	(U)
	NEXT

;C -      n1/u1 n2/u2 -- n3/u3    subtract n1-n2
	HEAD	0
	.db	1
	.ascii	"-"
MINUS:	LDX	U
	INC	X		; X -> n2 lo
	INC	U
	INC	U
	INC	U		; U -> n1 lo
	SEC
	LDA	(U)
	SBC	(X)
	SDE	U
	DEC	X
	LDA	(U)
	SBC	(X)
	STA	(U)
	NEXT

;C AND    x1 x2 -- x3            logical AND
	HEAD	0
	.db	3
	.ascii	"AND"
LAND:	LDX	U
	INC	U
	INC	U
	LIN	X
	AND	(U)
	SIN	U
	LDA	(X)
	AND	(U)
	STA	(U)
	DEC	U
	NEXT

;C OR     x1 x2 -- x3           logical OR
	HEAD	0
	.db	2
	.ascii	"OR"
LOR:	LDX	U
	INC	U
	INC	U
	LIN	X
	ORA	(U)
	SIN	U
	LDA	(X)
	ORA	(U)
	STA	(U)
	DEC	U
	NEXT

;C XOR    x1 x2 -- x3            logical XOR
	HEAD	0
	.db	3
	.ascii	"XOR"
LXOR:	LDX	U
	INC	U
	INC	U
	LIN	X
	EOR	(U)
	SIN	U
	LDA	(X)
	EOR	(U)
	STA	(U)
	DEC	U
	NEXT

;C INVERT   x1 -- x2            bitwise inversion
	HEAD	0
	.db	6
	.ascii	"INVERT"
INVERT:	LDA	(U)
	EAI	#0xFF
	SIN	U
	LDA	(U)
	EAI	#0xFF
	STA	(U)
	DEC	U
	NEXT

;C NEGATE   x1 -- x2            two's complement
	HEAD	0
	.db	6
	.ascii	"NEGATE"
NEGATE:	INC	U
	SEC
	LDI	A,#0
	SBC	(U)
	SDE	U
	LDI	A,#0
	SBC	(U)
	STA	(U)
	NEXT

;C 1+      n1/u1 -- n2/u2       add 1 to TOS
	HEAD	0
	.db	2
	.ascii	"1+"
ONEPLUS:
	INC	U
	ADI	(U),#1
	DEC	U
	BCR	1$
	ADI	(U),#1
1$:	NEXT

;C 1-      n1/u1 -- n2/u2     subtract 1 from TOS
	HEAD	0
	.db	2
	.ascii	"1-"
ONEMINUS:
	INC	U
	ADI	(U),#0xFF	; C=0 means borrow
	DEC	U
	BCS	1$
	ADI	(U),#0xFF
1$:	NEXT

;Z ><      x1 -- x2         swap bytes (not ANSI)
	HEAD	0
	.db	2
	.ascii	"><"
SWAPBYTES:
	LDA	(U)
	PSH	A
	INC	U
	LDA	(U)
	DEC	U
	SIN	U
	POP	A
	STA	(U)
	DEC	U
	NEXT

;C 2*      x1 -- x2         arithmetic left shift
	HEAD	0
	.db	2
	.ascii	"2*"
TWOSTAR:
	INC	U
	LDA	(U)
	SHL
	SDE	U
	LDA	(U)
	ROL
	STA	(U)
	NEXT

;C 2/      x1 -- x2        arithmetic right shift
	HEAD	0
	.db	2
	.ascii	"2/"
TWOSLASH:
	LDA	(U)
	SHL			; sign -> carry
	LDA	(U)
	ROR
	SIN	U
	LDA	(U)
	ROR
	STA	(U)
	DEC	U
	NEXT

;C LSHIFT  x1 u -- x2    logical L shift u places
	HEAD	0
	.db	6
	.ascii	"LSHIFT"
LSHIFT:	PSH	Y
	INC	U
	LIN	U		; count, NB: hi 8 bits ignored!
	BZS	2$		; count=0: done
	STA	YL		; YL = loop counter
1$:	INC	U		; left shift x1, n times
	LDA	(U)
	SHL
	SDE	U
	LDA	(U)
	ROL
	STA	(U)
	DEC	YL
	BZR	1$
2$:	POP	Y
	NEXT

;C RSHIFT  x1 u -- x2    logical R shift u places
	HEAD	0
	.db	6
	.ascii	"RSHIFT"
RSHIFT:	PSH	Y
	INC	U
	LIN	U		; count, NB: hi 8 bits ignored!
	BZS	2$		; count=0: done
	STA	YL		; YL = loop counter
1$:	LDA	(U)		; right shift x1, n times
	SHR
	SIN	U
	LDA	(U)
	ROR
	STA	(U)
	DEC	U
	DEC	YL
	BZR	1$
2$:	POP	Y
	NEXT

;C +!     n/u a-addr --       add cell to memory
	HEAD	0
	.db	2
	.ascii	"+!"
PLUSSTORE:
	POPX			; address in X
	INC	X		; X -> lo byte in memory
	INC	U		; U -> n lo
	REC
	LDA	(X)
	ADC	(U)
	SDE	X
	DEC	U
	LDA	(X)
	ADC	(U)
	STA	(X)
	INC	U		; drop n
	INC	U
	NEXT

; COMPARISON OPERATIONS =========================
; Common exits: replace the cell at U by a flag.
TOSTRUE:
	LDI	A,#0xFF
	BCH	TOSFLAG
TOSFALSE:
	LDI	A,#0
TOSFLAG:
	STA	(U)
	INC	U
	STA	(U)
	DEC	U
	NEXT

;C 0=     n/u -- flag    return true if TOS=0
	HEAD	0
	.db	2
	.ascii	"0="
ZEROEQUAL:
	LIN	U
	ORA	(U)
	DEC	U
	BZS	TOSTRUE
	BCH	TOSFALSE

;C 0<     n -- flag      true if TOS negative
	HEAD	0
	.db	2
	.ascii	"0<"
ZEROLESS:
	LDA	(U)
	SHL			; sign bit -> cy flag
	BCS	TOSTRUE
	BCH	TOSFALSE

;C =      x1 x2 -- flag         test x1=x2
	HEAD	0
	.db	1
	.ascii	"="
EQUAL:	LDX	U
	INC	U
	INC	U		; U -> x1 = result cell
	LIN	X
	EOR	(U)
	BZR	TOSFALSE
	LDA	(X)
	INC	U
	EOR	(U)
	DEC	U
	BZR	TOSFALSE
	BCH	TOSTRUE

;X <>     x1 x2 -- flag    test not eq (not ANSI)
	HEAD	0
	.db	2
	.ascii	"<>"
NOTEQUAL:
	SJP	DOCOLON
	.dw	EQUAL,ZEROEQUAL,EXIT

; SUB2 -- x1-x2 in A (hi byte), flags C,V valid,
; U -> x1 = result cell.  (code fragment)
;C <      n1 n2 -- flag        test n1<n2, signed
	HEAD	0
	.db	1
	.ascii	"<"
LESS:	LDX	U
	INC	X		; X -> n2 lo
	INC	U
	INC	U
	INC	U		; U -> n1 lo
	SEC
	LDA	(U)
	SBC	(X)
	DEC	U
	DEC	X
	LDA	(U)
	SBC	(X)		; n1-n2 hi in A, C V valid
; if result negative & not OV, n1<n2
; neg. & OV => n1 +ve, n2 -ve, rslt -ve, so n1>n2
; if result positive & not OV, n1>=n2
; pos. & OV => n1 -ve, n2 +ve, rslt +ve, so n1<n2
; thus OV reverses the sense of the sign bit
	BVS	1$
	BII	A,#0x80
	BZS	TOSFALSE	; +ve: false
	BCH	TOSTRUE		; -ve: true
1$:	BII	A,#0x80
	BZS	TOSTRUE		; OV, +ve: true
	BCH	TOSFALSE	; OV, -ve: false

;C >     n1 n2 -- flag         test n1>n2, signed
	HEAD	0
	.db	1
	.ascii	">"
GREATER:
	SJP	DOCOLON
	.dw	SWOP,LESS,EXIT

;C U<    u1 u2 -- flag       test u1<n2, unsigned
	HEAD	0
	.db	2
	.ascii	"U<"
ULESS:	LDX	U
	INC	X		; X -> u2 lo
	INC	U
	INC	U
	INC	U		; U -> u1 lo
	SEC
	LDA	(U)
	SBC	(X)
	DEC	U
	DEC	X
	LDA	(U)
	SBC	(X)		; C=0 means borrow: u1<u2
	BCS	TOSFALSE
	JMP	TOSTRUE

;X U>    u1 u2 -- flag     u1>u2 unsgd (not ANSI)
	HEAD	0
	.db	2
	.ascii	"U>"
UGREATER:
	SJP	DOCOLON
	.dw	SWOP,ULESS,EXIT

; LOOP AND BRANCH OPERATIONS ====================

;Z branch   --                  branch always
	HEAD	0
	.db	6
	.ascii	"branch"
BRANCH:
DOBRANCH:
	LIN	Y		; get inline value => IP
	STA	XH
	LDA	(Y)
	STA	XL
	STX	Y
	NEXT

;Z ?branch   x --              branch if TOS zero
	HEAD	0
	.db	7
	.ascii	"?branch"
QBRANCH:
	LIN	U		; test old TOS
	ORA	(U)
	INC	U		; pop it
	BZS	DOBRANCH	; if old TOS=0, branch
	INC	Y		; else skip inline value
	INC	Y
	NEXT

;Z (do)    n1|u1 n2|u2 --  R: -- sys1 sys2
;Z                          run-time code for DO
; '83 and ANSI standard loops terminate when the
; boundary of limit-1 and limit is crossed, in
; either direction.  This can be conveniently
; implemented by making the limit 8000h, so that
; arithmetic overflow logic can detect crossing.
; I learned this trick from Laxen & Perry F83.
; fudge factor = 8000h-limit, to be added to
; the start value.
	HEAD	0
	.db	4
	.ascii	"(do)"
XDO:	INC	U
	INC	U
	INC	U		; U -> limit lo
	SEC
	LDI	A,#0
	SBC	(U)
	STA	XL
	DEC	U
	LDI	A,#0x80
	SBC	(U)
	STA	XH		; X = 8000h-limit
	PSH	X		; push fudge factor
	DEC	U		; U -> start lo
	REC
	LDA	XL
	ADC	(U)
	STA	XL
	DEC	U
	LDA	XH
	ADC	(U)
	STA	XH		; X = start+fudge
	PSH	X		; push as the loop index
	INC	U		; drop limit & start
	INC	U
	INC	U
	INC	U
	NEXT

;Z (loop)   R: sys1 sys2 --  | sys1 sys2
;Z                        run-time code for LOOP
; Add 1 to the loop index.  If loop terminates,
; clean up the return stack and skip the branch.
; Else take the inline branch.  Note that LOOP
; terminates when index=8000h.
	HEAD	0
	.db	6
	.ascii	"(loop)"
XLOOP:	LDX	S
	INC	X
	INC	X		; X -> index lo
	SEC			; increment w/overflow test
	LDI	A,#0
	ADC	(X)
	SDE	X
	LDI	A,#0
	ADC	(X)
	STA	(X)
	BVS	LOOPTERM	; overflow=loop done
	JMP	DOBRANCH	; continue the loop
LOOPTERM:			; terminate the loop
	POP	X		; discard the loop info
	POP	X
	INC	Y		; skip the inline branch
	INC	Y
	NEXT

;Z (+loop)   n --   R: sys1 sys2 --  | sys1 sys2
;Z                        run-time code for +LOOP
; Add n to the loop index.  If loop terminates,
; clean up the return stack and skip the branch.
; Else take the inline branch.
	HEAD	0
	.db	7
	.ascii	"(+loop)"
XPLUSLOOP:
	LDX	S
	INC	X
	INC	X		; X -> index lo
	INC	U		; U -> n lo
	REC
	LDA	(U)
	ADC	(X)
	SDE	X
	DEC	U
	LDA	(U)
	ADC	(X)
	STA	(X)
	INC	U		; drop n (no flag change)
	INC	U
	BVS	LOOPTERM	; overflow=loop done
	JMP	DOBRANCH	; continue the loop

;C I        -- n   R: sys1 sys2 -- sys1 sys2
;C                  get the innermost loop index
	HEAD	0
	.db	1
	.ascii	"I"
II:	LDX	S
IJ:	INC	X
	INC	X		; X -> index lo
	LDA	(X)
	INC	X
	INC	X		; X -> fudge lo
	SEC
	SBC	(X)
	DEC	U
	SDE	U
	DEC	X
	DEC	X
	DEC	X		; X -> index hi
	LDA	(X)
	INC	X
	INC	X		; X -> fudge hi
	SBC	(X)
	STA	(U)		; true index = index-fudge
	NEXT

;C J        -- n   R: 4*sys -- 4*sys
;C                  get the second loop index
	HEAD	0
	.db	1
	.ascii	"J"
JJ:	LDX	S
	INC	X
	INC	X
	INC	X
	INC	X
	BCH	IJ

;C UNLOOP   --   R: sys1 sys2 --  drop loop parms
	HEAD	0
	.db	6
	.ascii	"UNLOOP"
UNLOOP:	POP	X
	POP	X
	NEXT

; MULTIPLY AND DIVIDE ===========================

;C UM*     u1 u2 -- ud   unsigned 16x16->32 mult.
; The product is built in place on the stack:
; (U) = hi cell, (U+2) = lo cell (starts as u1).
; X = u2, Y = loop counter (16-bit DEC Y and LDA
; keep the carry that links the iterations).
	HEAD	0
	.db	3
	.ascii	"UM*"
UMSTAR:	PSH	Y
	LDA	(U)		; u2 -> X, hi cell = 0
	STA	XH
	LDI	A,#0
	SIN	U
	LDA	(U)
	STA	XL
	LDI	A,#0
	STA	(U)
	DEC	U
	LDI	YL,#17		; loop counter
	REC
1$:	LDA	(U)		; rotate product right
	ROR			;  through carry
	SIN	U
	LDA	(U)
	ROR
	SIN	U
	LDA	(U)
	ROR
	SIN	U
	LDA	(U)
	ROR
	STA	(U)
	DEC	U
	DEC	U
	DEC	U
	BCR	2$
	INC	U		; hi cell += u2
	REC
	LDA	XL
	ADC	(U)
	SDE	U
	LDA	XH
	ADC	(U)
	STA	(U)
2$:	DEC	Y
	LDA	YL
	BZR	1$
	POP	Y
	NEXT

;C UM/MOD   ud u1 -- u2 u3   unsigned 32/16->16
; Restoring division, as in the Z80 version.  The
; LH5801 carry means "no borrow" after SBC, so the
; quotient bits come out true (no final CPL).
; Let B = address of the ud hi cell:
;   (B) = HL = partial remainder, (B+2) = DE.
	HEAD	0
	.db	6
	.ascii	"UM/MOD"
UMSLASHMOD:
	PSH	Y
	POPX			; X = divisor, U -> B
	LDI	YL,#16		; loop counter
	INC	U
	INC	U
	INC	U		; U -> B+3
	LDA	(U)		; DE << 1, hi bit DE -> carry
	SHL
	SDE	U
	LDA	(U)
	ROL
	STA	(U)
	DEC	U		; U -> B+1
1$:	LDA	(U)		; HL = HL*2 + carry
	ROL
	SDE	U
	LDA	(U)
	ROL
	STA	(U)		; U -> B, carry = bit 16
	BCR	3$
	; case 1: 17 bit, cy:HL = 1xxxx
	INC	U		; we know we can subtract
	SEC
	LDA	(U)
	SBC	XL
	SDE	U
	LDA	(U)
	SBC	XH
	STA	(U)
	SEC			; quotient bit = 1
	BCH	4$
	; case 2: 16 bit, cy:HL = 0xxxx
3$:	INC	U		; try the subtract
	SEC
	LDA	(U)
	SBC	XL
	SDE	U
	LDA	(U)
	SBC	XH
	STA	(U)
	BCS	4$		; no borrow: subtract ok
	INC	U		; else cancel the subtract
	REC
	LDA	(U)
	ADC	XL
	SDE	U
	LDA	(U)
	ADC	XH
	STA	(U)
	REC			; quotient bit = 0
4$:	INC	U		; rotate result bit into DE,
	INC	U		; and next bit of DE into cy
	INC	U		; U -> B+3
	LDA	(U)
	ROL
	SDE	U
	LDA	(U)
	ROL
	STA	(U)
	DEC	U		; U -> B+1
	DEC	Y
	LDA	YL
	BZR	1$
	; now quotient in DE (B+2), remainder in HL (B)
	DEC	U		; U -> B
	LDX	U
	INC	X
	INC	X		; X -> B+2
	POP	Y
	JMP	SWAPXU		; quotient on top

; BLOCK AND STRING OPERATIONS ===================

;C FILL   c-addr u char --  fill memory with char
	HEAD	0
	.db	4
	.ascii	"FILL"
FILL:	PSH	Y
	INC	U
	LIN	U		; char
	PSH	A
	LIN	U		; count in Y
	STA	YH
	LIN	U
	STA	YL
	LIN	U		; address in X
	STA	XH
	LIN	U
	STA	XL
	POP	A
1$:	CPI	YL,#0		; while count <> 0
	BZR	2$
	CPI	YH,#0
	BZS	3$
2$:	SIN	X		;   store char
	DEC	Y
	BCH	1$
3$:	POP	Y
	NEXT

; BLKARGS -- load 3 cells  x1 x2 n  for block ops:
;   X = x1, Y = x2, U = n, pushes Y and the new PSP
;   on the return stack (restore with POP U / POP Y)
;   Called with SJP; the return address is kept on
;   top of the return stack.
BLKARGS:
	POP	X		; our return address
	PSH	Y		; save IP
	PSH	X		; return address back on top
	LDX	U		; X -> n
	INC	U
	INC	U
	INC	U
	INC	U
	INC	U
	INC	U		; U = PSP after the 3 cells
	POP	Y		; Y = return address
	PSH	U		; save PSP
	PSH	Y		; return address back on top
	LIN	X		; n -> U
	STA	UH
	LIN	X
	STA	UL
	LIN	X		; x2 -> Y
	STA	YH
	LIN	X
	STA	YL
	LIN	X		; x1 -> X
	PSH	A
	LDA	(X)
	STA	XL
	POP	A
	STA	XH
	RTN

;X CMOVE   c-addr1 c-addr2 u --  move from bottom
; as defined in the ANSI optional String word set
; On byte machines, CMOVE and CMOVE> are logical
; factors of MOVE.  They are easy to implement on
; CPUs which have a block-move instruction.
	HEAD	0
	.db	5
	.ascii	"CMOVE"
CMOVE:	SJP	BLKARGS		; X=src, Y=dst, U=count
1$:	CPI	UL,#0		; while count <> 0
	BZR	2$
	CPI	UH,#0
	BZS	3$
2$:	TIN			;   (X)->(Y), X++, Y++
	DEC	U
	BCH	1$
3$:	POP	U
	POP	Y
	NEXT

;X CMOVE>  c-addr1 c-addr2 u --  move from top
; as defined in the ANSI optional String word set
	HEAD	0
	.db	6
	.ascii	"CMOVE>"
CMOVEUP:
	SJP	BLKARGS		; X=src, Y=dst, U=count
	REC			; X = last byte in source
	LDA	XL
	ADC	UL
	STA	XL
	LDA	XH
	ADC	UH
	STA	XH
	DEC	X
	REC			; Y = last byte in destination
	LDA	YL
	ADC	UL
	STA	YL
	LDA	YH
	ADC	UH
	STA	YH
	DEC	Y
1$:	CPI	UL,#0		; while count <> 0
	BZR	2$
	CPI	UH,#0
	BZS	3$
2$:	LDE	X		;   move from top to bottom
	SDE	Y
	DEC	U
	BCH	1$
3$:	POP	U
	POP	Y
	NEXT

;Z SKIP   c-addr u c -- c-addr' u'
;Z                          skip matching chars
; Although SKIP, SCAN, and S= are perhaps not the
; ideal factors of WORD and FIND, they closely
; follow the string operations available on many
; CPUs, and so are easy to implement and fast.
	HEAD	0
	.db	4
	.ascii	"SKIP"
SKIP:	SJP	SCANARGS	; A=char, X=adr, Y=count
1$:	CPI	YL,#0		; while count <> 0
	BZR	2$
	CPI	YH,#0
	BZS	SCANDONE	;   count 0, no mismatch
2$:	CIN			;   compare, X++
	BZR	SCANBACK	;   char mismatch: exit
	DEC	Y
	BCH	1$

;Z SCAN    c-addr u c -- c-addr' u'
;Z                      find matching char
	HEAD	0
	.db	4
	.ascii	"SCAN"
SCAN:	SJP	SCANARGS	; A=char, X=adr, Y=count
1$:	CPI	YL,#0		; while count <> 0
	BZR	2$
	CPI	YH,#0
	BZS	SCANDONE	;   no match, count 0
2$:	CIN			;   compare, X++
	BZS	SCANBACK	;   match: exit
	DEC	Y
	BCH	1$

; SCANARGS -- for SKIP/SCAN: pushes IP, drops c,
;   loads A=c, X=c-addr, Y=u; U -> u cell.
SCANARGS:
	POP	X		; our return address
	PSH	Y		; save IP
	PSH	X
	INC	U
	LIN	U		; char
	PSH	A
	LIN	U		; count in Y
	STA	YH
	LIN	U
	STA	YL
	LIN	U		; address in X
	STA	XH
	LDA	(U)
	STA	XL
	DEC	U
	DEC	U
	DEC	U		; U -> u cell
	POP	A
	RTN
SCANBACK:			; undo last CIN increment
	DEC	X		;  to point at the char
SCANDONE:
	INC	U		; U -> c-addr lo
	INC	U
	INC	U
	LDA	XL		; updated address
	SDE	U
	LDA	XH
	SDE	U
	LDA	YL		; updated count
	SDE	U
	LDA	YH
	STA	(U)
	POP	Y
	NEXT

;Z S=    c-addr1 c-addr2 u -- n   string compare
;Z             n<0: s1<s2, n=0: s1=s2, n>0: s1>s2
	HEAD	0
	.db	2
	.ascii	"S="
SEQUAL:	SJP	BLKARGS		; X=adr1, Y=adr2, U=count
1$:	CPI	UL,#0		; while count <> 0
	BZR	2$
	CPI	UH,#0
	BZS	3$		;   count exhausted: match
2$:	LIN	Y		;   A = char2
	CIN			;   compare with char1, X++
	BZR	4$		;   char mismatch: exit
	DEC	U
	BCH	1$
3$:	POP	U		; s1=s2
	LDI	A,#0
	DEC	U
	DEC	U
	STA	(U)
	INC	U
	STA	(U)
	BCH	6$
4$:	POP	U		; C=1: char2 >= char1, so s1<s2
	DEC	U
	DEC	U
	BCS	5$
	LDI	A,#0		; s1>s2: n=1
	STA	(U)
	INC	U
	LDI	A,#1
	STA	(U)
	BCH	6$
5$:	LDI	A,#0xFF		; s1<s2: n=-1
	STA	(U)
	INC	U
	STA	(U)
6$:	DEC	U
	POP	Y
	NEXT

	.include "camel58d.asm"	; CPU Dependencies
	.include "camel58h.asm"	; High Level words
	.ifdef	TESTMAIN
	.include "cameltsw.asm"	; test words
	.endif
LASTWORD =	link		; nfa of last word in dict.
ENDDICT	=	.		; user's code starts here
	.ifdef	PCSTUB
	.include "tests/pcstub.asm"	; fake PC-1500 ROM for ucsim
	.endif

; RESET VECTOR ==================================
; (not for the PC-1500 image: it is loaded into
;  RAM and started with CALL from BASIC)
	.ifndef	PC1500
VECTOR	=	1
	.endif
	.ifdef	PCSTUB
VECTOR	=	1
	.endif
	.ifdef	VECTOR
	.area	VECTOR (ABS)
	.org	0xFFFE
	.ifdef	PCSTUB
	.dw	STUBBOOT	; fake BASIC: CALL RESET
	.else
	.dw	RESET
	.endif
	.endif
