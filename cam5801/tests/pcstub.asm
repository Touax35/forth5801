; SPDX-License-Identifier: GPL-3.0-or-later
; Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
; ===============================================
; PCSTUB.ASM: fake PC-1500 ROM routines for ucsim
;   Lets the PC-1500 I/O layer (camel58p.asm) run
;   on ucsim.  Each routine follows the contract in
;   the PC-1500 Technical Reference Manual (5-4):
;     E243H  key scan II   -> A = key code (waits)
;     E42CH  key scan I    -> A = key held or 0
;     ED57H  one char      A at cursor (7875H)/6
;     ED3BH  n chars       XL chars at (U), from left
;     ED00H  n chars       A chars at (U), at cursor/6
;     EDEFH  graphic col   prints {gfx dot,pat}
;     E33FH  power off     prints {power off}
;     E243H  key scan II   with its hook (79D4H = 55H:
;                          jump to the address at 785BH)
;     E24AH  key scan II   after the hook test (GETKEY)
;     CA7DH  BASIC loop    the same, after it shows the line
;     CA80H  BASIC loop    a stand-in for the line editor:
;                          a character key goes at the
;                          cursor in 7BB0H (over the old
;                          one), LEFT and RIGHT move the
;                          cursor, or bring back the last
;                          line as the first key; other
;                          keys do nothing;
;                          the line is shown from column 0
;                          (no scrolling), on the LCD and in
;                          7A08H, the cursor cell in 787BH.
;                          The cursor is Y, as in the ROM
;                          (key scan II keeps Y)
;     D300H  (test only)   A+1 X+1 Y+1 U+1, C=1
;   The "LCD" is a 26-byte buffer.  Each time Forth
;   waits for a key after ENTER or ON (or at start), the
;   stub prints the LCD line as  [....]  through
;   simif, so a transcript shows what the PC-1500
;   would display.  Keys come from the simif input
;   file (LF -> ENTER); at end of input the
;   simulator stops.  The routines deliberately
;   destroy X, Y and U, as ROM routines may.
; Included from camel58.asm when PCSTUB is defined.
; ===============================================

STUBLCD	=	0x7600		; 26-byte line buffer
STUBLAST =	0x7620		; last key returned

	.area	PCSTUB (ABS)

	.org	0xD000
; fake BASIC "CALL &KORG": start Forth like BASIC
; would, and report when BYE returns.
STUBBOOT:
	LDI	S,#0x7BFF
	SJP	RESET
	LDI	XH,#>SBYEMSG
	LDI	XL,#<SBYEMSG
	LDI	UL,#15		; 16 chars
1$:	LDI	A,#'p
	STA	(SIF)
	LIN	X
	STA	(SIF)
	LOP	.+2-1$
	LDI	A,#'s
	STA	(SIF)
	JMP	.
SBYEMSG: .ascii	"[back in BASIC]"
	.db	0x0A
; key scan II
SKEYW:	LDA	(STUBLAST)
	CPI	A,#0x0E		; after ON too: it can end a program
	BZS	5$
	CPI	A,#0x0D
	BZR	2$
5$:	LDI	A,#'p		; show the LCD line
	STA	(SIF)
	LDI	A,#'[
	STA	(SIF)
	LDI	XH,#>STUBLCD
	LDI	XL,#<STUBLCD
	LDI	UL,#25
1$:	LDI	A,#'p
	STA	(SIF)
	LIN	X
	STA	(SIF)
	LOP	.+2-1$
	LDI	A,#'p
	STA	(SIF)
	LDI	A,#']
	STA	(SIF)
	LDI	A,#'p
	STA	(SIF)
	LDI	A,#0x0A
	STA	(SIF)
2$:	LDI	A,#'f		; input left?
	STA	(SIF)
	LDA	(SIF)
	BZR	3$
	LDI	A,#'s		; no: stop the simulator
	STA	(SIF)
	JMP	.
3$:	LDI	A,#'r
	STA	(SIF)
	LDA	(SIF)
	CPI	A,#0x0A		; LF -> ENTER
	BZR	4$
	LDI	A,#0x0D
