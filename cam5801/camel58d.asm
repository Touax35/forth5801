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
; CAMEL58D.AZM: CPU and Model Dependencies
;   Forth words are documented as follows:
;*   NAME     stack -- stack    description
;   Word names in upper case are from the ANS
;   Forth Core word set.  Names in lower case are
;   "internal" implementation words & extensions.
;
; Direct-Threaded Forth model for the LH5801
;   cell size is   16 bits (2 bytes, big-endian)
;   char size is    8 bits (1 byte)
;   address unit is 8 bits (1 byte), i.e.,
;       addresses are byte-aligned.
; ===============================================

; ALIGNMENT AND PORTABILITY OPERATORS ===========
; Many of these are synonyms for other words,
; and so are defined as CODE words.

;C ALIGN    --                         align HERE
	HEAD	0
	.db	5
	.ascii	"ALIGN"
ALIGN:
NOOP:	NEXT

;C ALIGNED  addr -- a-addr       align given addr
	HEAD	0
	.db	7
	.ascii	"ALIGNED"
ALIGNED:
	JMP	NOOP

;Z CELL     -- n                 size of one cell
	HEAD	0
	.db	4
	.ascii	"CELL"
CELL:	SJP	DOCON
	.dw	2

;C CELL+    a-addr1 -- a-addr2      add cell size
;   2 + ;
	HEAD	0
	.db	5
	.ascii	"CELL+"
CELLPLUS:
	INC	U
	ADI	(U),#2
	DEC	U
	BCR	1$
	ADI	(U),#1
1$:	NEXT

;C CELLS    n1 -- n2            cells->adrs units
	HEAD	0
	.db	5
	.ascii	"CELLS"
CELLS:	JMP	TWOSTAR

;C CHAR+    c-addr1 -- c-addr2   add char size
	HEAD	0
	.db	5
	.ascii	"CHAR+"
CHARPLUS:
	JMP	ONEPLUS

;C CHARS    n1 -- n2            chars->adrs units
	HEAD	0
	.db	5
	.ascii	"CHARS"
CHARS:	JMP	NOOP

;C >BODY    xt -- a-addr      adrs of param field
;   3 + ;                     LH5801 (3 byte SJP)
	HEAD	0
	.db	5
	.ascii	">BODY"
TOBODY:	SJP	DOCOLON
	.dw	LIT,3,PLUS,EXIT

;X COMPILE,  xt --         append execution token
; I called this word ,XT before I discovered that
; it is defined in the ANSI standard as COMPILE,.
; On a DTC Forth this simply appends xt (like , )
; but on an STC Forth this must append 'CALL xt'.
	HEAD	0
	.db	8
	.ascii	"COMPILE,"
COMMAXT:
	JMP	COMMA

;Z !CF    adrs cfa --   set code action of a word
;   0BE OVER C!         store 'SJP adrs' instr
;   1+ ! ;              LH5801 VERSION
; Depending on the implementation this could
; append CALL adrs or JUMP adrs.
	HEAD	0
	.db	3
	.ascii	"!CF"
STORECF:
	SJP	DOCOLON
	.dw	LIT,0xBE,OVER,CSTORE
	.dw	ONEPLUS,STORE,EXIT

;Z ,CF    adrs --       append a code field
;   HERE !CF 3 ALLOT ;  LH5801 VERSION (3 bytes)
	HEAD	0
	.db	3
	.ascii	",CF"
COMMACF:
	SJP	DOCOLON
	.dw	HERE,STORECF,LIT,3,ALLOT,EXIT

;Z !COLON   --      change code field to docolon
;   -3 ALLOT docolon-adrs ,CF ;
; This should be used immediately after CREATE.
; This is made a distinct word, because on an STC
; Forth, colon definitions have no code field.
	HEAD	0
	.db	6
	.ascii	"!COLON"
STORCOLON:
	SJP	DOCOLON
	.dw	LIT,-3,ALLOT
	.dw	LIT,DOCOLON,COMMACF,EXIT

;Z ,EXIT    --      append hi-level EXIT action
;   ['] EXIT ,XT ;
; This is made a distinct word, because on an STC
; Forth, it appends a RET instruction, not an xt.
	HEAD	0
	.db	5
	.ascii	",EXIT"
CEXIT:	SJP	DOCOLON
	.dw	LIT,EXIT,COMMAXT,EXIT

; CONTROL STRUCTURES ============================
; These words allow Forth control structure words
; to be defined portably.

;Z ,BRANCH   xt --    append a branch instruction
; xt is the branch operator to use, e.g. qbranch
; or (loop).  It does NOT append the destination
; address.  On the LH5801 this is equivalent to ,XT.
	HEAD	0
	.db	7
	.ascii	",BRANCH"
COMMABRANCH:
	JMP	COMMA

;Z ,DEST   dest --        append a branch address
; This appends the given destination address to
; the branch instruction.  On the LH5801 this is ','
; ...other CPUs may use relative addressing.
	HEAD	0
	.db	5
	.ascii	",DEST"
COMMADEST:
	JMP	COMMA

;Z !DEST   dest adrs --    change a branch dest'n
; Changes the destination address found at 'adrs'
; to the given 'dest'.  On the LH5801 this is '!'
; ...other CPUs may need relative addressing.
	HEAD	0
	.db	5
	.ascii	"!DEST"
STOREDEST:
	JMP	STORE

; HEADER STRUCTURE ==============================
; The structure of the Forth dictionary headers
; (name, link, immediate flag, and "smudge" bit)
; does not necessarily differ across CPUs.  This
; structure is not easily factored into distinct
; "portable" words; instead, it is implicit in
; the definitions of FIND and CREATE, and also in
; NFA>LFA, NFA>CFA, IMMED?, IMMEDIATE, HIDE, and
; REVEAL.  These words must be (substantially)
; rewritten if either the header structure or its
; inherent assumptions are changed.
