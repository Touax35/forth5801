; SPDX-License-Identifier: GPL-3.0-or-later
; Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
; ===============================================
; CamelForth for the Sharp LH5801
; CAMELTSW.ASM: primitive testing words (port of
; CAMELTST.AZM), included by camel58.asm when
; TESTMAIN is defined (see cameltst58.asm)
;
; This is the "minimal" test of the CamelForth
; kernel.  It verifies the threading and nesting
; mechanisms, the stacks, and the primitives,
; WITHOUT using the text interpreter: TESTMAIN is
; entered from RESET instead of COLD.
; ===============================================


;Z LO   c1 -- c2    return low nybble of TOS
	HEAD	0
	.db	2
	.ascii	"LO"
LO:	INC	U
	LDA	(U)
	ANI	A,#0x0F
	STA	(U)
	DEC	U
	LDI	A,#0
	STA	(U)
	NEXT

;Z HI   c1 -- c2    return high nybble of TOS
	HEAD	0
	.db	2
	.ascii	"HI"
HI:	INC	U
	LDA	(U)
	ANI	A,#0xF0
	AEX			; swap nybbles
	STA	(U)
	DEC	U
	LDI	A,#0
	STA	(U)
	NEXT

;Z >HEX  c1 -- c2    convert nybble to hex char
	HEAD	0
	.db	4
	.ascii	">HEX"
TOHEX:	INC	U
	LDA	(U)
	CPI	A,#0x0A
	BCR	1$		; C=0: borrow, A < 10
	ADI	A,#6		; C=1 here: adds 7
1$:	REC
	ADI	A,#0x30
	STA	(U)
	DEC	U
	NEXT

;Z .HH   c --       print byte as 2 hex digits
;   DUP HI >HEX EMIT LO >HEX EMIT ;
	HEAD	0
	.db	3
	.ascii	".HH"
DOTHH:	SJP	DOCOLON
	.dw	DUP,HI,TOHEX,EMIT,LO,TOHEX,EMIT,EXIT

;Z .B    a -- a+1   fetch & print byte, advancing
;   DUP C@ .HH 20 EMIT 1+ ;
	HEAD	0
	.db	2
	.ascii	".B"
DOTB:	SJP	DOCOLON
	.dw	DUP,CFETCH,DOTHH,LIT,0x20,EMIT,ONEPLUS,EXIT

;Z .A   u --       print unsigned as 4 hex digits
;   DUP >< .HH .HH 20 EMIT ;
	HEAD	0
	.db	2
	.ascii	".A"
DOTA:	SJP	DOCOLON
	.dw	DUP,SWAPBYTES,DOTHH,DOTHH,LIT,0x20,EMIT,EXIT

;Z TDUMP   addr u --      dump u locations at addr
;   0 DO
;      I 15 AND 0= IF CR DUP .A THEN
;      .B
;   LOOP DROP ;
	HEAD	0
	.db	5
	.ascii	"TDUMP"
TDUMP:	SJP	DOCOLON
	.dw	LIT,0,XDO
TDUMP2:	.dw	II,LIT,15,LAND,ZEROEQUAL,QBRANCH,TDUMP1
	.dw	CR,DUP,DOTA
TDUMP1:	.dw	DOTB,XLOOP,TDUMP2,DROP,EXIT

;Z TSTMAIN  --   threaded smoke test, then BYE.
; Each line prints:  label  results  (all in hex)
	HEAD	0
	.db	7
	.ascii	"TSTMAIN"
TSTMAIN:
	SJP	DOCOLON
	.dw	UINIT,U0,NINIT,CMOVE	; user area (for BASE etc.)
	; nesting, lit, EMIT, .A
	.dw	LIT,0x1234,DOTA,LIT,0xABCD,DOTA,CR
	; stack ops: 1 2 3 ROT -> 2 3 1 ; OVER ; SWAP
	.dw	LIT,1,LIT,2,LIT,3,ROT,DOTA,DOTA,DOTA
	.dw	LIT,7,LIT,8,OVER,DOTA,DOTA,DOTA
	.dw	LIT,5,LIT,6,SWOP,DOTA,DOTA,CR
	; arithmetic
	.dw	LIT,0x7FFF,ONEPLUS,DOTA,LIT,0,ONEMINUS,DOTA
	.dw	LIT,0x1234,LIT,0x0FFF,PLUS,DOTA
	.dw	LIT,0x1234,LIT,0x2345,MINUS,DOTA
	.dw	LIT,0x8001,TWOSLASH,DOTA,LIT,0x8001,TWOSTAR,DOTA,CR
	.dw	LIT,0xFFFF,LIT,0xFFFF,UMSTAR,DOTA,DOTA
	.dw	LIT,0x4240,LIT,0x000F,LIT,1000,UMSLASHMOD,DOTA,DOTA,CR
	; comparisons
	.dw	LIT,1,LIT,2,LESS,DOTA,LIT,0x8000,LIT,0x7FFF,LESS,DOTA
	.dw	LIT,0xFFFF,LIT,1,ULESS,DOTA,LIT,0,ZEROEQUAL,DOTA,CR
	; branch, ?branch, DO LOOP, I
	.dw	LIT,5,LIT,0,XDO
TST1:	.dw	II,DOTA,XLOOP,TST1,CR
	; memory: TDUMP of a string, SP@ RP@ distances
	.dw	LIT,TSTSTR,LIT,16,TDUMP,CR
	.dw	SPFETCH,S0,SWOP,MINUS,DOTA,CR
	.dw	BYE
TSTSTR:	.ascii	"CamelForth/5801!"