4$:	STA	(STUBLAST)
	LDI	XH,#0xDE	; X and U lost, Y kept
	LDI	XL,#0xAD
	LDI	UH,#0xF8
	LDI	UL,#0x00
	RTN

; key scan I
SKEYS:	LDI	A,#'f
	STA	(SIF)
	LDA	(SIF)
	BZS	SCLOB
	LDI	A,#0x20
	BCH	SCLOB

; one character display at cursor/6
SPUTC:	PSH	A
	LDA	(0x7875)	; column = cursor / 6
	LDI	XL,#0
1$:	CPI	A,#6
	BCR	2$
	SEC
	SBI	A,#6
	INC	XL
	BCH	1$
2$:	LDA	XL
	LDI	XH,#>STUBLCD
	REC
	ADI	A,#<STUBLCD
	STA	XL
	POP	A
	STA	(X)
	BCH	SCLOB

; n characters from the left: XL chars at (U)
SPUTSL:	LDA	XL
	STA	YL		; YL = count
	LDI	XH,#>STUBLCD
	LDI	XL,#<STUBLCD
1$:	LIN	U
	SIN	X
	DEC	YL
	BZR	1$
	BCH	SCLOB

; n characters at the cursor: A chars at (U)
SPUTN:	STA	YL		; YL = count
	LDA	(0x7875)	; X -> LCD at cursor / 6
	LDI	XL,#0
1$:	CPI	A,#6
	BCR	2$
	SEC
	SBI	A,#6
	INC	XL
	BCH	1$
2$:	LDA	XL
	LDI	XH,#>STUBLCD
	REC
	ADI	A,#<STUBLCD
	STA	XL
3$:	LIN	U
	SIN	X
	DEC	YL
	BZR	3$
	REC
	BCH	SCLOB

; graphic display: print {gfx dot=cursor pat=A}
SGCOL:	PSH	A
	LDI	XH,#>SGMSG1
	LDI	XL,#<SGMSG1
	SJP	SPRINT
	LDA	(0x7875)
	SJP	SHEX
	LDI	XH,#>SGMSG2
	LDI	XL,#<SGMSG2
	SJP	SPRINT
	POP	A
	SJP	SHEX
	LDI	A,#'}
	SJP	SPUT1
	BCH	SCLOB
SGMSG1:	.ascii	"{gfx dot="
	.db	0
SGMSG2:	.ascii	" pat="
	.db	0

; power off: print {power off}
SPOFF:	LDI	XH,#>SPMSG
	LDI	XL,#<SPMSG
	SJP	SPRINT
	BCH	SCLOB
SPMSG:	.ascii	"{power off}"
	.db	0

; SYSCALL test routine: A+1 X+1 Y+1 U+1, C=1
SCTEST:	INC	A
	INC	X
	INC	Y
	INC	U
	SEC
	RTN

; SPRINT -- print the 0-terminated string at X
SPRINT:	LIN	X
	BZS	1$
	SJP	SPUT1
	BCH	SPRINT
1$:	RTN
; SPUT1 -- print A
SPUT1:	PSH	A
	LDI	A,#'p
	STA	(SIF)
	POP	A
	STA	(SIF)
	RTN
; SHEX -- print A as 2 hex digits
SHEX:	PSH	A
	AEX
	SJP	SHEX1
	POP	A
SHEX1:	ANI	A,#0x0F
	CPI	A,#10
	BCR	1$
	ADI	A,#6		; C=1: +7
1$:	REC
	ADI	A,#0x30
	BCH	SPUT1

; destroy X, Y, U like a ROM routine may
SCLOB:	LDI	XH,#0xDE
	LDI	XL,#0xAD
	LDI	YH,#0xBE
	LDI	YL,#0xEF
	LDI	UH,#0xF8
	LDI	UL,#0x00
	RTN

; key scan II with its hook
SKEYH:	LDA	(0x79D4)
	CPI	A,#0x55
	BZS	1$
	JMP	SKEYW
1$:	LDA	(0x785B)
	STA	XH
	LDA	(0x785C)
	STA	XL
	STX	P

	.org	0xD380
; the BASIC loop: each key through key scan II.
; SEDPTR = low byte of the cursor in 7BB0H.  A
; character goes at the cursor (over the old one,
; or at the end), LEFT and RIGHT move the cursor.
SEDLP:	LDI	S,#0x784F
	LDA	(SEDSHW)	; from CA7DH: show the line first
	BZS	1$
	LDI	A,#0
	STA	(SEDSHW)
	LDI	XH,#0x7B	; X = the cursor, as at 12$
	LDA	YL
	STA	XL
	BCH	12$
1$:	SJP	R_KEYWAIT
	STA	(SEDKEY)
	LDA	YL		; the cursor, as the hook left it
	STA	(SEDPTR)
	BII	(0x7880),#0x40	; a new line?
	BZR	2$
	LDA	(SEDKEY)
	CPI	A,#0x08
	BZS	20$
	CPI	A,#0x0C
	BZS	21$
	CPI	A,#0x20		;  only a character starts one
	BCR	1$
	LDI	A,#0x40
	STA	(0x7880)
	LDI	A,#0x0D
	STA	(0x7BB0)
	LDI	A,#<0x7BB0
	STA	(SEDPTR)
2$:	LDI	XH,#0x7B	; X = cursor
	LDA	(SEDPTR)
	STA	XL
	LDA	(SEDKEY)
	CPI	A,#0x08
	BZS	10$
	CPI	A,#0x0C
	BZS	11$
	CPI	A,#0x20
	BCR	1$		; other control keys: nothing
	LDA	XL
	CPI	A,#<(0x7BB0+80)
	BZS	1$		; full
	LDA	(X)		; at the end: 0DH after it
	CPI	A,#0x0D
	BZR	3$
	INC	X
	STA	(X)
	DEC	X
3$:	LDA	(SEDKEY)
	SIN	X
	BCH	12$
10$:	LDA	XL		; LEFT
	CPI	A,#<0x7BB0
	BZS	12$
	DEC	X
	BCH	12$
11$:	LDA	(X)		; RIGHT
	CPI	A,#0x0D
	BZS	12$
	INC	X
12$:	LDA	XL
	STA	(SEDPTR)
	LDI	XL,#<0x7BB0	; show it: 7A08H and the LCD
	LDI	YH,#0x7A
	LDI	YL,#0x08
	LDI	UH,#>STUBLCD
	LDI	UL,#<STUBLCD
4$:	LIN	X
	CPI	A,#0x0D
	BZR	5$
	DEC	X		; stay on the 0DH
	LDI	A,#0
5$:	SIN	Y
	CPI	A,#0
	BZR	6$
	LDI	A,#0x20
6$:	SIN	U
	LDA	YL
	CPI	A,#0x08+26
	BZR	4$
	LDA	(SEDPTR)	; cursor cell
	SEC
	SBI	A,#<(0x7BB0-0x08)
	CPI	A,#0x08+26
	BCR	7$
	LDI	A,#0x08+25
7$:	STA	(0x787B)
	LDI	YH,#0x7B	; Y = the cursor
	LDA	(SEDPTR)
	STA	YL
	JMP	1$
20$:	LDA	YL		; LEFT after a result: the last
	STA	XL		;  line, cursor on its 0DH (Y is
	LDI	XH,#0x7B	;  just after it)
	DEC	X
	BCH	22$
21$:	LDI	XH,#>0x7BB0	; RIGHT: cursor on its first
	LDI	XL,#<0x7BB0	;  character
22$:	LDI	A,#0x40
	STA	(0x7880)
	JMP	12$
SEDPTR:	.db	0
SEDKEY:	.db	0
SEDSHW:	.db	0
SEDDSP:	LDI	A,#1		; CA7DH
	STA	(SEDSHW)
	JMP	SEDLP

	.org	0xD300
	JMP	SCTEST
	.org	R_KEYWAIT
	JMP	SKEYH
	.org	R_GETKEY
	JMP	SKEYW
	.org	R_EDDISP
	JMP	SEDDSP
	.org	R_EDLOOP
	JMP	SEDLP
	.org	R_OFF
	JMP	SPOFF
	.org	R_KEYSCAN
	JMP	SKEYS
	.org	R_PUTN
	JMP	SPUTN
	.org	R_PUTSL
	JMP	SPUTSL
	.org	R_PUTC
	JMP	SPUTC
	.org	R_GCOL
	JMP	SGCOL
